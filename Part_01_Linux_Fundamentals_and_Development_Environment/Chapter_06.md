# Chapter 06 — Shell Scripting, Automation and Diagnostic Data Collection

**Curriculum V2.0 | Part 01 | 5 hours (3 non-project + 2 project) | Prerequisites: Chapters 02–05 | Project P01 | Ready for Review**

## 1. Chapter introduction

Imagine that a gateway fails intermittently after several hours of operation. By the time a developer connects, the process has restarted. Manually typing `ps`, `df` and `cat /proc/meminfo` produces evidence at different times, often with missing commands and no record of failed observations. Automation is the engineering response: define a repeatable collection procedure, retain evidence and make partial failure visible. A script is not merely a list of commands. It is a small program with an interface, state, resource ownership and a failure contract.

This chapter completes the teaching and reference implementation for P01. The learner must still reproduce the tests independently. No vehicle bus is accessed. Ubuntu 24.04 LTS is the intended host, Linux 6.12 LTS the kernel reference, ARM64 the target. The lab specifically requires Bash and GNU utilities, not merely any POSIX shell.

## 2. Learning objectives

- Construct functions, conditions, loops and arrays without losing argument boundaries.
- Explain shell expansion, child processes, file descriptors and exit status.
- Handle expected errors, interruptions and temporary output safely.
- Collect timestamped resource, process, filesystem and tool metadata with restricted access.
- Distinguish success, incomplete evidence and infrastructure failure; test missing tools and permission denial.
- Explain cron and systemd timer activation and select an appropriate automation mechanism.

## 3. Prerequisites and conceptual foundation

Chapter 02 established quoting, pipes and redirections. Chapter 03 established credentials and storage permissions. Chapter 04 established processes and signals. Chapter 05 established versioned development workflows. Recall that an external command receives an argument vector, not a single C-like command string; that environment variables are inherited by child processes; and that a shell's current directory and variables are process-local state. A child cannot ordinarily alter its parent's working directory or environment. A script invoked with `bash script.sh` need not have an executable bit; directly invoking `./script.sh` requires executable permission and a usable interpreter.

## 4. Engineering motivation and problem statement

Consider an overnight regression test. A script that writes a report even when `ps` fails may create false confidence. A script that aborts on the first unavailable optional tool loses useful memory and disk evidence. A script that indiscriminately captures environment variables, command lines and logs may disclose credentials, vehicle identifiers or personal data. A good collector therefore distinguishes essential infrastructure from individual probes, limits resource consumption, avoids sensitive sources by default and provides a machine-readable index of results. It runs without root; an unavailable observation is reported, not silently retried with privilege.

Shell is suitable for orchestration of existing utilities and small transformations. Prefer C for low-latency acquisition or hardware interaction, Python for complex structured parsing, and a service supervisor for persistent process lifecycle management. None of these alternatives automatically fixes faulty requirements.

## 5. Theoretical fundamentals

### 5.1 Interpreter and script lifecycle

The shebang `#!/bin/bash` selects an absolute interpreter path when the executable script is launched on Linux. `#!/usr/bin/env bash` instead searches PATH via env; convenient for development but dependent on environment. Running `sh script.sh` explicitly bypasses the Bash shebang and is incorrect for Bash arrays. `source script.sh` executes in the current shell and can change its state; do not source untrusted configuration files.

### 5.2 Variables and parameters

```bash
name='gateway service'
export LC_ALL=C
printf '%s\n' "$name"
printf 'script=%s argc=%s\n' "$0" "$#"
```

Assignments have no spaces around `=`. Shell variables are strings unless used in an arithmetic or other typed context. `export` places a value in the environment inherited by future children. `$0` is the invocation name, `$#` counts positional arguments, `$1` is the first and `$?` is the immediately preceding status. `"$@"` preserves each argument separately; `"$*"` joins them into one word. `${name:-default}` substitutes a default for unset or empty values, whereas `${name-default}` substitutes only when unset. `set -u` detects many unset-variable mistakes; it does not validate input contents.

### 5.3 Expansion and quoting

