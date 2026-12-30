#include "wotex_matter/bridge_output.hpp"

#include <cerrno>
#include <cstdlib>
#include <fcntl.h>
#include <limits>
#include <new>
#include <poll.h>
#include <unistd.h>

namespace wotex::matter {

namespace {
// One private, nonblocking wake channel per running writer. A byte
// posted after the empty scan but before poll stays readable. There is
// no descriptor or writer to signal before Run starts.
class WakePipe final {
 public:
  WakePipe() = default;
  WakePipe(const WakePipe &) = delete;
  WakePipe &operator=(const WakePipe &) = delete;
  ~WakePipe() {
    if (ends_[0] >= 0) close(ends_[0]);
    if (ends_[1] >= 0) close(ends_[1]);
  }

  bool Open() {
#if defined(__linux__)
    return pipe2(ends_.data(), O_CLOEXEC | O_NONBLOCK) == 0;
#else
    if (pipe(ends_.data()) != 0) return false;
    for (const int descriptor : ends_) {
      if (fcntl(descriptor, F_SETFD, FD_CLOEXEC) != 0 ||
          fcntl(descriptor, F_SETFL, O_NONBLOCK) != 0)
        return false;
    }
    return true;
#endif
  }

  int Signal() const { return ends_[1]; }

  bool Wait() const {
    pollfd wake{ends_[0], POLLIN, 0};
    const int ready = poll(&wake, 1, 50);
    if (ready <= 0) return ready == 0 || errno == EINTR;
    if (wake.revents != POLLIN) return false;
    std::array<char, 64> pulses;
    const auto count = read(ends_[0], pulses.data(), pulses.size());
    return count > 0 || (count < 0 && errno == EINTR);
  }

