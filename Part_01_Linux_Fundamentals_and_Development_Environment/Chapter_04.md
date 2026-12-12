# Chapter 04 — Processes, Jobs, Signals and Resource Observation

**Curriculum V2.0 | Part 01 | 5 hours | Prerequisites: Chapters 01–03 | Project: P01 | Ready for review**

## 1. Chapter introduction

An automotive gateway can be reachable over Ethernet while its diagnostic service is unresponsive. A service can appear in a process listing while making no progress. A system can have considerable free storage but fail to open another socket. The engineer needs evidence about execution, ownership, resource consumption and termination, not simply a list of running programs.

In an RTOS you may have examined task handles, priorities and stack high-water marks. Linux provides analogous observations, but a process is also a protected resource container with a virtual address space and file descriptors. This chapter establishes operational competence before the system-programming treatment of process creation, signals and threads in Part 02.

## 2. Learning objectives

Observe execution and diagnose common resource or service failures. Specifically, identify PID/PPID, interpret process states, manage foreground/background jobs, send appropriate signals, interpret exit status, inspect open files and limits, interpret CPU and memory metrics, and distinguish zombies from orphans. Collect evidence for P01 without disturbing unrelated processes.

## 3. Prerequisites and conceptual foundation

Chapter 01 introduced user/kernel boundaries; Chapter 02 introduced Bash, file descriptors and procfs; Chapter 03 introduced credentials and privileges. Use Ubuntu 24.04 LTS, Bash, procps utilities, GCC and Linux 6.12 as the reference kernel. Commands below target a Linux host, not Windows CMD. A Buildroot target may use BusyBox tools with fewer options. Check `command -V ps` and `ps --help` on the actual image.

Suggested allocation: concepts 60 min, observation 60 min, jobs/signals 60 min, resource analysis 45 min, lab 60 min, assessment 15 min = 300 min.

## 4. Engineering motivation and problem statement

Imagine an ECU collecting CAN diagnostics, writing a persistent journal and uploading batches. A single infinite loop doing all three operations can block acquisition during storage or network delays. Separate processes permit independent restart and fault isolation, though they introduce communication and memory overhead. Threads share an address space and are a different trade-off. Neither arrangement guarantees deadline compliance.

When a gateway fails, distinguish: (a) process not present, (b) process present but stopped or blocked, (c) process running but overloaded, (d) process alive but functionally unhealthy. Restarting before gathering evidence may destroy the information needed to fix a recurring fault.

## 5. Theoretical fundamentals

### 5.1 Program, process, thread and identity

A program is executable code and associated data stored in a file. A process is an execution instance with resources such as virtual memory mappings, credentials, descriptors and one or more threads. A thread is a schedulable execution context. Linux represents both using tasks; the thread group ID (TGID) is normally the PID returned by `getpid()`, while each thread has a TID. A single-threaded process has equal PID and TID. Different PID namespaces can assign different numeric identities to the same task.

PID is not a permanent identifier: it may be reused after exit and reaping. PPID identifies the current parent in the visible namespace. A shell is often the parent of its commands; a service manager may launch a service instead. An executable path alone does not identify a unique instance. For evidence, record PID, boot identity, start time and command; for reliable signaling consider pidfds in later chapters.

### 5.2 Process states

| State | Meaning | Engineering interpretation |
|---|---|---|
| R | Running or runnable | May be executing or waiting for CPU |
| S | Interruptible sleep | Often normal waiting for events |
| D | Uninterruptible sleep | Often kernel I/O wait; not necessarily disk |
| T | Stopped | Job control or explicit stop |
| t | Tracing stop | Debugger or tracing relationship |
| Z | Zombie | Exited, termination information not yet collected |
| I | Idle kernel thread | Not a normal user process |

These are observations, not a complete kernel state machine. `ps STAT` can append flags such as `l` (multithreaded) or `+` (foreground process group). A task in D may not react immediately even to SIGKILL; the pending signal can take effect after the relevant wait ends. Some kernel waits are killable. Never deliberately induce a hardware I/O hang to demonstrate D.

### 5.3 Sessions, process groups and jobs

A session contains process groups. A controlling terminal has one foreground process group. A Bash job is a shell-maintained abstraction, often a pipeline containing multiple processes. Job number `%1` is not PID 1. Foreground jobs receive terminal-generated interrupt and suspend signals when terminal settings enable them. Background processes attempting terminal reads may receive SIGTTIN. Background output is normally allowed unless terminal settings such as `tostop` change that behavior. A background job is not automatically a durable daemon.