```bash
path='build output/*.log'
printf '<%s>\n' "$path"      # one literal argument
printf '<%s>\n' $path        # unsafe: splitting and possible globbing
```

Single quotes suppress expansions; double quotes allow parameter, command and arithmetic expansions but prevent ordinary word splitting and pathname expansion of their results. An unquoted variable may create multiple words and patterns that unexpectedly match files. Bash performs several ordered expansion stages; brace expansion and tilde expansion are distinct from parameter expansion, and quote removal happens last. Command substitution `$(...)` strips trailing newlines; never use it to serialize arbitrary filenames. Use `--` for commands supporting end-of-options markers, and prefix relative filenames where required by other tools.

### 5.4 Functions and arrays

```bash
inspect() {
    local file=$1
    if [[ -r $file ]]; then
        printf 'readable: %s\n' "$file"
        return 0
    fi
    return 1
}
args=(stat -c '%a %s' -- 'build output.log')
# Execute after creating the named file:
# "${args[@]}"
```

`local` limits scope to the function's dynamic scope in Bash. `return` provides a numeric status, not an arbitrary string. Use stdout for data and stderr for diagnostic messages. Bash indexed arrays preserve argument boundaries; never build a command string and execute it with `eval`. `[[ ... ]]` and arrays are Bash features, while `[ ... ]`, `case`, `for` and `while` exist in POSIX shells. BusyBox applet options may also differ from GNU options.

### 5.5 Conditions and loops

```bash
for tool in ps df gcc; do
    if command -v "$tool" >/dev/null 2>&1; then
        printf 'available: %s\n' "$tool"
    else
        printf 'missing: %s\n' "$tool" >&2
    fi
done
case ${1:-help} in
    collect) printf 'collect requested\n' ;;
    help) printf 'usage: collect\n' ;;
    *) printf 'unknown action\n' >&2; exit 64 ;;
esac
```

`if` tests command status, not a C boolean expression. Zero means success. `[[ -r ... ]]` is a preliminary check, not a guarantee that a future open succeeds; permissions or paths may change. Read files without consuming backslashes with `while IFS= read -r line || [[ -n $line ]]; do ...; done < file`. For arbitrary filenames use NUL-delimited input, not newline records; `find ... -print0` and Bash `read -d ''` are useful. Beware of process substitution: the producer's failure is not automatically represented in the loop's status. For critical inventories capture and check the producer separately before reading its output.

### 5.6 Exit status and pipelines

```bash
set -o pipefail
false | true
printf 'pipeline status=%s individual=%s\n' "$?" "${PIPESTATUS[*]}"
```

Run this independently without `set -e`. Expected output: pipeline status 1, individual statuses 1 and 0. Without pipefail, the pipeline normally reports the last command's status. With pipefail it reports the rightmost nonzero status, or zero when all succeed. Capture `$?` and `PIPESTATUS` immediately because subsequent commands overwrite them. A pipeline may fail intentionally when a downstream consumer stops early and the producer receives SIGPIPE. Interpret statuses according to the application. `grep` returns 1 for no matches, which is not necessarily an error. `set -e` has exceptions in conditions, lists, pipelines and function contexts; it is not a substitute for explicit checking. Avoid `if ! command; then rc=$?` when the original status is needed: the negation changes it. Use `if command; then ...; else rc=$?; fi`.

### 5.7 Temporary resources and traps

```bash
umask 077
work=$(mktemp -d) || exit 73
trap 'rm -rf -- "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
printf 'temporary data\n' > "$work/data"
```

This illustrative disposable workspace is different from the collector, which retains evidence. The EXIT trap runs during ordinary shell exit; it cannot rescue a process killed by SIGKILL or a power failure. `mktemp` creates a unique resource rather than just predicting a name. Never remove a path derived from untrusted input. A trap may be deferred while Bash waits for a foreground command; it is not an instant interrupt handler. Cleanup must be idempotent and preserve the original status where necessary.

## 6. Internal working