 private:
  std::array<int, 2> ends_{-1, -1};
};
} // namespace

BridgeOutputOwner::BridgeOutputOwner(BridgeHandoffOwner &custody, BridgeOutputSink &sink)
    : custody_(custody), sink_(sink) {}

BridgeOutputOwner::~BridgeOutputOwner() {
  std::scoped_lock lock(request_mutex_, control_mutex_, observation_mutex_, writer_mutex_);
  if (running_) std::_Exit(kUnjoinedExit);
  for (const auto &slot : slots_)
    if (slot.state != SlotState::Free) std::_Exit(kUnjoinedExit);
}

// Distinct publishers can reach the last identity concurrently. Zero is
// reserved for refusal and is never published, even transiently.
std::uint64_t BridgeOutputOwner::NextIdentity() noexcept {
  static_assert(std::atomic<std::uint64_t>::is_always_lock_free);
  auto value = next_.load();
  while (value != std::numeric_limits<std::uint64_t>::max()) {
    if (next_.compare_exchange_strong(value, value + 1)) return value + 1;
  }
  return 0;
}

BridgeOutputOwner::Admission BridgeOutputOwner::Push(Kind kind, std::string_view frame) {
  if (kind != Kind::Request && kind != Kind::Control) return Admission::Malformed;
  const auto bound = kind == Kind::Request ? kMaximumRequestFrameBytes : kMaximumControlFrameBytes;
  if (frame.size() > bound) return Admission::Oversized;
  if (frame.empty() || frame.back() != '\n' ||
      frame.substr(0, frame.size() - 1).find('\n') != std::string_view::npos ||
      frame.find('\0') != std::string_view::npos || frame.find('\r') != std::string_view::npos)
    return Admission::Malformed;
  std::unique_lock<std::mutex> lock(kind == Kind::Request ? request_mutex_ : control_mutex_,
                                    std::try_to_lock);
  if (!lock.owns_lock()) return Admission::Busy;
  if (state_ != State::Open || terminal_ != 0) return Admission::Closed;
  if (next_ == std::numeric_limits<std::uint64_t>::max()) return Admission::Exhausted;
  const std::size_t begin = kind == Kind::Request ? 0 : kRequestCapacity;
  const std::size_t end = kind == Kind::Request ? kRequestCapacity
                                                : kRequestCapacity + kControlCapacity;
  for (std::size_t i = begin; i < end; ++i) {
    auto &slot = slots_[i];
    if (slot.state != SlotState::Free) continue;
    try {
      std::string owned(frame);
      const auto identity = NextIdentity();
      if (!identity) return Admission::Exhausted;
      slot.identity = identity;
      slot.frame.swap(owned);
    } catch (const std::bad_alloc &) {
      return Admission::NoMemory;
    }
    slot.bytes = frame.size();
    slot.state = SlotState::Queued;
    Notify();
    return Admission::Accepted;
  }
  return Admission::Full;
}

BridgeOutputOwner::Admission BridgeOutputOwner::ReserveObservation(ObservationTicket &ticket) {
  std::lock_guard<std::mutex> lock(observation_mutex_);
  if (state_ != State::Open || terminal_ != 0) return Admission::Closed;
  if (next_ == std::numeric_limits<std::uint64_t>::max()) return Admission::Exhausted;
  for (std::size_t i = kRequestCapacity + kControlCapacity; i < slots_.size(); ++i) {
    auto &slot = slots_[i];
    if (slot.state != SlotState::Free) continue;
    const auto identity = NextIdentity();
    if (!identity) return Admission::Exhausted;
    slot.identity = identity;
    slot.state = SlotState::Reserved;
    ticket = {i, slot.identity};
    return Admission::Accepted;
  }
  return Admission::Full;
}

BridgeOutputOwner::Admission BridgeOutputOwner::CommitObservation(const ObservationTicket &ticket,
                                                                  std::string_view frame) {
  if (frame.size() > kMaximumControlFrameBytes) return Admission::Oversized;
  if (frame.empty() || frame.back() != '\n' ||
      frame.substr(0, frame.size() - 1).find('\n') != std::string_view::npos ||
      frame.find('\0') != std::string_view::npos || frame.find('\r') != std::string_view::npos ||
      ticket.slot < kRequestCapacity + kControlCapacity || ticket.slot >= slots_.size() ||
      ticket.identity == 0)
    return Admission::Malformed;
  std::lock_guard<std::mutex> lock(observation_mutex_);
  if (state_ != State::Open || terminal_ != 0) return Admission::Closed;
  auto &slot = slots_[ticket.slot];
  if (slot.state != SlotState::Reserved || slot.identity != ticket.identity)
    return Admission::Malformed;
  try {
    std::string owned(frame);
    slot.frame.swap(owned);
  } catch (const std::bad_alloc &) {
    return Admission::NoMemory;
  }
  slot.bytes = frame.size();
  slot.state = SlotState::Queued;
  Notify();
  return Admission::Accepted;
}

BridgeOutputOwner::Admission BridgeOutputOwner::Finish(std::string_view frame) {
  if (frame.size() > kMaximumControlFrameBytes) return Admission::Oversized;
  if (frame.empty() || frame.back() != '\n' ||
      frame.substr(0, frame.size() - 1).find('\n') != std::string_view::npos ||
      frame.find('\0') != std::string_view::npos || frame.find('\r') != std::string_view::npos)
    return Admission::Malformed;
  std::scoped_lock lock(request_mutex_, control_mutex_, observation_mutex_, writer_mutex_);
  if (state_ != State::Open || terminal_ != 0) return Admission::Closed;
  if (next_ == std::numeric_limits<std::uint64_t>::max()) return Admission::Exhausted;
  std::string owned;
  try {
    owned.assign(frame);
  } catch (const std::bad_alloc &) {
    return Admission::NoMemory;
  }
  // At most one slot is Writing, leaving at least three control slots.
  for (auto &slot : slots_)
    if (slot.state != SlotState::Writing) slot.Discard();
  for (std::size_t i = kRequestCapacity; i < kRequestCapacity + kControlCapacity; ++i) {
    auto &slot = slots_[i];
    if (slot.state != SlotState::Free) continue;
    slot.frame.swap(owned);
    slot.bytes = frame.size();
    terminal_ = slot.identity = ++next_;
    slot.state = SlotState::Queued;
    Notify();
    return Admission::Accepted;
  }
  std::_Exit(kUnjoinedExit);
}

std::optional<std::size_t> BridgeOutputOwner::First(std::size_t begin, std::size_t end,
                                                    std::uint64_t through) const {
  std::optional<std::size_t> selected;
  for (std::size_t i = begin; i < end; ++i)
    if (slots_[i].state.load() == SlotState::Queued && slots_[i].identity <= through &&
        (!selected || slots_[i].identity < slots_[*selected].identity))
      selected = i;
  return selected;
}

std::optional<std::size_t> BridgeOutputOwner::Select() const {
  // A producer can publish into a slot we have already scanned. Ignore
  // later admissions throughout this pass so they cannot overtake it.
  const auto through = next_.load();
  const auto control = First(kRequestCapacity, kRequestCapacity + kControlCapacity, through);
  if (control) return control;
  const auto request = First(0, kRequestCapacity, through);
  const auto observation = First(kRequestCapacity + kControlCapacity, slots_.size(), through);
  if (observation && (!request || slots_[*observation].identity < slots_[*request].identity))
    return observation;
  return request;
}

// End takes every publisher lock before the writer may close either end
// of its private pipe. Notify always runs under at least one such lock.
// A full pipe already has a pending wake. Cancellation and consumer loss
// are checked on the bounded poll even if a signal interrupts the write.
void BridgeOutputOwner::Notify() {
  const int descriptor = waiting_.exchange(-1);
  if (descriptor >= 0) {
    constexpr char pulse = 1;
    const auto count = write(descriptor, &pulse, 1);
    if (count != 1 && !(count < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR)))
      std::_Exit(kUnjoinedExit);
  }
}