### 5.4 Signals and termination

Signals are asynchronous notifications, not general-purpose message queues. A signal has a disposition (default, ignore, or handler where allowed), a mask controlling delivery, and pending state. Standard signals can coalesce; real-time signals have different queuing semantics. SIGKILL and SIGSTOP cannot be caught, blocked or ignored. Sending SIGTERM requests termination; graceful cleanup is an application behavior, not guaranteed by Linux. A successful `kill` does not prove that the destination has exited.

| Signal | Typical use | Important limitation |
|---|---|---|
| TERM | Request orderly termination | Can be handled or ignored |
| INT | Interactive interruption | Often generated by Ctrl+C |
| TSTP | Interactive suspension | Catchable |
| STOP | Forced suspension | Cannot be caught |
| CONT | Resume stopped process | Resumption is distinct from handler delivery |
| KILL | Forced termination | No user-space cleanup |
| HUP | Terminal hangup or application-defined reload | Reload only if implemented |
| CHLD | Child state change | Parent must still collect status |

Bash reports 0 for success by convention, nonzero for failure; 126 commonly means found but not executable, 127 command not found. Bash reports 128+signal number for fatal signal termination. An application can also explicitly exit with the same number, so a shell status alone cannot distinguish these cases. C wait-status macros do distinguish them.

### 5.5 Zombies and orphans

A zombie has already exited. Its address space and ordinary descriptors have been released, but the kernel retains termination/accounting information until the parent or responsible reaper collects it. Killing a zombie does not remove this record. Large numbers may exhaust task/PID resources. A living orphan has lost its original parent; it is reparented to an eligible child subreaper or namespace init, not necessarily global PID 1. Orphaning is not equivalent to exiting or becoming a zombie.

## 6. Internal working — Linux 6.12 reference

The kernel tracks tasks through `struct task_struct` (`include/linux/sched.h`). It links to memory-management state, file descriptor tables, credentials and signal-related structures. Sharing is configurable during task creation, so not every task owns independent copies. The scheduler selects runnable tasks; a sleeping task is not competing for CPU until awakened. A system call may block, allowing another runnable task to execute.

Source-reading map (reference tag v6.12; not a claim that every architecture follows an identical path):

| Source | Responsibility |
|---|---|
| `kernel/fork.c` | Task creation, resource sharing, task initialization |
| `kernel/exit.c` | Exit, reparenting, wait and release |
| `kernel/signal.c` | Signal generation, pending state and delivery |
| `kernel/sched/core.c` | Core scheduler operations |
| `fs/proc/array.c` | Process status/stat presentation |
| `fs/proc/base.c` | Per-process procfs entries |
| `arch/arm64/kernel/entry-common.c` | ARM64 exception-entry handling |

On AArch64, ordinary applications run at EL0 and enter kernel execution through exceptions such as a system call. Signal delivery to a caught handler may arrange a user-space signal frame and return to the handler; the handler is not an ISR. Signal masking is distinct from CPU interrupt masking. Threads have individual signal masks; dispositions are shared within a thread group. Detailed APIs are deferred to Chapters 13–16.

## 7. Architecture and execution flow

```mermaid
flowchart TD
    A[Shell launches child] --> B[Runnable task]
    B --> C[Executing on CPU]
    C --> D[Waiting for event]
    D --> B
    C --> B
    B --> E[Stopped]
    C --> E
    E --> B
    C --> F[Exit]
    F --> G[Zombie if status retained]
    G --> H[Parent collects status]
    H --> I[Task record released]
```

Figure 1. Simplified lifecycle, not an exhaustive scheduler state model. Some exit configurations avoid a zombie record visible to the parent.

Example: the shell starts `sleep 30 &`, retains a job entry and returns its prompt. The child executes the program, requests a timed sleep, becomes blocked, and is awakened by timer expiry or a relevant signal. If TERM causes exit, the shell receives notification, collects status and reports completion. The process group and terminal ownership determine where keyboard signals go.

## 8. Practical automotive use cases

**Gateway:** inspect individual threads when a network worker stalls while the main thread remains active. Use a functional heartbeat with a monotonic timestamp rather than treating PID existence as proof of readiness.

**Telematics:** upload service grows in RSS during network outage. Collect time-series RSS, PSS, queue length and descriptors. A bounded retry queue prevents resource exhaustion; increasing memory limits merely postpones failure.