Bash parses source into commands and performs expansions in user space. Builtins may execute in the shell itself; external commands generally involve process creation followed by exec. Linux implements process creation in `kernel/fork.c`, program loading in `fs/exec.c`, pipes in `fs/pipe.c`, and signal mechanisms in `kernel/signal.c` (Linux v6.12 reference paths). These paths are navigation references, not an exhaustive audited call graph. The kernel installs file descriptors for pipes and redirections; the shell arranges descriptor duplication and closure. A producer blocks if the pipe lacks space unless nonblocking behavior is configured. A reader observes EOF when every write endpoint is closed. The scheduler dispatches runnable tasks and accounts their execution. A command's completion status is collected by its parent through waiting mechanisms. Shell functions and compound commands may execute in a subshell depending on context; a loop fed by a pipeline commonly loses variable updates after the pipeline in Bash's default configuration.

`/proc/stat` and `/proc/meminfo` expose generated kernel information rather than ordinary persistent files. See `fs/proc/stat.c` and `fs/proc/meminfo.c`. Reading them does not produce a globally atomic system snapshot. `ps` obtains process observations from procfs; tasks can exit during enumeration. `df` reports filesystem capacity, not the sum of all visible directory entries. These observations are evidence, not proof of root cause.

## 7. Architecture and execution flow

```mermaid
flowchart TD
    A[Validate output parent and tools] --> B[Create private report directory]
    B --> C[Write incomplete marker and index]
    C --> D[Run bounded probe]
    D --> E{Probe succeeded}
    E -->|Yes| F[Record OK]
    E -->|No| G[Record missing or failed]
    F --> H{More probes}
    G --> H
    H -->|Yes| D
    H -->|No| I[Finalize metadata and remove marker]
    I --> J[Return complete or partial status]
```

The collector processes probes sequentially to simplify ordering and limit concurrency. Each gets its own stdout and stderr files. The index has a fixed TSV schema, and fixed probe names avoid escaping arbitrary input in that index. The report directory is created under a caller-owned, trusted parent. A marker distinguishes interrupted collection from finalization; it is not an fsync-based durability guarantee. The report is published by printing its path to stdout, even when probes fail. Consumers must check both exit status and marker. A successful collection does not establish that all observed values are healthy.

## 8. Practical Embedded Linux use cases

**Gateway restart:** correlate process state and memory pressure with an independently recorded event timestamp; a later snapshot may miss the fault. **Telematics storage exhaustion:** compare free space and inode availability (add a reviewed `df -i` probe), then investigate retention and deleted-open files. **BSP build failure:** retain compiler, make and Git versions alongside build revision from a separate explicitly approved workspace manifest. Never collect arbitrary environment dumps. **Factory diagnostics:** distinguish unsupported BusyBox options from real hardware failure; port individual probes and document their output contracts. **Field return:** use an approved collection policy and authenticated transfer outside this lab; raw data must remain restricted.

## 9. Complete code and command examples

Save the following as `collector.sh`. The downloadable package also contains the exact executable and test harness. Run with a trusted PATH and a trusted parent whose ancestor directories cannot be modified by untrusted users. This example is not suitable for privileged execution or hostile shared directories.

