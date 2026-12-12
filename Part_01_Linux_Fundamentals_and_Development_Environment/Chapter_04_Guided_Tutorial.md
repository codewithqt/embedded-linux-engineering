# Chapter 04 — Processes, Jobs, Signals and Resource Observation
## Beginner-to-advanced guided tutorial

Read alongside the [original professional chapter](Chapter_04.md). The five-hour allocation, prerequisites Chapters 01–03 and P01 mapping are unchanged. The following incremental exercises supplement the original material. Use a dedicated Linux Bash terminal, ordinary credentials and only processes you create. Ubuntu 24.04 is the host baseline and Linux 6.12 the kernel reference; procps/GNU options may differ on BusyBox targets.

## 1. Why observe processes?

A vehicle gateway responds to a network ping, but its diagnostics stop uploading. Is the application absent, blocked, stopped, overloaded or alive without useful progress? Restarting it immediately may erase evidence. Linux provides process identities, states, resource observations and logs. These are pieces of evidence, not proof of functional health.

Imagine a restaurant: a recipe is a program; a kitchen preparing it is a process; individual cooks are threads. Cooks share equipment inside a kitchen. This analogy introduces shared resources, not actual scheduling or memory translation.

![Figure 4.1 — Program, process identity and threads.](../Images/Part_01/ch04_beginner_identity.svg)

*Figure 4.1 — Program, process identity and threads.*


## 2. Program, process, thread and identity

A stored executable is not a running process. A process owns resources such as mappings, credentials and descriptors; a thread is a schedulable execution context. On Linux, the thread group ID is normally the process ID returned by getpid; each thread has its own TID. PID is temporary and can be reused. PPID identifies the current parent in the visible PID namespace.

```bash
echo "$$"
ps -p "$$" -o pid,ppid,pgid,sid,stat,comm
ps -L -p "$$" -o pid,tid,stat,comm
```

| Expression | Meaning |
|---|---|
| $$ | Bash's original shell PID; BASHPID identifies the current Bash process |
| ps -p | Select a PID |
| -o | Select displayed columns |
| PPID | Parent process identifier |
| PGID | Process group identifier |
| SID | Session identifier |
| STAT | State plus optional flags |
| comm | Short task name |
| -L | List threads |

Expected: the shell appears with a PID and parent; a typical shell has one thread. Values vary. Do not publish unrestricted args fields because they can contain secrets.

## 3. Process states through observable examples

![Figure 4.2 — Conceptual scheduling and exit lifecycle.](../Images/Part_01/ch04_beginner_states.svg)

*Figure 4.2 — Conceptual scheduling and exit lifecycle.*


| State | Meaning | First interpretation |
|---|---|---|
| R | Running or runnable | Executing or waiting for CPU |
| S | Interruptible sleep | Often normal event waiting |
| D | Uninterruptible sleep | Kernel wait; not automatically disk I/O |
| T | Stopped | Job control or explicit stop |
| t | Tracing stop | Debugger relationship |
| Z | Zombie | Exited and not yet reaped |
| I | Idle kernel thread | Not a normal user process |

Run in a fresh interactive shell, one line at a time:
```bash
sleep 120 &
p=$!
ps -p "$p" -o pid,ppid,stat,comm
kill -STOP "$p"
ps -p "$p" -o pid,stat,comm
kill -CONT "$p"
kill -TERM "$p"
wait "$p"
printf 'wait status=%s\n' "$?"
```

The ampersand starts an asynchronous job; $! is the PID associated with the last asynchronous command. STOP suspends it; CONT resumes it; TERM normally terminates sleep. Expect T after STOP has taken effect and usually 143 after TERM, but the ps snapshot can race with signal processing. If a command fails, stop and inspect your job. Do not repeat signals using a stale PID after the child has exited. The integrated C lab confirms STOP using waitpid rather than relying on a timing guess. Never induce a real I/O hang to demonstrate D.

## 4. Foreground, background and jobs

![Figure 4.3 — Shell jobs and terminal process groups.](../Images/Part_01/ch04_beginner_jobs.svg)

*Figure 4.3 — Shell jobs and terminal process groups.*


A job is a shell-maintained abstraction, potentially containing multiple pipeline processes. Job number %1 is not PID 1. An interactive terminal normally sends Ctrl+C (INT) and Ctrl+Z (TSTP) to its foreground process group.

In a new interactive Bash shell:
```bash
sleep 120 &
jobs -l
fg %1
```
Use the actual job number from jobs. While sleep is foreground, press Ctrl+Z. Then:
```bash
jobs -l
bg %1
kill -TERM %1
```
The expected progression is background, foreground, stopped, resumed, terminated. If the job has already completed, do not substitute an unrelated job. Background execution does not automatically detach a service from its terminal or make it a durable daemon.