**Diagnostic recorder:** service fails with EMFILE despite available RAM. Compare descriptor count and soft limit; identify sockets or files not closed on error paths. Do not change the entire ECU's limit before finding the leak.

**Shutdown:** stop accepting new work, drain a bounded queue, close resources and acknowledge shutdown before power is removed. SIGTERM alone does not provide persistence or a hard deadline; coordinate with the platform power controller and watchdog.

## 9. Complete command and code examples

### 9.1 Read-only process observation

```bash
ps -eo pid,ppid,pgid,sid,stat,pcpu,rss,comm --sort=-pcpu | head -n 15
ps -p "$$" -o pid,ppid,pgid,sid,stat,args
cat /proc/$$/status
cat /proc/$$/limits
ls -l /proc/$$/fd
```

These procps/Linux commands require no elevated privileges for one's own shell. Other processes may restrict access. `comm` is a short task name, `args` can contain secrets; redact before sharing. `head` limits display, not necessarily work done by ps. Under `pipefail`, early pipe closure may make a pipeline nonzero. `$$` in Bash subshells can still refer to the original shell; `BASHPID` reports the current Bash process.

### 9.2 Controlled interactive jobs

In a fresh interactive Bash terminal, run each line separately. Use the job number actually printed; `%1` assumes the first job in the new shell.

```bash
sleep 120 &
jobpid=$!
jobs -l
ps -p "$jobpid" -o pid,ppid,pgid,stat,comm
fg %1
# Press Ctrl+Z while sleep is foreground.
jobs -l
bg %1
kill -TERM %1
wait "$jobpid"
printf 'status=%s\n' "$?"
```

Expected: a running background job, a stopped job following Ctrl+Z, a resumed job, then termination (typically status 143 in Bash). Do not run with `set -e`; the expected nonzero `wait` status would end the script. `sleep` has default TERM disposition, so this is not an application cleanup demonstration. Use the lab below for controlled termination. Never use `killall`, `pkill -f` or a negative PID copied from unrelated examples.

### 9.3 Resource observation

```bash
top -b -n 2 -d 1 -p "$$"
ps -L -p "$$" -o pid,tid,stat,psr,pcpu,comm
cat /proc/loadavg
cat /proc/meminfo | head -n 12
ulimit -Sn
ulimit -Hn
getconf CLK_TCK
```

Batch top takes two samples separated by one second; use the second for interval behavior. `ps -L` enumerates threads; PSR is the reported processor. `ulimit` here reads Bash limits, not those of a remote service. `getconf CLK_TCK` reports userspace accounting ticks per second, not necessarily kernel timer frequency.

### 9.4 Integrated C11 lifecycle lab

Save `Chapter_04_work/lab.c` from the package, or copy the complete code below. No root, no physical ECU, no persistent system changes. The demonstration uses POSIX process and signal APIs and Linux procfs. It deliberately retains one zombie briefly and reaps it. Run only on a disposable development host with normal child-reaping behavior.

```c
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <unistd.h>
#include <string.h>
#include <sys/resource.h>
static void fail(const char *s) { perror(s); exit(EXIT_FAILURE); }
static void require(int ok, const char *s) { if (!ok) { fprintf(stderr,"FAIL: %s\n",s); exit(EXIT_FAILURE); } }
static int reap(pid_t p, int options) { int st; pid_t r; do { r=waitpid(p,&st,options); } while(r<0 && errno==EINTR); if(r<0) fail("waitpid"); return st; }
int main(void) {
    sigset_t set, old; int sig, st; siginfo_t info; struct rlimit lim;
    if (sigemptyset(&set) || sigaddset(&set,SIGTERM) || sigprocmask(SIG_BLOCK,&set,&old)) fail("mask");
    pid_t p=fork(); if(p<0) fail("fork");
    if(p==0) { if(sigwait(&set,&sig)!=0 || sig!=SIGTERM) _exit(2); _exit(0); }
    if(kill(p,SIGSTOP)<0) fail("stop");
    st=reap(p,WUNTRACED); require(WIFSTOPPED(st),"stopped"); puts("PASS: child stopped");
    if(kill(p,SIGCONT)<0 || kill(p,SIGTERM)<0) fail("continue/terminate");
    st=reap(p,0); require(WIFEXITED(st)&&WEXITSTATUS(st)==0,"graceful termination"); puts("PASS: graceful termination and reap");
    if(sigprocmask(SIG_SETMASK,&old,NULL)) fail("restore mask");
    p=fork(); if(p<0) fail("fork"); if(p==0) _exit(42);
    int r; do { r=waitid(P_PID,(id_t)p,&info,WEXITED|WNOWAIT); } while(r<0 && errno==EINTR); if(r<0) fail("waitid");
    /* WNOWAIT retains the exited child until waitpid below. */
    char path[128], line[256]; snprintf(path,sizeof path,"/proc/%ld/status",(long)p);
    FILE *f=fopen(path,"r"); int zombie=0; if(f) { while(fgets(line,sizeof line,f)) { if(strncmp(line,"State:",6)==0 && strchr(line,'Z')) zombie=1; } fclose(f); }
    st=reap(p,0); require(zombie && info.si_code==CLD_EXITED && WIFEXITED(st)&&WEXITSTATUS(st)==42,"zombie and exit code"); puts("PASS: observed zombie, then reaped exit 42");
    if(getrlimit(RLIMIT_NOFILE,&lim)<0) fail("getrlimit");
    printf("RLIMIT_NOFILE soft=%llu hard=%llu\n",(unsigned long long)lim.rlim_cur,(unsigned long long)lim.rlim_max);
    puts("PASS: Chapter 04 laboratory"); return 0;
}
```