```bash
#!/bin/bash
# Bash + GNU coreutils host collector. Run with a trusted PATH.
set -u -o pipefail
umask 077
export LC_ALL=C
if (( $# != 1 )); then printf 'usage: %s OUTPUT_PARENT\n' "$0" >&2; exit 64; fi
parent=$1
[[ -d $parent && -w $parent ]] || { echo 'Output parent unavailable' >&2; exit 73; }
# Parent must be trusted, owned by the caller, not writable by others.
[[ -O $parent && ! -L $parent ]] || { echo 'Untrusted parent' >&2; exit 73; }
mode=$(stat -c %a -- "$parent") || exit 73
(( (8#$mode & 0022) == 0 )) || { echo 'Parent is group/world writable' >&2; exit 73; }
for tool in mktemp date timeout stat; do command -v "$tool" >/dev/null || exit 69; done
stamp=$(date -u +%Y%m%dT%H%M%SZ) || exit 74
report=$(mktemp -d -- "$parent/report-$stamp.XXXXXXXX") || exit 73
# INCOMPLETE marker remains if interrupted; never delete diagnostic evidence.
: > "$report/INCOMPLETE" || exit 74
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'rc=$?; if (( rc != 0 )); then printf "collector exit=%d report=%s\n" "$rc" "$report" >&2; fi' EXIT
printf 'check\tstate\texit\n' > "$report/status.tsv" || exit 74
failures=0
record() { printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$report/status.tsv" || exit 74; }
collect() {
    local label=$1 rc=0
    shift
    if ! command -v "$1" >/dev/null 2>&1; then
        record "$label" MISSING 127
        failures=$((failures+1)); return 0
    fi
    # Bound each command's file output (Bash ulimit -f in 1024-byte units).
    # Explicit return status; no eval or shell-string interpolation.
    if (ulimit -f 1024 || exit 125; exec timeout -k 2s 5s "$@") > "$report/$label.txt" 2> "$report/$label.err"; then
        record "$label" OK 0
    else
        rc=$?
        record "$label" FAILED "$rc"
        failures=$((failures+1))
    fi
}
printf 'timestamp_utc=%s\n' "$stamp" > "$report/metadata.txt" || exit 74
collect kernel uname -srmo
collect memory cat /proc/meminfo
collect cpu cat /proc/stat
collect processes ps -e -o pid,ppid,stat,pcpu,rss
collect filesystem df -P -k -- "$parent"
collect compiler gcc --version
collect build_tool make --version
collect git git --version
printf 'failed_checks=%s\n' "$failures" >> "$report/metadata.txt" || exit 74
rm -- "$report/INCOMPLETE" || exit 74
printf '%s\n' "$report"
if (( failures > 0 )); then exit 2; fi
exit 0
```

Run from a normal unprivileged account:

```bash
mkdir -m 700 -- "$HOME/diagnostic reports"
./collector.sh "$HOME/diagnostic reports"
rc=$?
printf 'collector status=%d\n' "$rc"
```

If the directory already exists, inspect ownership and permissions instead of blindly changing them. The collector prints a unique report path. Exit codes: 0 all probes succeeded; 2 one or more probes missing/failed; 64 invalid arguments; 69 essential tool unavailable; 73 output destination failure; 74 metadata/finalization failure; 130/143 interruption. Unexpected shell errors may produce other statuses. An incomplete marker may survive a fatal failure. No root or changes to the host's partitions are required.

## 10. Logical code explanation

`set -u -o pipefail` detects unset variables and establishes pipeline policy without implicit errexit; each critical operation checks status. `umask 077` denies group/other permissions on newly created output. The parent validation checks ownership, symlink status and mode, but does not defend against a hostile ancestor or concurrent path replacement. The UTC stamp is human-readable; the random suffix prevents same-second collisions. The marker is created before collection and removed only after final metadata is written. The EXIT trap prints a failure message without deleting evidence. INT and TERM map to conventional shell statuses.

`collect` takes a fixed label and an argument vector, shifts the label off, and passes remaining arguments with `"$@"`. `command -v` detects missing utilities, not whether execution will succeed. The subshell sets a file size limit before replacing itself with GNU timeout; the limit applies per file and may cause a signal or write failure. GNU timeout sends TERM after five seconds and KILL two seconds later if needed; ordinary probes are bounded but uninterruptible kernel I/O or escaped descendants can defeat strict wall-clock guarantees. No shell interprets the command arguments a second time. `record` writes fixed columns; a write failure is fatal. The collector captures numeric status rather than guessing why a command failed from its output. Permission failures appear as FAILED plus the probe's actual diagnostic message, not a universal permission-specific status. The process listing omits command lines and names; system counters still require privacy review. Filesystem output can disclose paths. Metadata does not contain full environment or Git remote URLs. A separate build manifest can capture revision and approved flags explicitly. A partial report is useful but must not be mistaken for complete evidence.

## 11. Technical diagrams and illustrations

```mermaid
flowchart LR
    A[Bash collector] --> B[Child process with limits]
    B --> C[GNU timeout]
    C --> D[Diagnostic utility]
    D --> E[Kernel interfaces]
    D --> F[Private stdout file]
    D --> G[Private stderr file]
    B --> H[Exit status]
    H --> I[TSV index]
```

