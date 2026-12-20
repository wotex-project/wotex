/* Linux reference qualification only. Exercise the same private functions
 * as the custodian with a fixed peer, without any launch or deployment. */
#if defined(__linux__) && defined(__aarch64__)
#define _GNU_SOURCE
#include <assert.h>
#include <poll.h>
#include <stdio.h>
#include <sys/ioctl.h>
#include <sys/prctl.h>

static int distinct_poll(struct pollfd *watch, nfds_t count, int ms) {
    for (nfds_t i = 0; i < count; ++i) {
        if (watch[i].fd < 0) continue;
        for (nfds_t j = 0; j < i; ++j) assert(watch[i].fd != watch[j].fd);
    }
    return poll(watch, count, ms);
}

#define poll distinct_poll
#include "register_exchange.h"
#undef poll

enum fault {
    BURST,
    OWNER_LOST,
    DECODER_LOST,
    HUNG,
    FULL_OUTPUT,
    DIAGNOSTIC,
    EXTRA_REQUEST,
    EXTRA_REPLY,
    UNTERMINATED
};

struct peer {
    int send, receive, input, output, errors, ready, mark;
};

static void copy_bytes(int fd, void *data, size_t size, bool sending) {
    unsigned char *cursor = data;
    while (size > 0) {
        ssize_t n = sending ? write(fd, cursor, size) : read(fd, cursor, size);
        if (n < 0 && errno == EINTR) continue;
        assert(n > 0);
        cursor += n;
        size -= (size_t)n;
    }
}

static void request(int fd, void *frame, uint32_t size) {
    uint32_t header = htonl(size);
    copy_bytes(fd, &header, sizeof header, true);
    copy_bytes(fd, frame, size, true);
}

static void ordinary(const struct peer *endpoint) {
    char body[] = "x\n";
    char observed[2];
    request(endpoint->send, body, 2);
    copy_bytes(endpoint->input, observed, 2, false);
    assert(memcmp(observed, body, 2) == 0);
    copy_bytes(endpoint->output, body, 2, true);
    unsigned char expected[] = {0, 0, 0, 2, 'x', '\n'}, packet_bytes[6];
    copy_bytes(endpoint->receive, packet_bytes, sizeof packet_bytes, false);
    assert(memcmp(packet_bytes, expected, sizeof expected) == 0);
}

/* No timing guess about the writer. Observe a strictly partial transfer
 * while the reader holds every byte in a pipe smaller than the frame. */
static void partial(int fd) {
    struct pollfd watch = {fd, POLLIN, 0};
    assert(poll(&watch, 1, 2000) == 1 && (watch.revents & POLLIN));
    int bytes = 0;
    assert(ioctl(fd, FIONREAD, &bytes) == 0 && bytes > 0 && (unsigned)bytes < REGISTER_FRAME);
}

static void exercise(const struct peer *endpoint, enum fault fault) {
    unsigned char opened[9];
    assert(write(endpoint->ready, "R", 1) == 1);
    copy_bytes(endpoint->receive, opened, sizeof opened, false);
    assert(memcmp(opened, "\0\0\0\5O", 5) == 0);
    uint32_t pid;
    memcpy(&pid, opened + 5, sizeof pid);
    assert(ntohl(pid) == (uint32_t)getpid());
    ordinary(endpoint);

    unsigned char frame[REGISTER_FRAME];
    memset(frame, 'x', sizeof frame);
    frame[REGISTER_FRAME - 1] = '\n';
    if (fault == BURST) {
        for (int i = 0; i < 4096; ++i) ordinary(endpoint);
    } else if (fault == OWNER_LOST || fault == DECODER_LOST) {
        request(endpoint->send, frame, REGISTER_FRAME);
        partial(endpoint->input);
    } else {
        char packet_body[] = "y\n", received[2];
        request(endpoint->send, packet_body, 2);
        copy_bytes(endpoint->input, received, 2, false);
        assert(memcmp(received, packet_body, 2) == 0);
        if (fault == FULL_OUTPUT) {
            copy_bytes(endpoint->output, frame, sizeof frame, true);
            partial(endpoint->receive);
        }
    }

    assert(write(endpoint->mark, "M", 1) == 1);
    switch (fault) {
    case BURST:
    case OWNER_LOST:
        assert(close(endpoint->send) == 0);
        break;
    case DECODER_LOST:
        assert(kill(getpid(), SIGKILL) == 0);
        break;
    case DIAGNOSTIC:
        assert(write(endpoint->errors, "diagnostic-canary", 17) == 17);
        break;
    case EXTRA_REQUEST:
        assert(write(endpoint->send, "\0\0\0\2x\n", 6) == 6);
        break;
    case EXTRA_REPLY:
        assert(write(endpoint->output, "x\nz", 3) == 3);
        break;
    case UNTERMINATED:
        frame[REGISTER_FRAME - 1] = 'x';
        copy_bytes(endpoint->output, frame, sizeof frame, true);
        break;
    case HUNG:
    case FULL_OUTPUT:
        break;
    }
    for (;;) pause();
}