```bash
cd Chapter_04_work
gcc -std=c11 -Wall -Wextra -Wpedantic -Werror -g -fsanitize=undefined lab.c -o lab
timeout 10 ./lab
```

GCC enables strict diagnostics, debug information and UBSan; timeout bounds the normal experiment. A timeout is not a general production supervisor. The test assumes inherited SIGCHLD disposition is not explicitly ignored and procfs is mounted. The failure paths are educational: an unexpected signaling failure can leave a child requiring manual cleanup. Run in an isolated terminal and inspect its child processes if the test fails; never signal arbitrary PIDs. Expected output is the PASS lines and descriptor limits in the included validation log. Limits vary per environment.

## 10. Logical code explanation

`_POSIX_C_SOURCE` exposes the required POSIX interfaces. `sigemptyset` and `sigaddset` construct the set; `sigprocmask` blocks TERM before fork, so the child cannot lose the signal to default termination before entering `sigwait`. The child inherits the mask. `sigwait` synchronously consumes the blocked signal, avoiding asynchronous handler restrictions. The child exits with `_exit` rather than flushing inherited stdio buffers. The parent sends STOP, uses `waitpid` with WUNTRACED to confirm stopping, sends CONT and TERM, and collects exit status. `WIFEXITED` must precede `WEXITSTATUS`.

The second child exits with 42. `waitid` with WNOWAIT observes termination without consuming the record. This removes a timing race inherent in arbitrary sleeps used to demonstrate zombies. The parent reads procfs before reaping, verifies Z and exit status, and consumes the status with `waitpid`. `getrlimit` reads the current soft and hard descriptor limits. The helper retries waits interrupted by EINTR. The program is deliberately single-threaded; threaded signal design requires different mask coordination. A real shutdown handler would drain and release application resources; this lab only demonstrates orderly control flow.

## 11. Technical illustrations

```mermaid
sequenceDiagram
    participant P as Parent
    participant C as Child
    participant K as Kernel
    P->>K: fork with TERM blocked
    K->>C: Child inherits mask
    P->>K: SIGSTOP
    P->>K: waitpid WUNTRACED
    K-->>P: Stopped status
    P->>K: SIGCONT and SIGTERM
    K-->>C: sigwait consumes TERM
    C->>K: _exit(0)
    P->>K: waitpid
    K-->>P: Exit status and reap
```

Figure 2. Deterministic parent/child control sequence. TERM remains pending if sent before the child enters sigwait.

## 12. Debugging and failure analysis

Start with timestamp, boot ID, PID and process start time. Confirm service identity and permissions. Read `ps`, `/proc/PID/status`, `/proc/PID/limits`, `/proc/PID/fd` (replace PID with a verified numeric identifier). Compare two samples; a single snapshot rarely establishes cause. Procfs entries can disappear during reads, or be restricted by security policy. Use `strace -p PID` only when authorized, installed and acceptable for timing; attaching changes execution timing. See `man strace`; use Ctrl+C to detach an attached tracer. Do not attach to a safety-critical running ECU without approval.

