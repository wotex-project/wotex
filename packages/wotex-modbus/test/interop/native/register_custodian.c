/* Private packet-4 port for the installed Linux register check. Every launch
 * owns exactly one immutable decoder. The decoder sees only WRT.06 stdio. */
#if defined(__linux__) && defined(__aarch64__)
#define _GNU_SOURCE
#include "register_exchange.h"
#include <limits.h>
#include <linux/capability.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/statvfs.h>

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