static void fixture(enum fault fault) {
    alarm(9);
    int input[2], output[2], mark[2];
    struct pipes p;
    assert(pipe(input) == 0 && pipe(output) == 0 && pipe(mark) == 0);
    assert(pipe(p.request) == 0 && pipe(p.response) == 0 && pipe(p.diagnostics) == 0 &&
           pipe(p.ready) == 0);
    int request_size = fcntl(p.request[1], F_SETPIPE_SZ, 4096);
    int response_size = fcntl(output[1], F_SETPIPE_SZ, 4096);
    assert(request_size > 0 && (unsigned)request_size < REGISTER_FRAME);
    assert(response_size > 0 && (unsigned)response_size < REGISTER_FRAME);
    pid_t parent = getpid();
    pid_t child = fork();
    assert(child >= 0);
    if (!child) {
        assert(prctl(PR_SET_PDEATHSIG, SIGKILL) == 0 && getppid() == parent);
        close(input[0]);
        close(output[1]);
        close(p.request[1]);
        close(p.response[0]);
        close(p.diagnostics[0]);
        close(p.ready[0]);
        close(mark[0]);
        struct peer endpoint = {input[1],         output[0],  p.request[0], p.response[1],
                                p.diagnostics[1], p.ready[1], mark[1]};
        exercise(&endpoint, fault);
        _exit(1);
    }

    assert(dup2(input[0], STDIN_FILENO) == STDIN_FILENO);
    assert(dup2(output[1], STDOUT_FILENO) == STDOUT_FILENO);
    close(input[1]);
    close(p.request[0]);
    close(p.response[1]);
    close(p.diagnostics[1]);
    close(p.ready[1]);
    close(mark[1]);
    const struct connection io = {p.request[1], p.response[0], p.diagnostics[0], p.ready[0]};
    assert(nonblocking(STDIN_FILENO) && nonblocking(STDOUT_FILENO) && nonblocking(io.send) &&
           nonblocking(io.receive) && nonblocking(io.errors) && nonblocking(io.ready));
    int64_t start = millis();
    assert(start >= 0 && !exchange(&io, child, start));
    if (fault == HUNG || fault == FULL_OUTPUT) assert(millis() - start >= 1000);
    assert(retire(child, &io, false) == RETIRED);
    assert(waitpid(child, NULL, WNOHANG) == -1 && errno == ECHILD);
    char done;
    assert(read(mark[0], &done, 1) == 1 && done == 'M');
    if (fault != FULL_OUTPUT) {
        int bytes = -1;
        assert(ioctl(output[0], FIONREAD, &bytes) == 0 && bytes == 0);
    }
}

int main(void) {
    assert(signal(SIGPIPE, SIG_IGN) != SIG_ERR);
    for (int i = BURST; i <= UNTERMINATED; ++i) {
        pid_t child = fork();
        assert(child >= 0);
        if (child == 0) {
            fixture((enum fault)i);
            _exit(0);
        }
        int status;
        assert(waitpid(child, &status, 0) == child && WIFEXITED(status) &&
               WEXITSTATUS(status) == 0);
    }
    puts("register pipe checks passed");
    return 0;
}
#else
typedef int register_faults_require_linux_aarch64;
#endif
