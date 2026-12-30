#include "wotex_matter/bridge_output.hpp"

#include <cassert>
#include <cerrno>
#include <chrono>
#include <csignal>
#include <cstdlib>
#include <fcntl.h>
#include <future>
#include <iostream>
#include <limits>
#include <new>
#include <poll.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <thread>
#include <unistd.h>
#include <vector>

namespace {
std::atomic<bool> allocation_failure{false};
}
void *operator new(std::size_t size) {
  if (allocation_failure.exchange(false)) throw std::bad_alloc();
  if (auto *memory = std::malloc(size == 0 ? 1 : size)) return memory;
  throw std::bad_alloc();
}
void *operator new[](std::size_t size) { return ::operator new(size); }
void operator delete(void *memory) noexcept { std::free(memory); }
void operator delete[](void *memory) noexcept { std::free(memory); }
void operator delete(void *memory, std::size_t) noexcept { std::free(memory); }
void operator delete[](void *memory, std::size_t) noexcept { std::free(memory); }

namespace wotex::matter {
struct BridgeOutputOwnerTestAccess {
  static bool Writing(BridgeOutputOwner &owner) {
    std::scoped_lock lock(owner.request_mutex_, owner.control_mutex_, owner.observation_mutex_,
                          owner.writer_mutex_);
    for (const auto &slot : owner.slots_)
      if (slot.state == BridgeOutputOwner::SlotState::Writing) return true;
    return false;
  }
  static std::size_t Bytes(BridgeOutputOwner &owner, BridgeOutputOwner::Kind kind) {
    std::scoped_lock lock(owner.request_mutex_, owner.control_mutex_, owner.observation_mutex_,
                          owner.writer_mutex_);
    const auto begin = kind == BridgeOutputOwner::Kind::Request ? 0 : owner.kRequestCapacity;
    const auto end = kind == BridgeOutputOwner::Kind::Request
        ? owner.kRequestCapacity
        : owner.kRequestCapacity + owner.kControlCapacity;
    std::size_t result = 0;
    for (std::size_t i = begin; i < end; ++i) result += owner.slots_[i].bytes;
    return result;
  }
  static void Exhaust(BridgeOutputOwner &owner, std::uint64_t left = 0) {
    std::scoped_lock lock(owner.request_mutex_, owner.control_mutex_, owner.observation_mutex_,
                          owner.writer_mutex_);
    owner.next_ = std::numeric_limits<std::uint64_t>::max() - left;
  }
  static std::size_t ObservationCharge(BridgeOutputOwner &owner) {
    std::scoped_lock lock(owner.request_mutex_, owner.control_mutex_, owner.observation_mutex_,
                          owner.writer_mutex_);
    std::size_t result = 0;
    for (std::size_t i = owner.kRequestCapacity + owner.kControlCapacity; i < owner.slots_.size();
         ++i)
      if (owner.slots_[i].state != BridgeOutputOwner::SlotState::Free) ++result;
    return result;
  }
  static void Idle(BridgeOutputOwner &owner, int wake) {
    std::atomic<bool> stop{false};
    assert(!owner.Take(stop, wake));
  }
  static void IndependentPublishers(BridgeOutputOwner &owner) {
    using Output = BridgeOutputOwner;
    for (auto *held : {&owner.request_mutex_, &owner.control_mutex_, &owner.observation_mutex_}) {
      std::unique_lock<std::mutex> paused(*held);
      auto submitting = std::async(std::launch::async, [&] {
        if (held != &owner.request_mutex_ &&
            owner.Push(Output::Kind::Request, "request\n") != Output::Admission::Accepted)
          return false;
        if (held != &owner.control_mutex_ &&
            owner.Push(Output::Kind::Control, "control\n") != Output::Admission::Accepted)
          return false;
        if (held == &owner.observation_mutex_) return true;
        Output::ObservationTicket ticket;
        return owner.ReserveObservation(ticket) == Output::Admission::Accepted &&
            owner.CommitObservation(ticket, "observed\n") == Output::Admission::Accepted;
      });
      const auto done = submitting.wait_for(std::chrono::seconds(3));
      paused.unlock();
      assert(done == std::future_status::ready && submitting.get());
    }
  }
  static void PauseWriter(BridgeOutputOwner &owner) {
    std::unique_lock<std::mutex> writer(owner.writer_mutex_);
    auto submitting = std::async(std::launch::async, [&] {
      for (std::size_t i = 0; i < owner.kRequestCapacity; ++i)
        if (owner.Push(BridgeOutputOwner::Kind::Request, "request\n") !=
            BridgeOutputOwner::Admission::Accepted)
          return false;
      return owner.Push(BridgeOutputOwner::Kind::Request, "overflow\n") ==
          BridgeOutputOwner::Admission::Full &&
          owner.Push(BridgeOutputOwner::Kind::Control, "control\n") ==
          BridgeOutputOwner::Admission::Accepted;
    });
    const auto done = submitting.wait_for(std::chrono::seconds(3));
    writer.unlock();
    assert(done == std::future_status::ready && submitting.get());
  }
  static BridgeOutputOwner::Admission Busy(BridgeOutputOwner &owner) {
    std::lock_guard<std::mutex> lock(owner.control_mutex_);
    auto result = BridgeOutputOwner::Admission::Accepted;
    std::thread contender([&] { result = owner.Push(BridgeOutputOwner::Kind::Control, "test\n"); });
    contender.join();
    return result;
  }
};
}