## 5. Signals and orderly termination

![Figure 4.4 — Application-defined orderly shutdown.](../Images/Part_01/ch04_beginner_signals.svg)

*Figure 4.4 — Application-defined orderly shutdown.*


Signals notify a process or thread; they are not general-purpose reliable message queues. Standard signals may coalesce. Dispositions may be default, ignored or caught where allowed. A mask can delay delivery. SIGSTOP and SIGKILL cannot be caught, blocked or ignored.

| Signal | Typical role |
|---|---|
| TERM | Request termination; application may implement cleanup |
| INT | Interactive interruption |
| TSTP | Interactive suspension |
| STOP | Forced suspension |
| CONT | Resume |
| KILL | Forced termination, no user-space cleanup |
| HUP | Hangup or application-specific reload |
| CHLD | Notification of child state change |

kill returning success does not establish exit, cleanup or data persistence. A task in some kernel waits may not respond immediately even to KILL. For production, define admission closure, bounded draining, durable state, completion evidence and escalation policy. Do not use broad killall or pkill patterns in this lab.

Bash convention: 0 success, nonzero failure; 126 found but not executable, 127 command not found, 128+signal for signal termination. A numeric 137 alone does not prove OOM: inspect kernel or cgroup evidence.

## 6. Zombie versus orphan

![Figure 4.5 — Child exit and parent reaping.](../Images/Part_01/ch04_beginner_zombie.svg)

*Figure 4.5 — Child exit and parent reaping.*


A zombie already exited, but its termination record remains for its parent to collect. It is not a running CPU consumer. Sending another signal cannot reap it. An orphan is a child whose parent exited; it may continue running and be reparented to a subreaper or namespace init. It is not necessarily a zombie. The original C lab uses waitid with WNOWAIT, checks procfs for Z, then calls waitpid to collect exit 42.

## 7. First resource observation

```bash
ps -p "$$" -o pid,stat,pcpu,vsz,rss,comm
top -b -n 2 -d 1 -p "$$"
getconf CLK_TCK
cat /proc/$$/limits
ls -l /proc/$$/fd
```

top -b is batch mode, -n 2 takes two samples, -d 1 separates them by one second. Inspect the second for interval behavior. ps %CPU is generally a lifetime ratio. procfs entries may disappear or be restricted. Do not interpret one sample as a root cause.

![Figure 4.6 — Worked CPU utilization calculation.](../Images/Part_01/ch04_beginner_cpu.svg)

*Figure 4.6 — Worked CPU utilization calculation.*


Formula: CPU percentage of one CPU = (delta CPU ticks / CLK_TCK) / elapsed wall seconds × 100. With 75 ticks, 100 ticks/s and 1.5 s, CPU time is 0.75 s and utilization is 50%. Two threads each using a full CPU can produce 200% under per-core normalization. Load average is not CPU percentage; it includes runnable and uninterruptible tasks. CPU quotas and affinity affect available capacity.

## 8. Memory and descriptor observations

![Figure 4.7 — Virtual, resident and proportional memory accounting.](../Images/Part_01/ch04_beginner_memory.svg)

*Figure 4.7 — Virtual, resident and proportional memory accounting.*


VSZ describes virtual address space, not necessarily allocated RAM. RSS estimates resident pages, counting shared pages in each process. PSS divides shared pages proportionally. Example: two processes each have 20 MiB private and share 10 MiB resident; each RSS is 30 MiB and PSS is 25 MiB under this simplified assumption. Compare repeated measurements under the same workload, not one number. A leak, cache or growing queue can all increase RSS.

![Figure 4.8 — Descriptors and per-process resource limits.](../Images/Part_01/ch04_beginner_fds.svg)

*Figure 4.8 — Descriptors and per-process resource limits.*


```bash
ulimit -Sn
ulimit -Hn
grep -E '^(Threads|FDSize|VmRSS|VmSize):' /proc/$$/status
```

Soft and hard limits are distinct. FDSize is allocated table capacity, not number of open files. RLIMIT_NOFILE is one greater than the maximum descriptor number that may be allocated under the limit. EMFILE signals per-process exhaustion; ENFILE system-wide file-table exhaustion. Do not lower system-wide limits or exhaust resources to test this chapter.

## 9. Controlled C11 lifecycle laboratory

The [original lab.c](../Chapter_04_work/lab.c) is preserved from the professional chapter. It demonstrates confirmed stop/resume, synchronous signal consumption, zombie observation/reaping and resource limits.

![Figure 4.9 — Parent-child signal experiment.](../Images/Part_01/ch04_beginner_lab.svg)

*Figure 4.9 — Parent-child signal experiment.*