std::optional<BridgeOutputOwner::Pending> BridgeOutputOwner::Take(const std::atomic<bool> &stop,
                                                                  int signal) {
  std::lock_guard<std::mutex> lock(writer_mutex_);
  if (state_ != State::Open || stop.load()) return std::nullopt;
  // Arm before scanning. Publication either precedes this scan or posts
  // a durable wake. A concurrent post for a frame we take is harmless.
  waiting_ = signal;
  const auto selected = Select();
  if (!selected) return std::nullopt;
  waiting_ = -1;
  auto &slot = slots_[*selected];
  slot.state = SlotState::Writing;
  return Pending{*selected, slot.identity, std::move(slot.frame)};
}

bool BridgeOutputOwner::Release(Pending &pending) {
  std::lock_guard<std::mutex> lock(writer_mutex_);
  auto &slot = slots_[pending.slot];
  if (slot.state != SlotState::Writing || slot.identity != pending.identity)
    std::_Exit(kUnjoinedExit);
  // Free the writer's bytes before releasing the charged slot.
  std::string{}.swap(pending.frame);
  slot.Discard();
  return pending.identity == terminal_;
}

BridgeOutputOwner::State BridgeOutputOwner::End(State state) {
  State terminal;
  bool notify = false;
  {
    std::scoped_lock lock(request_mutex_, control_mutex_, observation_mutex_, writer_mutex_);
    if (state_ == State::Open) {
      state_ = state;
      for (auto &slot : slots_)
        if (slot.state != SlotState::Writing) slot.Discard();
      notify = true;
    }
    terminal = state_;
    Notify();
  }
  // An SDK callback may hold custody while admitting output. Never acquire
  // custody or call the notification port under an output lock.
  if (notify) {
    custody_.Close();
    sink_.Closed();
  }
  return terminal;
}

void BridgeOutputOwner::Close() { End(State::Ended); }
bool BridgeOutputOwner::Closed() {
  std::lock_guard<std::mutex> lock(writer_mutex_);
  return state_ != State::Open;
}

BridgeOutputOwner::State BridgeOutputOwner::Run(int descriptor, const std::atomic<bool> &stop) {
  {
    std::lock_guard<std::mutex> lock(writer_mutex_);
    if (running_) return State::AlreadyRunning;
    if (state_ != State::Open) return state_;
    running_ = true;
  }
  const int flags = fcntl(descriptor, F_GETFL);
  WakePipe wake;
  if (flags < 0 || !wake.Open() || fcntl(descriptor, F_SETFL, flags | O_NONBLOCK) != 0)
    End(State::Write);
  else {
    while (!Closed()) {
      if (stop.load()) {
        End(State::Cancelled);
        break;
      }
      auto pending = Take(stop, wake.Signal());
      if (!pending) {
        if (stop.load()) End(State::Cancelled);
        else if (Closed()) break;
        else if (!wake.Wait()) End(State::Write);
        else {
          // A consumer can disappear after the last frame was sent while its
          // result is still pending. Detect loss even with an empty queue.
          // Request write readiness: macOS does not report a pipe's reader
          // loss when the requested event mask is empty.
          pollfd lifetime{descriptor, POLLOUT, 0};
          const int alive = poll(&lifetime, 1, 0);
          if ((alive < 0 && errno != EINTR) || (lifetime.revents & (POLLERR | POLLHUP | POLLNVAL)))
            End(State::Write);
        }
        continue;
      }
      std::size_t sent = 0;
      while (sent < pending->frame.size() && !Closed()) {
        if (stop.load()) {
          End(State::Cancelled);
          break;
        }
        pollfd writable{descriptor, POLLOUT, 0};
        const int ready = poll(&writable, 1, 50);
        if (ready < 0 && errno == EINTR) continue;
        if (ready < 0 || (writable.revents & (POLLERR | POLLHUP | POLLNVAL))) {
          End(State::Write);
          break;
        }
        if (ready == 0) continue;
        const auto count = write(descriptor, pending->frame.data() + sent,
                                 pending->frame.size() - sent);
        if (count > 0) sent += static_cast<std::size_t>(count);
        else if (count < 0 && (errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK)) continue;
        else {
          End(State::Write);
          break;
        }
      }
      if (Release(*pending)) End(State::Ended);
    }
    if (fcntl(descriptor, F_SETFL, flags) != 0) {
      std::scoped_lock lock(request_mutex_, control_mutex_, observation_mutex_, writer_mutex_);
      state_ = State::Write;
    }
  }
  {
    std::lock_guard<std::mutex> lock(writer_mutex_);
    running_ = false;
    return state_;
  }
}

} // namespace wotex::matter