using namespace wotex::matter;
namespace {
using Output = BridgeOutputOwner;
using Kind = Output::Kind;
using Admission = Output::Admission;
using State = Output::State;
using Handoff = BridgeConsumerHandoff;

class Clock final : public BridgeHandoffClock {
 public:
  std::uint64_t NowMs() noexcept override {
    return std::chrono::duration_cast<std::chrono::milliseconds>(
               std::chrono::steady_clock::now().time_since_epoch())
        .count();
  }
};
class Sink final : public BridgeOutputSink {
 public:
  explicit Sink(BridgeHandoffOwner &owner) : owner_(owner) {}
  void Closed() noexcept override {
    // Reenter custody to prove closure unlocks it before notifying.
    owner_.With([&](auto &core, auto) { assert(core.closed()); });
    ++closed;
  }
  BridgeHandoffOwner &owner_;
  std::atomic<unsigned> closed{0};
};
struct Fixture {
  Handoff core{{1}};
  Clock clock;
  BridgeHandoffOwner custody{core, clock};
  Sink sink{custody};
  Output output{custody, sink};
  Handoff::Ticket Reserve() {
    Handoff::Ticket ticket;
    custody.With([&](auto &owner, auto now) {
      assert(owner.Reserve(now, now + 500, ticket) == Handoff::Admission::Reserved);
    });
    return ticket;
  }
  void Drain(const Handoff::Ticket &ticket) {
    Handoff::Outcome result = Handoff::Outcome::Unknown;
    assert(custody.Wait(ticket, result) == Handoff::Consume::Completed &&
           result == Handoff::Outcome::Closed);
  }
};
std::string Maximum() { return std::string(Output::kMaximumRequestFrameBytes - 1, 'r') + '\n'; }

void WriterDoesNotCompete() {
  Fixture fixture;
  BridgeOutputOwnerTestAccess::PauseWriter(fixture.output);
  assert(BridgeOutputOwnerTestAccess::Bytes(fixture.output, Kind::Request) ==
         Output::kRequestCapacity * 8);
  assert(BridgeOutputOwnerTestAccess::Bytes(fixture.output, Kind::Control) == 8);
  fixture.output.Close();
}

void PublishersDoNotCompete() {
  Fixture fixture;
  auto &owner = fixture.output;
  BridgeOutputOwnerTestAccess::IndependentPublishers(owner);
  assert(BridgeOutputOwnerTestAccess::Bytes(owner, Kind::Request) == 16);
  assert(BridgeOutputOwnerTestAccess::Bytes(owner, Kind::Control) == 16);
  assert(BridgeOutputOwnerTestAccess::ObservationCharge(owner) == 2);
  owner.Close();
}

void LastIdentityIsExclusive() {
  Fixture fixture;
  auto &owner = fixture.output;
  BridgeOutputOwnerTestAccess::Exhaust(owner, 1);
  std::promise<void> start;
  auto ready = start.get_future().share();
  auto push = [&](Kind kind) {
    ready.wait();
    return owner.Push(kind, "frame\n");
  };
  auto request = std::async(std::launch::async, push, Kind::Request);
  auto control = std::async(std::launch::async, push, Kind::Control);
  Output::ObservationTicket ticket{7, 42};
  auto receipt = std::async(std::launch::async, [&] {
    ready.wait();
    return owner.ReserveObservation(ticket);
  });
  start.set_value();
  const auto a = request.get(), b = control.get(), c = receipt.get();
  unsigned accepted = 0;
  for (auto result : {a, b, c}) {
    assert(result == Admission::Accepted || result == Admission::Exhausted);
    if (result == Admission::Accepted) ++accepted;
  }
  assert(accepted == 1);
  assert(BridgeOutputOwnerTestAccess::Bytes(owner, Kind::Request) ==
         (a == Admission::Accepted ? 6 : 0));
  assert(BridgeOutputOwnerTestAccess::Bytes(owner, Kind::Control) ==
         (b == Admission::Accepted ? 6 : 0));
  if (c == Admission::Accepted) {
    assert(ticket.identity == std::numeric_limits<std::uint64_t>::max());
    assert(owner.CommitObservation(ticket, "observed\n") == Admission::Accepted);
  } else {
    assert(ticket.slot == 7 && ticket.identity == 42);
  }
  assert(owner.Push(Kind::Request, "again\n") == Admission::Exhausted);
  assert(owner.Finish("end\n") == Admission::Exhausted);
  owner.Close();
}

void ReusedSlotsStayOrdered() {
  Fixture fixture;
  int descriptors[2];
  assert(pipe(descriptors) == 0);
  std::atomic<bool> stop{false};
  State terminal = State::Open;
  std::thread writer([&] { terminal = fixture.output.Run(descriptors[1], stop); });
  const auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(10);
  // One previous frame can still be charged on return from read. Each
  // new batch fits without waiting for that slot or retrying any push.
  for (unsigned batch = 0; batch < 64; ++batch) {
    std::string expected;
    for (unsigned i = 0; i < Output::kRequestCapacity - 1; ++i) {
      const auto frame = std::to_string(batch) + "-" + std::to_string(i) + "\n";
      assert(fixture.output.Push(Kind::Request, frame) == Admission::Accepted);
      expected += frame;
    }
    std::string received;
    while (received.size() < expected.size()) {
      assert(std::chrono::steady_clock::now() < deadline);
      pollfd readable{descriptors[0], POLLIN, 0};
      assert(poll(&readable, 1, 100) >= 0);
      if (!(readable.revents & POLLIN)) continue;
      std::array<char, 128> bytes{};
      const auto count = read(descriptors[0], bytes.data(), bytes.size());
      assert(count > 0);
      received.append(bytes.data(), static_cast<std::size_t>(count));
    }
    assert(received == expected);
  }
  fixture.output.Close();
  writer.join();
  assert(terminal == State::Ended && fixture.sink.closed == 1);
  assert(close(descriptors[0]) == 0 && close(descriptors[1]) == 0);
}

void WakeBeforePoll() {
  // Exercise the exact gap between the last empty scan and poll, without
  // scheduling races or a timing threshold. The producer posts only once.
  for (const bool saturated : {false, true}) {
    Fixture fixture;
    int wake[2];
    assert(pipe(wake) == 0);
    for (const int descriptor : wake) assert(fcntl(descriptor, F_SETFL, O_NONBLOCK) == 0);
    if (saturated) {
      std::array<char, 512> padding{};
      while (write(wake[1], padding.data(), padding.size()) > 0) {}
      while (write(wake[1], padding.data(), 1) > 0) {}
      assert(errno == EAGAIN || errno == EWOULDBLOCK);
    }
    BridgeOutputOwnerTestAccess::Idle(fixture.output, wake[1]);
    assert(fixture.output.Push(Kind::Request, "request\n") == Admission::Accepted);
    assert(fixture.output.Push(Kind::Control, "control\n") == Admission::Accepted);
    pollfd signal{wake[0], POLLIN, 0};
    assert(poll(&signal, 1, 0) == 1 && signal.revents == POLLIN);
    if (!saturated) {
      std::array<char, 2> pulses{};
      assert(read(wake[0], pulses.data(), pulses.size()) == 1);
    }
    fixture.output.Close();
    assert(fixture.sink.closed == 1);
    for (const int descriptor : wake) assert(close(descriptor) == 0);
  }
}

void WakePipeUnavailable() {
  int descriptors[2];
  assert(pipe(descriptors) == 0);
  const int flags = fcntl(descriptors[1], F_GETFL);
  assert(flags >= 0);
  const auto child = fork();
  assert(child >= 0);
  if (child == 0) {
    {
      Fixture fixture;
      std::atomic<bool> stop{false};
      assert(fixture.output.Push(Kind::Request, "request\n") == Admission::Accepted);
      struct rlimit limit{};
      assert(getrlimit(RLIMIT_NOFILE, &limit) == 0);
      limit.rlim_cur = 0;
      assert(setrlimit(RLIMIT_NOFILE, &limit) == 0);
      assert(fixture.output.Run(descriptors[1], stop) == State::Write);
      assert(fixture.sink.closed == 1 &&
             fixture.output.Push(Kind::Control, "later\n") == Admission::Closed);
    }
    std::_Exit(0);
  }
  int status = 0;
  assert(waitpid(child, &status, 0) == child && WIFEXITED(status) && WEXITSTATUS(status) == 0);
  assert(fcntl(descriptors[1], F_GETFL) == flags);
  assert(close(descriptors[1]) == 0);
  char byte;
  assert(read(descriptors[0], &byte, 1) == 0);
  assert(close(descriptors[0]) == 0);
}

void AdmissionBounds() {
  Fixture fixture;
  auto &output = fixture.output;
  for (const auto &bytes : {std::string{}, std::string("missing LF"), std::string("\n\n"),
                            std::string("bad\r\n"), std::string("bad\0\n", 5)})
    assert(output.Push(Kind::Request, bytes) == Admission::Malformed);
  // NOLINTNEXTLINE(clang-analyzer-optin.core.EnumCastOutOfRange): deliberately forge an unsupported scoped-enum value to verify structured refusal.
  assert(output.Push(static_cast<Kind>(99), "test\n") == Admission::Malformed);
  assert(output.Push(Kind::Request, Maximum() + '\n') == Admission::Oversized);
  assert(output.Push(Kind::Control, std::string(512, 'c') + '\n') == Admission::Oversized);
  assert(BridgeOutputOwnerTestAccess::Busy(output) == Admission::Busy);
  auto maximum = Maximum();
  allocation_failure = true;
  assert(output.Push(Kind::Request, maximum) == Admission::NoMemory);
  for (unsigned i = 0; i < Output::kRequestCapacity; ++i) {
    assert(output.Push(Kind::Request, maximum) == Admission::Accepted);
  }
  maximum[0] = 'x'; // Caller storage is never retained.
  assert(output.Push(Kind::Request, maximum) == Admission::Full);
  const std::string control = std::string(511, 'c') + '\n';
  for (unsigned i = 0; i < Output::kControlCapacity; ++i)
    assert(output.Push(Kind::Control, control) == Admission::Accepted);
  assert(output.Push(Kind::Control, control) == Admission::Full);
  assert(BridgeOutputOwnerTestAccess::Bytes(output, Kind::Request) ==
         Output::kRequestCapacity * Output::kMaximumRequestFrameBytes);
  assert(BridgeOutputOwnerTestAccess::Bytes(output, Kind::Control) ==
         Output::kControlCapacity * Output::kMaximumControlFrameBytes);
  output.Close();
  output.Close();
  assert(fixture.sink.closed == 1 && output.Push(Kind::Control, control) == Admission::Closed);
  assert(BridgeOutputOwnerTestAccess::Bytes(output, Kind::Request) == 0);
  Fixture exhausted;
  BridgeOutputOwnerTestAccess::Exhaust(exhausted.output);
  assert(exhausted.output.Push(Kind::Request, "test\n") == Admission::Exhausted);
}

void Blocked(bool cancel, bool initially_nonblocking) {
  Fixture fixture;
  const auto ticket = fixture.Reserve();
  const auto maximum = Maximum();
  for (unsigned i = 0; i < Output::kRequestCapacity; ++i)
    assert(fixture.output.Push(Kind::Request, maximum) == Admission::Accepted);
  int descriptors[2];
  assert(pipe(descriptors) == 0);
  assert(fcntl(descriptors[1], F_SETFL, O_APPEND | (initially_nonblocking ? O_NONBLOCK : 0)) == 0);
  const int flags = fcntl(descriptors[1], F_GETFL);
  assert(flags >= 0);
  std::atomic<bool> stop{false};
  State terminal = State::Open;
  std::thread writer([&] { terminal = fixture.output.Run(descriptors[1], stop); });
  char first;
  assert(read(descriptors[0], &first, 1) == 1 && first == 'r');
  assert(BridgeOutputOwnerTestAccess::Bytes(fixture.output, Kind::Request) ==
         Output::kRequestCapacity * maximum.size());
  const auto full = fixture.output.Push(Kind::Request, maximum);
  assert(full == Admission::Full || full == Admission::Busy);
  // Contention refusal is explicit; this fixture retries only to inspect the
  // reserved control capacity while the writer remains blocked on the pipe.
  auto control = Admission::Busy;
  while (control == Admission::Busy) control = fixture.output.Push(Kind::Control, "control\n");
  assert(control == Admission::Accepted);
  assert(fixture.output.Run(-1, stop) == State::AlreadyRunning);
  if (cancel) stop = true;
  else assert(close(descriptors[0]) == 0);
  fixture.Drain(ticket);
  writer.join();
  assert(terminal == (cancel ? State::Cancelled : State::Write) && fixture.sink.closed == 1);
  assert(BridgeOutputOwnerTestAccess::Bytes(fixture.output, Kind::Request) == 0);
  assert(BridgeOutputOwnerTestAccess::Bytes(fixture.output, Kind::Control) == 0);
  // macOS exposes kernel write-history bits through F_GETFL. Compare the
  // public status flags, including every F_SETFL flag and the access mode.
  constexpr int status_flags = O_ACCMODE | O_APPEND | O_ASYNC | O_SYNC | O_DSYNC | O_NONBLOCK;
  const int restored = fcntl(descriptors[1], F_GETFL);
  assert(restored >= 0 && (restored & status_flags) == (flags & status_flags));
  if (cancel) assert(close(descriptors[0]) == 0);
  assert(close(descriptors[1]) == 0);
}

void Ordering() {
  Fixture fixture;
  std::string first = Maximum(), second = "second\n", control = "control\n";
  const std::string third = "third\n", next_control = "control-two\n";
  const auto expected = first + control + next_control + second + third;
  assert(fixture.output.Push(Kind::Request, first) == Admission::Accepted);
  assert(fixture.output.Push(Kind::Request, second) == Admission::Accepted);
  assert(fixture.output.Push(Kind::Request, third) == Admission::Accepted);
  first[0] = 'x';
  int descriptors[2];
  assert(pipe(descriptors) == 0);
  std::atomic<bool> stop{false};
  State terminal = State::Open;
  std::thread writer([&] { terminal = fixture.output.Run(descriptors[1], stop); });
  std::string received(1, '\0');
  assert(read(descriptors[0], received.data(), 1) == 1 && received[0] == 'r');
  auto pushed = Admission::Busy;
  while (pushed == Admission::Busy) pushed = fixture.output.Push(Kind::Control, control);
  assert(pushed == Admission::Accepted);
  pushed = Admission::Busy;
  while (pushed == Admission::Busy) pushed = fixture.output.Push(Kind::Control, next_control);
  assert(pushed == Admission::Accepted);
  control[0] = 'x';
  std::array<char, 8192> chunk{};
  while (received.size() < expected.size()) {
    const auto count = read(descriptors[0], chunk.data(),
                            std::min(chunk.size(), expected.size() - received.size()));
    assert(count > 0);
    received.append(chunk.data(), static_cast<std::size_t>(count));
  }
  assert(received == expected);
  fixture.output.Close();
  writer.join();
  assert(terminal == State::Ended && fixture.sink.closed == 1);
  assert(close(descriptors[0]) == 0 && close(descriptors[1]) == 0);
}

void IdleAndFailure() {
  Fixture fixture;
  const auto ticket = fixture.Reserve();
  int descriptors[2];
  assert(pipe(descriptors) == 0);
  assert(fcntl(descriptors[1], F_SETFL, O_NONBLOCK) == 0);
  const int flags = fcntl(descriptors[1], F_GETFL);
  std::atomic<bool> stop{false};
  State terminal = State::Open;
  std::thread writer([&] { terminal = fixture.output.Run(descriptors[1], stop); });
  stop = true;
  fixture.Drain(ticket);
  writer.join();
  assert(terminal == State::Cancelled && fcntl(descriptors[1], F_GETFL) == flags);
  assert(close(descriptors[0]) == 0 && close(descriptors[1]) == 0);
  assert(fixture.output.Run(-1, stop) == State::Cancelled);
  Fixture failed;
  const auto pending = failed.Reserve();
  assert(failed.output.Run(-1, stop) == State::Write);
  failed.Drain(pending);
  assert(failed.sink.closed == 1);
  Fixture lost;
  const auto awaiting = lost.Reserve();
  assert(pipe(descriptors) == 0);
  stop = false;
  std::thread idle([&] { terminal = lost.output.Run(descriptors[1], stop); });
  assert(close(descriptors[0]) == 0);
  lost.Drain(awaiting);
  idle.join();
  assert(terminal == State::Write && lost.sink.closed == 1);
  assert(close(descriptors[1]) == 0);
}

void LockOrdering() {
  Fixture fixture;
  std::future<void> closing;
  fixture.custody.With([&](auto &, auto) {
    closing = std::async(std::launch::async, [&] { fixture.output.Close(); });
    // The closer has retired output admission but waits for this custody
    // callback. Push must still return, proving no output-to-custody lock cycle.
    auto status = Admission::Accepted;
    while (status != Admission::Closed) {
      status = fixture.output.Push(Kind::Control, "test\n");
      assert(status == Admission::Accepted || status == Admission::Busy ||
             status == Admission::Full || status == Admission::Closed);
      std::this_thread::yield();
    }
  });
  assert(closing.wait_for(std::chrono::seconds(1)) == std::future_status::ready);
  closing.get();
  assert(fixture.sink.closed == 1);
}

void Concurrent() {
  Fixture fixture;
  std::atomic<unsigned> accepted{0}, refused{0};
  std::vector<std::thread> producers;
  producers.reserve(32);
  const auto maximum = Maximum();
  for (unsigned i = 0; i < 32; ++i)
    producers.emplace_back([&] {
      const auto result = fixture.output.Push(Kind::Request, maximum);
      if (result == Admission::Accepted) ++accepted;
      else {
        assert(result == Admission::Busy || result == Admission::Full);
        ++refused;
      }
    });
  for (auto &producer : producers) producer.join();
  assert(accepted <= Output::kRequestCapacity && accepted + refused == 32);
  assert(BridgeOutputOwnerTestAccess::Bytes(fixture.output, Kind::Request) ==
         accepted * maximum.size());
  fixture.output.Close();
}

void TerminalFrame() {
  Fixture fixture;
  auto &output = fixture.output;
  assert(output.Push(Kind::Control, "discard-control\n") == Admission::Accepted);
  assert(output.Push(Kind::Request, "discard-request\n") == Admission::Accepted);
  for (const auto &bytes : {std::string{}, std::string("missing LF"), std::string("\n\n"),
                            std::string("bad\r\n"), std::string("bad\0\n", 5)})
    assert(output.Finish(bytes) == Admission::Malformed);
  assert(output.Finish(std::string(512, 'x') + '\n') == Admission::Oversized);
  const auto final_frame = std::string(64, 'x') + '\n';
  allocation_failure = true;
  assert(output.Finish(final_frame) == Admission::NoMemory);
  assert(BridgeOutputOwnerTestAccess::Bytes(output, Kind::Request) == 16);
  for (unsigned i = 1; i < Output::kControlCapacity; ++i)
    assert(output.Push(Kind::Control, "discard-control\n") == Admission::Accepted);
  assert(output.Finish("closed\n") == Admission::Accepted);
  assert(output.Push(Kind::Request, "late\n") == Admission::Closed);
  assert(output.Finish("duplicate\n") == Admission::Closed);
  int descriptors[2];
  assert(pipe(descriptors) == 0);
  std::atomic<bool> stop{false};
  assert(output.Run(descriptors[1], stop) == State::Ended && fixture.sink.closed == 1);
  assert(close(descriptors[1]) == 0);
  char bytes[32];
  const auto count = read(descriptors[0], bytes, sizeof(bytes));
  assert(count == 7 && std::string(bytes, static_cast<std::size_t>(count)) == "closed\n");
  assert(read(descriptors[0], bytes, sizeof(bytes)) == 0);
  assert(close(descriptors[0]) == 0);

  Fixture active;
  const auto maximum = Maximum();
  assert(active.output.Push(Kind::Request, maximum) == Admission::Accepted);
  assert(pipe(descriptors) == 0);
  State terminal = State::Open;
  std::thread writer([&] { terminal = active.output.Run(descriptors[1], stop); });
  while (!BridgeOutputOwnerTestAccess::Writing(active.output)) std::this_thread::yield();
  assert(active.output.Finish("closed\n") == Admission::Accepted);
  assert(fcntl(descriptors[0], F_SETFL, O_NONBLOCK) == 0);
  std::string received;
  const auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(5);
  while (received.size() < maximum.size() + 7 && std::chrono::steady_clock::now() < deadline) {
    const auto got = read(descriptors[0], bytes, sizeof(bytes));
    if (got > 0) received.append(bytes, static_cast<std::size_t>(got));
    else std::this_thread::yield();
  }
  assert(received == maximum + "closed\n");
  writer.join();
  assert(terminal == State::Ended && active.sink.closed == 1);
  assert(close(descriptors[0]) == 0 && close(descriptors[1]) == 0);

  Fixture exhausted;
  assert(exhausted.output.Push(Kind::Request, "preserve\n") == Admission::Accepted);
  BridgeOutputOwnerTestAccess::Exhaust(exhausted.output);
  assert(exhausted.output.Finish("closed\n") == Admission::Exhausted &&
         BridgeOutputOwnerTestAccess::Bytes(exhausted.output, Kind::Request) == 9);
  exhausted.output.Close();
  assert(exhausted.output.Finish("closed\n") == Admission::Closed);
  for (bool cancelled : {false, true}) {
    Fixture lost;
    assert(lost.output.Finish("closed\n") == Admission::Accepted);
    assert(pipe(descriptors) == 0);
    stop = cancelled;
    if (!cancelled) assert(close(descriptors[0]) == 0);
    assert(lost.output.Run(descriptors[1], stop) == (cancelled ? State::Cancelled : State::Write));
    assert(lost.sink.closed == 1);
    assert(close(descriptors[1]) == 0);
    if (cancelled) {
      assert(read(descriptors[0], bytes, sizeof(bytes)) == 0);
      assert(close(descriptors[0]) == 0);
    }
  }
}

void MissingClose() {
  const auto child = fork();
  assert(child >= 0);
  if (child == 0) {
    {
      Fixture fixture;
      assert(fixture.output.Push(Kind::Control, "test\n") == Admission::Accepted);
    }
    std::_Exit(1);
  }
  int status = 0;
  assert(waitpid(child, &status, 0) == child && WIFEXITED(status) &&
         WEXITSTATUS(status) == Output::kUnjoinedExit);
}

void ObservationReservations() {
  Fixture fixture;
  auto &output = fixture.output;
  std::array<Output::ObservationTicket, Output::kObservationCapacity> receipts{};
  for (auto &receipt : receipts) assert(output.ReserveObservation(receipt) == Admission::Accepted);
  Output::ObservationTicket untouched{99, 999};
  assert(output.ReserveObservation(untouched) == Admission::Full && untouched.identity == 999);
  for (unsigned i = 0; i < Output::kRequestCapacity; ++i)
    assert(output.Push(Kind::Request, "request\n") == Admission::Accepted);
  for (unsigned i = 0; i < Output::kControlCapacity; ++i)
    assert(output.Push(Kind::Control, "control\n") == Admission::Accepted);
  assert(output.Push(Kind::Control, "extra\n") == Admission::Full);
  auto forged = receipts[0];
  ++forged.identity;
  assert(output.CommitObservation(forged, "receipt\n") == Admission::Malformed);
  assert(output.CommitObservation({}, "receipt\n") == Admission::Malformed);
  assert(output.CommitObservation(receipts[0], "missing LF") == Admission::Malformed);
  assert(output.CommitObservation(receipts[0], std::string(512, 'x') + '\n') ==
         Admission::Oversized);
  const std::string maximum = std::string(511, 'o') + '\n';
  allocation_failure = true;
  assert(output.CommitObservation(receipts[0], maximum) == Admission::NoMemory);
  assert(output.CommitObservation(receipts[0], maximum) == Admission::Accepted);
  assert(output.CommitObservation(receipts[0], maximum) == Admission::Malformed);
  assert(output.ReserveObservation(untouched) == Admission::Full && untouched.identity == 999);
  assert(BridgeOutputOwnerTestAccess::ObservationCharge(output) == 64);
  output.Close();
  assert(BridgeOutputOwnerTestAccess::ObservationCharge(output) == 0);
  assert(output.ReserveObservation(untouched) == Admission::Closed);
  assert(output.CommitObservation(receipts[1], "receipt\n") == Admission::Closed);

  Fixture exhausted;
  BridgeOutputOwnerTestAccess::Exhaust(exhausted.output);
  assert(exhausted.output.ReserveObservation(untouched) == Admission::Exhausted);
}

void ActiveObservationFinish() {
  Fixture fixture;
  auto &output = fixture.output;
  std::array<Output::ObservationTicket, Output::kObservationCapacity> receipts{};
  for (auto &receipt : receipts) assert(output.ReserveObservation(receipt) == Admission::Accepted);
  const std::string maximum = std::string(511, 'o') + '\n';
  assert(output.CommitObservation(receipts[0], maximum) == Admission::Accepted);
  int descriptors[2];
  assert(pipe(descriptors) == 0 && fcntl(descriptors[1], F_SETFL, O_NONBLOCK) == 0);
  std::array<char, 4096> padding{};
  padding.fill('p');
  std::size_t filled = 0;
  while (filled < 1048576) {
    const auto count = write(descriptors[1], padding.data(), padding.size());
    if (count > 0) filled += static_cast<std::size_t>(count);
    else {
      assert(count == -1 && (errno == EAGAIN || errno == EWOULDBLOCK));
      break;
    }
  }
  assert(filled > 0 && filled < 1048576);
  std::atomic<bool> stop{false};
  State terminal = State::Open;
  std::thread writer([&] { terminal = output.Run(descriptors[1], stop); });
  const auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(6);
  while (!BridgeOutputOwnerTestAccess::Writing(output) &&
         std::chrono::steady_clock::now() < deadline)
    std::this_thread::yield();
  assert(BridgeOutputOwnerTestAccess::Writing(output));
  Output::ObservationTicket extra;
  assert(output.ReserveObservation(extra) == Admission::Full);
  assert(BridgeOutputOwnerTestAccess::ObservationCharge(output) == 64);
  assert(output.Finish("closed\n") == Admission::Accepted);
  assert(BridgeOutputOwnerTestAccess::ObservationCharge(output) == 1);
  const std::string expected = std::string(filled, 'p') + maximum + "closed\n";
  std::string received;
  while (received.size() < expected.size() && std::chrono::steady_clock::now() < deadline) {
    pollfd readable{descriptors[0], POLLIN, 0};
    assert(poll(&readable, 1, 100) >= 0);
    if (!(readable.revents & POLLIN)) continue;
    const auto count = read(descriptors[0], padding.data(),
                            std::min(padding.size(), expected.size() - received.size()));
    assert(count > 0);
    received.append(padding.data(), static_cast<std::size_t>(count));
  }
  assert(received == expected);
  writer.join();
  assert(terminal == State::Ended && BridgeOutputOwnerTestAccess::ObservationCharge(output) == 0);
  assert(close(descriptors[0]) == 0 && close(descriptors[1]) == 0);
}
}

int main() {
  std::signal(SIGPIPE, SIG_IGN);
  WakePipeUnavailable();
  WriterDoesNotCompete();
  PublishersDoNotCompete();
  LastIdentityIsExclusive();
  WakeBeforePoll();
  ReusedSlotsStayOrdered();
  AdmissionBounds();
  Blocked(true, false);
  Blocked(false, false);
  Blocked(true, true);
  Blocked(false, true);
  Ordering();
  IdleAndFailure();
  LockOrdering();
  Concurrent();
  TerminalFrame();
  MissingClose();
  ObservationReservations();
  ActiveObservationFinish();
  std::cout << "bridge output credit, control ordering, cancellation and custody closure passed\n";
}