Figure 6.2: Logical data and control paths. The arrows do not represent a hardware bus. File descriptors are set up before command execution, so a redirection error can prevent a probe from starting. A fixed index makes automated review possible without scraping localized error text.

## 12. Debugging and failure analysis

| Symptom | Investigation | Corrective action and verification |
|---|---|---|
| Script says command not found | `command -v`, inspect trusted PATH, verify interpreter | Install documented host dependency or mark optional probe missing; rerun |
| Output directory rejected | `id`, `stat -c '%a %U'`, `namei -l` if available | Use a private owned directory; do not chmod 777 |
| Probe returns nonzero | Read status.tsv and corresponding stderr | Reproduce exact command with same identity and arguments |
| Missing file records | Inspect quoting and NUL delimiters | Use argument arrays and fixture names containing spaces/newlines |
| Report remains incomplete | Check signal, disk capacity, inode capacity | Preserve evidence, correct cause, rerun into new report |
| Scheduled run differs from interactive | Compare approved PATH, cwd, identity, locale | Use explicit absolute paths and controlled environment |

Use `bash -n collector.sh` to check syntax without running it. ShellCheck can identify many static issues but is not a proof of correctness. `bash -x` traces expanded commands and can leak sensitive values; use only in a controlled synthetic workspace. `strace -f -e trace=execve,openat,wait4` can reveal command execution, redirection and waiting behavior; requires an installed tool and applicable tracing permissions. Avoid tracing live confidential services without authorization. No trace experiment is claimed executed here.

## 13. Performance and resource analysis

Eight probes with a five-second timeout and two-second escalation imply a nominal worst-case probe budget of 56 seconds plus overhead, not a hard deadline. Each probe has two output files capped nominally at 1 MiB each (16 MiB aggregate probe-output ceiling, plus metadata and filesystem overhead). A file-size limit does not reserve disk space or cap the total across repeated runs. Sequential execution avoids launching eight competing processes but makes a snapshot less simultaneous. Parallel collection might shorten collection duration while increasing load and complicating failure propagation. Do not run periodic diagnostics at a frequency that disturbs gateway latency or exhausts flash endurance. Measure actual duration, output sizes, CPU and storage cost on representative target hardware. Use monotonic elapsed time for durations and UTC wall time for correlation; a changed wall clock can reorder timestamps. Keep retention and free-space limits independent of this collector.

## 14. Security, reliability and production considerations

Do not use root to bypass failures. Treat the output parent, scripts and PATH as trusted; do not run from attacker-writable directories. A private directory is necessary but not sufficient for confidentiality, because privileged users, backups and downstream uploads may access reports. Avoid full `env`, command-line arguments, authentication logs and arbitrary vehicle data; use an allowlist and classify data. Production retention must specify quotas, age, ownership, consent and deletion policy. A power loss may leave a marker or corrupt data; stronger durability requires explicit synchronization and recovery design, and may increase storage wear.

### Cron and systemd timer concepts

Cron starts jobs according to a schedule and typically supplies a limited environment. Example user crontab, illustrative only (replace absolute paths with reviewed existing paths):

```cron
15 * * * * /bin/bash /home/developer/tools/collector.sh /home/developer/reports >> /home/developer/reports/cron.log 2>&1
```

This runs at minute 15 every hour; it does not prevent overlap or rotate cron.log. Do not enable it as-is in a product. Configure a trusted PATH and restrictive log permissions, and use an appropriate locking/retention mechanism. A systemd timer activates a corresponding service; unlike a shell loop it delegates scheduling and service state to a manager. An illustrative user service `diagnostics.service`:

```ini
[Unit]
Description=Collect approved diagnostic metadata
[Service]
Type=oneshot
UMask=0077
Environment=PATH=/usr/bin:/bin
ExecStart=/bin/bash %h/tools/collector.sh %h/reports
TimeoutStartSec=90s
```

`diagnostics.timer`:

```ini
[Unit]
Description=Periodic diagnostic snapshot
[Timer]
OnCalendar=hourly
Persistent=true
[Install]
WantedBy=timers.target
```

