/* Private packet-4 port for the installed Linux register check. Every launch
 * owns exactly one immutable decoder. The decoder sees only WRT.06 stdio. */
#if defined(__linux__) && defined(__aarch64__)
#define _GNU_SOURCE
#include "register_limits.h"
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <linux/capability.h>
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/statvfs.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

enum {
    CLEAN = 0,
    REFUSED = 64,
    RETIRED = 65,
    UNCONFIRMED = 66
};
enum {
    READ_END,
    WRITE_END
};
struct pipes {
    int request[2], response[2], diagnostics[2], ready[2];
};
struct connection {
    int send, receive, errors, ready;
};

static int64_t millis(void) {
    struct timespec time;
    if (clock_gettime(CLOCK_MONOTONIC, &time) != 0) return -1;
    return (int64_t)time.tv_sec * 1000 + time.tv_nsec / 1000000;
}

static bool limit(int resource, rlim_t current, rlim_t maximum) {
    const struct rlimit value = {current, maximum};
    return setrlimit(resource, &value) == 0;
}

static bool immutable(const char *path, mode_t mode) {
    struct stat status;
    struct statvfs mount;
    return lstat(path, &status) == 0 && status.st_uid == 0 && status.st_gid == 0 &&
           status.st_mode == mode && statvfs(path, &mount) == 0 && (mount.f_flag & ST_RDONLY);
}

static bool provisioned(const char *codec) {
    if (getuid() != REGISTER_UID || geteuid() != REGISTER_UID || getgid() != REGISTER_UID ||
        getegid() != REGISTER_UID || environ[0] != NULL ||
        prctl(PR_GET_NO_NEW_PRIVS, 0, 0, 0, 0) != 1 || prctl(PR_SET_DUMPABLE, 0) != 0)
        return false;
    for (int cap = 0; cap <= CAP_LAST_CAP; ++cap)
        if (prctl(PR_CAPBSET_READ, cap) != 0) return false;

    return immutable("/opt/register", S_IFDIR | 0755) && immutable(REGISTER_BASE, S_IFDIR | 0755) &&
           immutable(REGISTER_BASE "/register-custodian", S_IFREG | 0755) &&
           immutable(codec, S_IFREG | 0755) && chdir(REGISTER_BASE) == 0 &&
           limit(RLIMIT_CORE, 0, 0) &&
           limit(RLIMIT_AS, REGISTER_GUARD_BYTES, REGISTER_CODEC_BYTES) &&
           close_range(3, UINT_MAX, 0) == 0 && signal(SIGPIPE, SIG_IGN) != SIG_ERR;
}

static void launch(const struct pipes *io, const char *path, pid_t parent) {
    /* The fork-to-prctl window cannot orphan a decoder. Compare the original
     * parent after attaching the death signal, before exec. */
    if (prctl(PR_SET_PDEATHSIG, SIGKILL) != 0 || getppid() != parent ||
        !limit(RLIMIT_AS, REGISTER_CODEC_BYTES, REGISTER_CODEC_BYTES) ||
        dup2(io->request[READ_END], STDIN_FILENO) < 0 ||
        dup2(io->response[WRITE_END], STDOUT_FILENO) < 0 ||
        dup2(io->diagnostics[WRITE_END], STDERR_FILENO) < 0 ||
        dup2(io->ready[WRITE_END], REGISTER_READY_FD) < 0 ||
        close_range(REGISTER_READY_FD + 1U, UINT_MAX, 0) != 0 || !limit(RLIMIT_NOFILE, 4, 4))
        _exit(1);

    char *const args[] = {"register-codec", NULL};
    char *const env[] = {NULL};
    execve(path, args, env);
    _exit(1);
}

static bool nonblocking(int fd) {
    int flags = fcntl(fd, F_GETFL);
    return flags >= 0 && fcntl(fd, F_SETFL, flags | O_NONBLOCK) == 0;
}

/* Always watch the owner, diagnostics and decoder, including when a write
 * stalls. No diagnostics are copied. At most one request may be outstanding. */
static bool ready(const struct connection *io, int fd, short events, int64_t until) {
    struct pollfd watch[] = {{fd, events, 0},
                             {io->errors, POLLIN, 0},
                             {STDIN_FILENO, fd == STDIN_FILENO ? 0 : POLLIN, 0},
                             {io->receive, POLLIN, 0}};
    for (;;) {
        int64_t now = millis();
        if (now < 0 || (until > 0 && now >= until)) return false;
        int ms = until > 0 ? (int)(until - now) : -1;
        int count = poll(watch, 4, ms);
        if (count < 0 && errno == EINTR) continue;
        if (count < 1 || watch[2].revents || (watch[1].revents & ~POLLHUP)) return false;
        if (fd != io->receive && watch[3].revents) return false;
        return (watch[0].revents & events) != 0;
    }
}

static bool transfer(const struct connection *io, int fd, short direction, void *data, size_t size,
                     int64_t until) {
    unsigned char *cursor = data;
    while (size > 0) {
        if (!ready(io, fd, direction, until)) return false;
        ssize_t n = direction == POLLIN ? read(fd, cursor, size) : write(fd, cursor, size);
        if (n < 0 && (errno == EINTR || errno == EAGAIN)) continue;
        if (n <= 0) return false;
        size -= (size_t)n;
        cursor += n;
    }
    return true;
}

