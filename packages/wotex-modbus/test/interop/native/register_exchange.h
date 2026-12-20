/* Internal pipe protocol shared only by the static Linux custodian and
 * its qualification harness. No decoder or installed library includes it. */
#ifndef WOTEX_REGISTER_EXCHANGE_H
#define WOTEX_REGISTER_EXCHANGE_H

#include "register_limits.h"
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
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

static bool nonblocking(int fd) {
    int flags = fcntl(fd, F_GETFL);
    return flags >= 0 && fcntl(fd, F_SETFL, flags | O_NONBLOCK) == 0;
}

/* Always watch the owner, diagnostics and decoder, including when a write
 * stalls. No diagnostics are copied. At most one request may be outstanding. */
static bool ready(const struct connection *io, int fd, short events, int64_t until) {
    /* Poll each descriptor only once. A reply can arrive between two
     * inspections of the same fd, leaving only the second entry ready. */
    struct pollfd watch[] = {{fd, events, 0},
                             {io->errors, POLLIN, 0},
                             {fd == STDIN_FILENO ? -1 : STDIN_FILENO, POLLIN, 0},
                             {fd == io->receive ? -1 : io->receive, POLLIN, 0}};
    for (;;) {
        int64_t now = millis();
        if (now < 0 || (until > 0 && now >= until)) return false;
        int ms = until > 0 ? (int)(until - now) : -1;
        int count = poll(watch, 4, ms);
        if (count < 0 && errno == EINTR) continue;
        if (count < 1 || watch[2].revents || (watch[1].revents & ~POLLHUP)) return false;
        if (watch[3].revents) return false;
        if (fd == STDIN_FILENO && (watch[0].revents & (POLLERR | POLLHUP | POLLNVAL))) return false;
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

#endif