Place these files in `~/.config/systemd/user/` after creating the private directory and reviewing paths. `systemctl --user daemon-reload`, `systemctl --user start diagnostics.service`, `journalctl --user -u diagnostics.service` and `systemctl --user enable --now diagnostics.timer` are the typical activation steps. Disable with `systemctl --user disable --now diagnostics.timer`. These commands are reasoned, not executed. Persistent calendar timers can catch up a missed activation when activated again, not replay every missed occurrence. Timer accuracy and manager availability affect execution. An active service is not started again by its timer; other launch mechanisms can still overlap. A user manager may not run when logged out unless configured. Status 2 is intentionally a failed service activation by default, even though evidence was retained. Buildroot may use BusyBox init, not systemd; adapt scheduling to installed components. Neither scheduler offers hard real-time guarantees.

## 15. Common mistakes and engineering best practices

- **Unquoted expansion:** creates unintended arguments. Detect with fixture paths, correct with quoted arrays.
- **Blind `set -e`:** hides expected statuses or behaves differently in conditionals. Define explicit policy for every probe.
- **Predictable temporary names:** create collisions and symlink hazards. Use `mktemp` under a trusted parent.
- **Ignoring stderr or redirecting everything to `/dev/null`:** removes evidence. Separate stderr and index outcomes.
- **Privilege escalation as a fix:** conceals permissions defects. Reproduce under intended service identity.
- **Unlimited reports:** causes storage exhaustion. Apply independent quotas and approved retention before enabling recurrence.
- **Assuming shell portability:** Bash arrays and GNU flags may not exist on target. Verify installed interpreter and applets.

## 16. Hands-on exercises and labs

Allocate 180 minutes to concepts and exercises and 120 minutes to P01 integration. Exercises 1–6 are progressive; perform on disposable development data.

1. (20 min) Predict argument counts for quoted/unquoted variables with spaces, wildcard and empty values. Verify with a function printing each argument. Acceptance: explain all differences.
2. (20 min) Create a function checking three commands using `command -v`; preserve stderr. Acceptance: missing command is distinguished from execution failure.
3. (25 min) Compare pipeline status with/without pipefail and grep no-match. Acceptance: capture individual statuses immediately and explain expected failure.
4. (25 min) Build a private temporary workspace and test EXIT cleanup and TERM. Acceptance: ordinary termination removes only owned disposable files; explain SIGKILL limitation.
5. (30 min) Inspect procfs and filesystem resource readings; compare timestamps and document non-atomic observations. Acceptance: identify units and data provenance.
6. (20 min) Design an hourly scheduler configuration with explicit identity, environment, limits and retention. Acceptance: explain overlap and missed-activation behavior. Remaining 40 min for reading and review.

### P01 final integration (120 minutes)

Run `bash -n collector.sh` and `bash -n test.sh`, then `bash test.sh` as an unprivileged user from the package's work directory. Do not run the permission-denial test as root. The test harness constructs a private PATH with symlinks to actual utilities and substitutes synthetic commands for failure injection. A file with mode 000 causes a real permission denial for the unprivileged test identity; the test does not modify procfs permissions. The timeout fixture waits 20 seconds and must be terminated with status 124. Verify the private directory mode and eight successful probe rows; verify partial reports and statuses for failures. Inspect the supplied failure matrix and synthetic example report. Add a build revision manifest using an explicitly selected repository; avoid remote URLs and credentials. Review evidence and limitations. Learner acceptance is separate from author-side execution and requires independent reproduction. Do not deploy the collector as an unattended field service until retention, security and target compatibility have been reviewed.

## 17. Interview and design questions

### 1. Why does `"$@"` matter?
It preserves each positional argument as a separate word, including empty arguments and embedded whitespace. Unquoted expansion loses that structure; reconstructing a command string introduces parsing hazards.

### 2. Why is `set -e` insufficient?
Its semantics deliberately exempt many conditional contexts. Some nonzero statuses represent ordinary outcomes. Explicit status handling documents which failures are fatal and which are recoverable.

### 3. What happens when a pipeline's writer is faster than its reader?
The kernel pipe buffer fills and a blocking writer waits. The scheduler can run the reader. If readers disappear, a write may raise SIGPIPE or return EPIPE. Buffering and child exit status affect observed behavior.

