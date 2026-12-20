/* Linked into the two static, trusted reference programs for the Linux check
 * only. Install restrictions before any request can reach the decoder. */
#if defined(__linux__) && defined(__aarch64__)
#define _GNU_SOURCE
#include "register_limits.h"
#include <errno.h>
#include <fcntl.h>
#include <linux/audit.h>
#include <linux/filter.h>
#include <linux/seccomp.h>
#include <signal.h>
#include <stddef.h>
#include <stdint.h>
#include <sys/mman.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <unistd.h>

#define FIELD(member) BPF_STMT(BPF_LD | BPF_W | BPF_ABS, offsetof(struct seccomp_data, member))
#define MATCH(value, yes, no) BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, value, yes, no)
#define DENY BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ERRNO | EPERM)
#define ALLOW BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_ALLOW)
#define CALL(name) MATCH(__NR_##name, 0, 1), ALLOW
#define DATA_ONLY(name) \
    MATCH(__NR_##name, 0, 4), FIELD(args[2]), \
        BPF_JUMP(BPF_JMP | BPF_JSET | BPF_K, PROT_EXEC, 0, 1), DENY, ALLOW

static int restrict_calls(void) {
    /* There are only the request, reply, diagnostics and one-use ready pipes.
     * No path lookups, network, process creation, signals to peers or exec. */
    struct sock_filter rules[] = {FIELD(arch),
                                  MATCH(AUDIT_ARCH_AARCH64, 1, 0),
                                  BPF_STMT(BPF_RET | BPF_K, SECCOMP_RET_KILL_PROCESS),
                                  FIELD(nr),
                                  DATA_ONLY(mmap),
                                  DATA_ONLY(mprotect),
                                  CALL(brk),
                                  CALL(munmap),
                                  CALL(mremap),
                                  CALL(madvise),
                                  CALL(read),
                                  CALL(readv),
                                  CALL(write),
                                  CALL(writev),
                                  CALL(close),
                                  CALL(fstat),
                                  CALL(fcntl),
                                  CALL(ppoll),
                                  CALL(lseek),
                                  CALL(futex),
                                  CALL(clock_gettime),
                                  CALL(getrandom),
                                  CALL(getpid),
                                  CALL(gettid),
                                  CALL(rt_sigaction),
                                  CALL(rt_sigreturn),
                                  CALL(rt_sigprocmask),
                                  CALL(sigaltstack),
                                  CALL(exit),
                                  CALL(exit_group),
                                  DENY};
    struct sock_fprog program = {.len = sizeof rules / sizeof rules[0], .filter = rules};
    return prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, &program);
}

static int confined(void) {
    /* These checks run in the actual decoder before acknowledgement.
     * The clone probe has no child workload even on an unexpected success. */
    if (mmap(NULL, REGISTER_CODEC_BYTES + 1U, PROT_READ, MAP_ANONYMOUS | MAP_PRIVATE, -1, 0) !=
            MAP_FAILED ||
        errno != ENOMEM)
        return 0;
    if (mmap(NULL, 4096, PROT_EXEC, MAP_ANONYMOUS | MAP_PRIVATE, -1, 0) != MAP_FAILED ||
        errno != EPERM)
        return 0;
    if (open("/dev/null", O_RDONLY) != -1 || errno != EPERM) return 0;
    if (socket(AF_INET, SOCK_STREAM, 0) != -1 || errno != EPERM) return 0;
    if (setsid() != -1 || errno != EPERM) return 0;
    char *const args[] = {NULL};
    if (execve("/dev/null", args, args) != -1 || errno != EPERM) return 0;
    long child = syscall(SYS_clone, SIGCHLD, 0, 0, 0, 0);
    if (child == 0) _exit(1);
    return child == -1 && errno == EPERM;
}

__attribute__((constructor(101))) static void register_enter(void) {
    struct rlimit memory;
    int death = 0;
    if (getuid() != REGISTER_UID || geteuid() != REGISTER_UID || environ[0] != NULL ||
        prctl(PR_GET_NO_NEW_PRIVS, 0, 0, 0, 0) != 1 || prctl(PR_SET_DUMPABLE, 0) != 0 ||
        prctl(PR_GET_PDEATHSIG, &death) != 0 || death != SIGKILL ||
        getrlimit(RLIMIT_AS, &memory) != 0 || memory.rlim_cur != REGISTER_CODEC_BYTES ||
        memory.rlim_max != REGISTER_CODEC_BYTES || restrict_calls() != 0 || !confined() ||
        write(REGISTER_READY_FD, "R", 1) != 1 || close(REGISTER_READY_FD) != 0)
        _exit(1);
}
#else
typedef int register_filter_requires_linux_aarch64;
#endif