| Symptom | Evidence | Likely next investigation |
|---|---|---|
| High CPU | Repeated top samples, thread listing | Busy loop, retry storm, profiling |
| Low CPU but no progress | S/D/T state, logs, wait channel | Blocked I/O, lock, deliberate stop |
| Process absent | Supervisor logs, exit code | Startup failure, crash, OOM, intentional exit |
| Many zombies | Z state and common PPID | Parent child-reaping logic |
| Too many open files | fd directory, limits, EMFILE | Descriptor ownership and close paths |
| Growing memory | RSS/PSS trend, workload | Leak, cache, queue growth |

A process blocked in a syscall may consume almost no CPU. Conversely a runnable process may be starved by other tasks or CPU quotas. Inspect cgroup constraints when available. For systemd targets, `systemctl status SERVICE` and `journalctl -u SERVICE -b` help correlate exits; on BusyBox init targets use the actual supervisor logs instead. These are read-only inspections but may require permissions. An OOM hypothesis requires kernel or cgroup evidence, not just exit status 137. Verify fixes under the same workload and preserve a regression test.

## 13. Performance and resource analysis

`ps %CPU` is generally a lifetime ratio, whereas top reports sampled utilization. For a process with user+system CPU ticks increasing by 50 in one second on a host with CLK_TCK=100, CPU time is 0.5 s, or 50% of one CPU. Two threads each using a whole CPU can report 200% under per-core normalization. Tool modes differ. Do not parse `/proc/PID/stat` by naive whitespace splitting: the parenthesized comm field can contain spaces and parentheses. Fields 14 and 15 are user and system ticks; field 22 is start time. Use a robust parser and validate process identity across samples.

VSZ represents virtual address-space size; RSS estimates resident pages and counts shared pages in each process; PSS apportions shared pages. `/proc/PID/smaps_rollup` can provide PSS if supported and permitted, at greater inspection cost. None alone proves a memory leak. Load average reflects runnable and uninterruptible tasks over time, not CPU percentage. CPU affinity and cgroup quotas change available compute capacity. File descriptor count is not the same as bytes allocated; FDSize in status is allocated descriptor table capacity, not number of open files. RLIMIT_NOFILE is one greater than the maximum descriptor number that may be allocated under the limit; EMFILE indicates per-process exhaustion, ENFILE system-wide file-table exhaustion.

Example budget (illustrative, not measured): gateway 80 MiB PSS, logger 30 MiB, uploader 40 MiB, platform reserve 106 MiB = 256 MiB. Verify under peak traffic, restart cycles and network outage. Include kernel memory and other services in the actual system budget. Sampling overhead matters on constrained targets; prefer bounded collection instead of running top continuously at high frequency.

## 14. Security, reliability and production considerations

Use least privilege. Signal permission depends on credentials, capabilities and namespace context; SIGCONT has a same-session exception. `kill -0` checks existence/permission at a moment, not health or identity, and can succeed for a zombie. Avoid PID reuse races with a supervisor that owns the child or Linux pidfds where appropriate. Do not expose command-line secrets or unrestricted procfs snapshots in diagnostic archives. A signal-based shutdown must have a bounded deadline, explicit persistence strategy and escalation policy. SIGKILL is a last resort and cannot flush user-space buffers. A production service should have readiness, watchdog and recovery policies. Neither this lab nor general-purpose Linux alone establishes functional-safety compliance.

## 15. Common mistakes and engineering best practices

| Mistake | Consequence | Better practice |
|---|---|---|
| Confusing job number and PID | Wrong target | Use jobspec only in owning shell |
| Assuming S means fault | Unnecessary restart | Correlate with expected wait and progress |
| Killing zombies | No effect on retained status | Correct parent reaping |
| Always using SIGKILL | Lost application cleanup | TERM, bounded wait, controlled escalation |
| Using RSS as exact private memory | Double counts shared mappings | Compare PSS and trends |
| Raising descriptor limits blindly | Leak persists | Inspect descriptor lifecycle |
| Assuming background means daemon | Terminal/session dependencies | Use service manager |
| Sampling one instant | Misleading diagnosis | Repeat observations under controlled workload |

## 16. Hands-on exercises and labs