### 4. Why not collect all process command lines?
They may contain tokens, passwords or identifiers. A minimum-data policy collects fields that support the diagnostic question and requires separate review before collecting additional information.

### 5. Why does a temporary directory need restrictive permissions?
Reports may contain operational information. A unique name avoids predictable collisions; permissions restrict access. The ancestor path and caller identity must also be trusted.

### 6. Can an EXIT trap handle power loss?
No. It requires a running interpreter. Persistent incomplete markers and recovery logic can expose interrupted work; stronger durability requires filesystem-level design.

### 7. Why are procfs readings not an atomic snapshot?
Kernel state changes while individual files are generated and read. Separate commands run at different times; even a single report is not necessarily internally simultaneous. Correlate with timestamps and repeated observations.

### 8. How would you distinguish a missing tool from permission denial?
Check command resolution first, then inspect actual exit status and stderr. A permission-denied open may return a generic utility status, not 126. A controlled fixture tests the expected behavior without modifying system files.

### 9. When should a shell collector be replaced by a C service?
When acquisition requires precise timing, stable long-lived state, high-rate processing or direct system interfaces. Shell remains useful for orchestration and offline diagnostics. Measure rather than presume performance.

### 10. Why is a timer not a real-time scheduler?
Activation depends on manager scheduling, timer accuracy, system load and clock behavior. It initiates work but cannot establish end-to-end hard deadlines without system-level evidence.

## 18. Chapter summary and knowledge assessment

Defensive scripting preserves data boundaries, handles statuses explicitly and uses private resources. A diagnostic snapshot is useful only when its provenance, limitations and failures are visible. The P01 reference collector meets the basic host collection contract and the tested failure cases. The learner must independently reproduce those tests and document the approved build metadata extension. Assessment: design a collector for a gateway with a read-only root filesystem and a separate writable diagnostic partition; specify identity, data selection, timeout, status contract, retention and interruption behavior. Explain how you would test missing tools, permission denial and full storage without affecting the vehicle. Identify which tests require a physical target.

### References and validation

- GNU Bash Reference Manual: https://www.gnu.org/software/bash/manual/html_node/index.html (expansion, arrays, traps, pipelines).
- Bash manual: https://man7.org/linux/man-pages/man1/bash.1.html
- GNU Coreutils manual: https://www.gnu.org/software/coreutils/manual/html_node/ (mktemp, timeout, stat).
- Ubuntu 24.04 systemd timer manual: https://manpages.ubuntu.com/manpages/noble/man5/systemd.timer.5.html
- Linux 6.12 procfs: https://docs.kernel.org/6.12/filesystems/proc.html
- Linux v6.12 source tree: https://github.com/torvalds/linux/tree/v6.12

Bash and systemd timer documentation consulted during development; other links are reference navigation. Kernel source paths are reasoned, not individually audited. Mermaid syntax manually reviewed, not parser-tested. Actual test evidence follows; standalone snippets, cron/systemd, Ubuntu 24.04, Linux 6.12 runtime, ARM64/QEMU, physical ECU, disk-full and signal interruption tests remain unexecuted. No production qualification claimed.

```text
PRETTY_NAME="Debian GNU/Linux 13 (trixie)"
NAME="Debian GNU/Linux"
Linux 6.18.64 x86_64 GNU/Linux
GNU bash, version 5.2.37(1)-release (x86_64-pc-linux-gnu)
PASS: full report, space-safe path, restrictive mode
collector exit=2 report=/tmp/tmp.6oKPxJOZK5/output with spaces/report-20261211T063617Z.8D7RFn0o
PASS: missing tool
collector exit=2 report=/tmp/tmp.6oKPxJOZK5/output with spaces/report-20261211T063617Z.b43YEcoP
PASS: actual permission denial through synthetic probe
Output parent unavailable
PASS: unwritable destination
collector exit=2 report=/tmp/tmp.6oKPxJOZK5/output with spaces/report-20261211T063617Z.9Ghvv5zG
PASS: timeout
PASS: P01 host test suite
```