Compile in a disposable Linux development environment:
```bash
gcc -std=c11 -Wall -Wextra -Wpedantic -Werror -g -fsanitize=undefined lab.c -o lab
timeout 10 ./lab
```

| Code operation | Why it matters |
|---|---|
| _POSIX_C_SOURCE | Expose POSIX declarations |
| sigemptyset / sigaddset | Construct signal set |
| sigprocmask before fork | Block TERM before child can receive it |
| fork | Create child with inherited mask |
| sigwait | Consume blocked TERM synchronously |
| _exit | Exit child without flushing inherited stdio buffers |
| kill STOP | Request suspension of owned child |
| waitpid WUNTRACED | Confirm stopped status |
| CONT / TERM | Resume and request termination |
| WIFEXITED / WEXITSTATUS | Decode successful normal exit in correct order |
| waitid WNOWAIT | Observe exit without consuming status |
| /proc/PID/status | Check retained zombie state |
| waitpid | Reap child and collect status |
| getrlimit | Read descriptor limits |

Expected original lab PASS lines include child stopped, graceful termination and reap, observed zombie then reaped exit 42, and final Chapter 04 laboratory PASS. The original chapter reports native compilation and execution; this publication has not rerun that test. Its educational failure paths may leave a child needing cleanup; inspect only owned children in an isolated environment. timeout is not a production supervisor.

## 10. Linux internal architecture bridge

Linux represents schedulable entities with task structures. The scheduler chooses runnable tasks, while kernel wait mechanisms block tasks until conditions change. AArch64 applications typically execute at EL0; exceptions enter kernel execution. Signal delivery can arrange a user-space signal frame for a caught handler. A signal handler is not an ISR, and signal masking is not interrupt masking. Threads have individual masks and share dispositions within a thread group. The original chapter provides Linux 6.12 source navigation: kernel/sched/core.c, fs/proc/array.c, fs/proc/base.c and arch/arm64/kernel/entry-common.c. Detailed creation, signals and threads follow in Part 02.

## 11. Automotive diagnostic workflow

![Figure 4.10 — Investigate an unresponsive service using evidence.](../Images/Part_01/ch04_beginner_diagnosis.svg)

*Figure 4.10 — Investigate an unresponsive service using evidence.*


| Symptom | Collect | Next investigation |
|---|---|---|
| PID missing | Supervisor logs, exit status | Startup failure or crash |
| PID present, T state | Job or debugger context | Deliberate stop |
| Low CPU, no progress | S/D state, logs, wait channel | I/O or lock wait |
| High CPU | Repeated thread samples | Busy loop or retry storm |
| Growing memory | RSS/PSS and queue trend | Leak, cache, backlog |
| EMFILE | Open descriptors and limits | Missing close or socket leak |
| Many zombies | Z and parent identity | Reaping logic |

Record timestamp, boot identity, PID and start time. Use verified service identity, readiness and monotonic heartbeat, not just PID existence. On a systemd target inspect authorized service status and journal; on BusyBox use its actual supervisor. Tracing changes timing; never attach to safety-critical running hardware without authorization. P01 evidence must be bounded, redacted and robust to disappearing procfs entries.

## 12. Exercises with worked answers

1. Is PID the same as a job number? No; the shell's jobspec identifies its job, PID identifies a process in a namespace.
2. Does R prove execution on a CPU? No; runnable tasks can wait for scheduling.
3. Does S mean failure? No; normal event waiting often sleeps.
4. Why is successful kill insufficient? Delivery request success is not exit or cleanup evidence.
5. What is a zombie? Exited child with retained status; parent reaps it.
6. Why block TERM before fork? Avoid a race with default termination before sigwait.
7. What does Ctrl+C normally target? The controlling terminal's foreground process group.
8. Compute CPU use for 75 ticks over 1.5 s at 100 ticks/s. 50% of one CPU.
9. Why can VSZ exceed RSS? Mappings may reserve address space without resident pages.
10. Why investigate descriptors before raising limits? A leak can continue consuming resources even with a higher limit.

## 13. Glossary and completion gate

PID: process identifier; PPID: parent identifier; TID: thread identifier; TGID: thread-group identifier; PGID: process-group identifier; SID: session identifier; signal: asynchronous notification; zombie: exited task with retained status; RSS: resident set size; PSS: proportional set size; VSZ: virtual size; reaping: collection of child status.

Before Chapter 05, reproduce the original controlled lifecycle lab, explain process states and jobs, calculate CPU utilization, distinguish memory metrics, and collect a bounded resource observation without disturbing unrelated processes. Retain actual output and unresolved limitations. The original chapter's references and 18 sections remain the advanced source. No formal project acceptance or hardware qualification is implied.