static bool packet(const struct connection *io, void *bytes, uint32_t length, int64_t until) {
    uint32_t wire = htonl(length);
    return transfer(io, STDOUT_FILENO, POLLOUT, &wire, sizeof wire, until) &&
           transfer(io, STDOUT_FILENO, POLLOUT, bytes, length, until);
}

static bool reply(const struct connection *io, unsigned char *frame, int64_t until) {
    size_t size = 0;
    while (size < REGISTER_FRAME && ready(io, io->receive, POLLIN, until)) {
        ssize_t n = read(io->receive, frame + size, REGISTER_FRAME - size);
        if (n < 0 && (errno == EINTR || errno == EAGAIN)) continue;
        if (n <= 0) return false;
        unsigned char *lf = memchr(frame + size, '\n', (size_t)n);
        size += (size_t)n;
        if (lf != NULL) return lf == frame + size - 1 && packet(io, frame, (uint32_t)size, until);
    }
    return false;
}

static bool exchange(const struct connection *io, pid_t child, int64_t start) {
    unsigned char ack, frame[REGISTER_FRAME];
    unsigned char opened[5] = {'O'};
    uint32_t id = htonl((uint32_t)child);
    memcpy(opened + 1, &id, sizeof id);
    if (!transfer(io, io->ready, POLLIN, &ack, 1, start + 5000) || ack != 'R' ||
        close(io->ready) != 0 || !packet(io, opened, sizeof opened, start + 5000))
        return false;

    static const char stop[] = "{\"type\":\"stop\",\"v\":1}\n";
    int64_t until = start + 5000;
    for (;;) {
        if (!ready(io, STDIN_FILENO, POLLIN, until)) return false;
        int64_t now = millis();
        if (now < 0) return false;
        if (until == 0) until = now + 1000;
        uint32_t wire;
        if (!transfer(io, STDIN_FILENO, POLLIN, &wire, sizeof wire, until)) return false;
        uint32_t size = ntohl(wire);
        if (size < 2 || size > REGISTER_FRAME ||
            !transfer(io, STDIN_FILENO, POLLIN, frame, size, until) ||
            memchr(frame, '\n', size) != frame + size - 1 ||
            !transfer(io, io->send, POLLOUT, frame, size, until))
            return false;
        if (size == sizeof stop - 1 && memcmp(stop, frame, size) == 0) return true;
        if (!reply(io, frame, until)) return false;
        until = 0;
    }
}

static int retire(pid_t child, const struct connection *io, bool stopped) {
    int status;
    close(io->send);
    /* Give a delivered stop at most 50 ms. A kill request, EOF or timeout
     * alone is never confirmation. The Port owner checks its own deadline. */
    for (int i = 0; stopped && i < 50; ++i) {
        pid_t ended = waitpid(child, &status, WNOHANG);
        if (ended == child) {
            unsigned char byte;
            if (WIFEXITED(status) && WEXITSTATUS(status) == 0 && read(io->receive, &byte, 1) == 0 &&
                read(io->errors, &byte, 1) == 0)
                return CLEAN;
            return RETIRED;
        }
        if (ended < 0 && errno != EINTR) return UNCONFIRMED;
        struct timespec delay = {0, 1000000};
        nanosleep(&delay, NULL);
    }

    if (kill(child, SIGKILL) != 0 && errno != ESRCH) return UNCONFIRMED;
    pid_t ended;
    do {
        ended = waitpid(child, &status, 0);
    } while (ended < 0 && errno == EINTR);
    return ended == child ? RETIRED : UNCONFIRMED;
}

int main(int argc, char **argv) {
    if (argc != 2) return REFUSED;
    const char *path;
    if (strcmp(argv[1], "cpp") == 0) path = REGISTER_BASE "/register-cpp";
    else if (strcmp(argv[1], "rust") == 0) path = REGISTER_BASE "/register-rust";
    else return REFUSED;

    int64_t start = millis();
    struct pipes pipes;
    if (start < 0 || !provisioned(path) || pipe2(pipes.request, O_CLOEXEC) != 0 ||
        pipe2(pipes.response, O_CLOEXEC) != 0 || pipe2(pipes.diagnostics, O_CLOEXEC) != 0 ||
        pipe2(pipes.ready, O_CLOEXEC) != 0 || signal(SIGCHLD, SIG_DFL) == SIG_ERR)
        return REFUSED;
    pid_t parent = getpid();
    pid_t child = fork();
    if (child < 0) return REFUSED;
    if (child == 0) launch(&pipes, path, parent);

    close(pipes.request[READ_END]);
    close(pipes.response[WRITE_END]);
    close(pipes.diagnostics[WRITE_END]);
    close(pipes.ready[WRITE_END]);
    const struct connection io = {pipes.request[WRITE_END], pipes.response[READ_END],
                                  pipes.diagnostics[READ_END], pipes.ready[READ_END]};
    bool stopped = limit(RLIMIT_AS, REGISTER_GUARD_BYTES, REGISTER_GUARD_BYTES) &&
                   nonblocking(STDIN_FILENO) && nonblocking(STDOUT_FILENO) &&
                   nonblocking(io.send) && nonblocking(io.receive) && nonblocking(io.errors) &&
                   nonblocking(io.ready) && exchange(&io, child, start);
    return retire(child, &io, stopped);
}
#else
typedef int register_custodian_requires_linux_aarch64;
#endif