1. Draw the PID/PPID/PGID/SID relationships of a shell and two pipeline commands. Evidence: process listing with explanation of groups.
2. Run the interactive job example in a fresh terminal. Record R/S/T observations and exit status; explain why R is not guaranteed to appear.
3. Run the C lab. Acceptance: all PASS lines, zombie observed then reaped, normal exit 42 interpreted by macros. Repeat three times. Do not leave stopped children.
4. Compare `ps` and second-sample `top` for a bounded CPU workload, e.g. `timeout 2 sh -c 'while :; do :; done'` on a development host. Observe from another terminal; explain the difference between interval and lifetime measurements. No production ECU stress.
5. In a disposable subshell run `(ulimit -Sn 32; ulimit -Sn; cat /proc/self/limits)` assuming hard limit permits it. Explain why the parent shell is unaffected. Do not lower production service limits.
6. Design a P01 process evidence collector that records timestamp, identity, state, resource limits and descriptor count; handles disappearing processes; redacts sensitive data; produces a bounded output. No complete solution supplied.

## 17. Interview and design questions

### 1. Is a Linux process the same as an RTOS task?
No. Linux supports schedulable threads and processes with protected address spaces and resource ownership. An RTOS task often shares one address space with other tasks, depending on platform.
### 2. Why can R appear without execution on a CPU?
R includes runnable tasks awaiting dispatch, so the snapshot does not prove current execution.
### 3. Why does kill return success before shutdown finishes?
Signal generation is separate from delivery and application termination. Observe exit via the responsible supervisor or wait API.
### 4. Why does a zombie retain a PID?
The kernel retains information for the parent to collect, including termination status. Reaping releases the retained record.
### 5. Is an orphan necessarily a zombie?
No. A living orphan can continue execution under a new parent; a zombie has exited.
### 6. Why block TERM before fork in this lab?
It closes the race where TERM arrives before the child starts synchronous signal waiting.
### 7. What happens if Ctrl+C is pressed in a pipeline?
With normal terminal settings the foreground process group receives SIGINT, not simply the last process in the pipeline.
### 8. Why might an application report 200% CPU?
Two threads can consume two full cores under one-core normalization. Check the tool's reporting mode.
### 9. Why can an application have large VSZ but small RSS?
Virtual mappings need not be resident, for example reserved address space or untouched pages.
### 10. How would you diagnose a gateway with PID present but no traffic?
Verify readiness and heartbeat, inspect thread states and repeated CPU samples, examine descriptor and network evidence, correlate logs and check resource limits. Reproduce under a controlled workload before changing configuration.

## 18. Chapter summary and knowledge assessment

Processes have identities and resources; jobs represent shell-managed execution groups. Signals request or enforce changes but do not prove successful shutdown. Zombies require reaping. CPU, memory and descriptor observations are meaningful only with context and sampling. The P01 evidence collector must be safe, bounded and robust to races.

Self-assessment: explain why a stopped process can appear alive; predict a child wait status after normal exit 42; distinguish EMFILE from ENFILE; calculate CPU percentage from 75 ticks over 1.5 seconds at 100 ticks/s; propose evidence to distinguish a leak from normal cache growth. The CPU answer is 50% of one CPU. Proceed only after being able to reproduce and explain the lab.

### References and validation

- Linux 6.12 procfs: https://docs.kernel.org/6.12/filesystems/proc.html
- Linux v6.12 source tree: https://github.com/torvalds/linux/tree/v6.12
- Bash job control: https://www.gnu.org/software/bash/manual/html_node/Job-Control-Basics.html
- Bash exit status: https://www.gnu.org/software/bash/manual/html_node/Exit-Status.html
- Linux signals: https://man7.org/linux/man-pages/man7/signal.7.html
- Wait APIs: https://man7.org/linux/man-pages/man2/waitpid.2.html
- Limits: https://man7.org/linux/man-pages/man2/getrlimit.2.html
- Process stat: https://man7.org/linux/man-pages/man5/proc_pid_stat.5.html
- Local manuals: `man ps`, `man top`, `man proc`, `help jobs`, `help wait`.

Official procfs, signals, limits and Bash job-control references consulted. Source-reading paths provided for further study; individual v6.12 source functions not audited in this run. C lab compiled and executed with strict GCC warnings and UBSan in the available Debian 13 x86-64 Linux 6.18.64 environment; see `Chapter_04_work/validation.log`. Other command examples are reasoned, not executed in this validation. Mermaid diagrams manually reviewed, parser unavailable. Ubuntu 24.04, Linux 6.12 runtime, ARM64/QEMU and physical ECU validation remain outstanding. No production qualification claimed. Chapter approval pending; no subsequent chapter initiated.
