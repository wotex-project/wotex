#ifndef WOTEX_THREAD_JOINER_OBSERVER_HPP
#define WOTEX_THREAD_JOINER_OBSERVER_HPP

#include <openthread/commissioner.h>
#include <openthread/thread.h>
#include <fcntl.h>
#include <unistd.h>
#include <cstdio>
#include <string>

namespace wotex::thread {
// Only the two simulation targets include this file. Each executable is
// copied into a fresh private directory. No SDK credentials cross this seam.
class JoinerObserver final {
 public:
  JoinerObserver() {
    char path[4096];
    const auto length = ::readlink("/proc/self/exe", path, sizeof path);
    if (length <= 0 || static_cast<std::size_t>(length) == sizeof path) fail();
    base_.assign(path, static_cast<std::size_t>(length));
  }

  bool blocked() const { return ::access((base_ + ".hold").c_str(), F_OK) == 0; }
  void started() { ++starts_; }

  void sample(otInstance *instance, bool joining) {
    std::uint16_t cursor = 0;
    otJoinerInfo info{};
    unsigned admissions = 0;
    if (otCommissionerGetState(instance) == OT_COMMISSIONER_STATE_ACTIVE) {
      while (otCommissionerGetNextJoinerInfo(instance, &cursor, &info) == OT_ERROR_NONE) {
        if (++admissions > 1) fail();
      }
    }
    otNeighborInfoIterator iterator = OT_NEIGHBOR_INFO_ITERATOR_INIT;
    otNeighborInfo neighbor{};
    Json peers = Json::array();
    while (otThreadGetNextNeighborInfo(instance, &iterator, &neighbor) == OT_ERROR_NONE) {
      if (peers.size() >= 16) fail();
      peers.push_back(neighbor.mRloc16);
    }
    const std::string bytes = Json{
        {"starts", starts_},
        // otJoinerStop retires the callback before the discovery scan drains.
        {"active", joining || otThreadIsDiscoverInProgress(instance)},
        {"admissions", admissions},
        {"peers", peers}}.dump();
    if (bytes == last_) return;

    const std::string temporary = base_ + ".next";
    const std::string result = base_ + ".json";
    const int fd = ::open(temporary.c_str(), O_WRONLY | O_CLOEXEC | O_CREAT | O_EXCL | O_NOFOLLOW,
                          0600);
    if (fd < 0) fail();
    const auto count = ::write(fd, bytes.data(), bytes.size());
    const int closed = ::close(fd);
    if (count != static_cast<ssize_t>(bytes.size()) || closed != 0 ||
        ::rename(temporary.c_str(), result.c_str()) != 0)
      fail();
    last_ = bytes;
  }

 private:
  [[noreturn]] static void fail() { throw SdkError("io_failed"); }
  unsigned starts_ = 0;
  std::string base_, last_;
};
} // namespace wotex::thread
#endif
