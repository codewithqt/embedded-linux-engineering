# Chapter 06 — Shell Scripting, Automation and Diagnostic Data Collection
## Beginner-to-advanced guided tutorial

Read alongside the [original professional chapter](Chapter_06.md). The five-hour core allocation (three theory/practice, two P01 integration), prerequisites and project mapping are unchanged. Additional repetition is optional. Use Bash and GNU host utilities as an ordinary user on a disposable Linux development environment. Ubuntu 24.04, Linux 6.12 and ARM64 remain the curriculum baselines; BusyBox applets may differ.

## 1. Why automate diagnostics?

A gateway restarts after an intermittent fault. Manually collecting ps, memory and storage readings can miss the fault, omit failed commands or produce reports at inconsistent times. A collector should define what to observe, when to stop, where evidence goes and how failures are represented. A script is a program, not merely a list of commands.

Start with orchestration of existing tools. Use C for direct system interfaces or acquisition requiring tighter timing, and structured-language tools for complex parsing. No language choice establishes reliability by itself.

## 2. Your first Bash script

![Figure 6.1 — Bash and kernel responsibilities.](../Images/Part_01/ch06_beginner_interpreter.svg)

*Figure 6.1 — Bash and kernel responsibilities.*


In a new private workspace, save hello.sh:

```bash
#!/bin/bash
name='gateway'
printf 'Hello, %s\n' "$name"
```

Run:
```bash
bash -n hello.sh
bash hello.sh
```

The first command checks syntax without executing the script; the second launches Bash. The shebang specifies an interpreter for direct execution. Assignment has no spaces around =; single quotes keep literal text; printf uses a format string; double quotes preserve the variable as one argument. Expected output: Hello, gateway. Direct ./hello.sh additionally requires executable permission. Do not invoke Bash-specific scripts with sh. Sourcing a file changes the current shell and is not equivalent to launching a child.

## 3. Variables, positional parameters and quoting

![Figure 6.2 — Quoted versus unquoted expansion.](../Images/Part_01/ch06_beginner_arguments.svg)

*Figure 6.2 — Quoted versus unquoted expansion.*


Save args.sh:
```bash
#!/bin/bash
printf 'argc=%s\n' "$#"
for arg in "$@"; do
    printf '<%s>\n' "$arg"
done
```

Run bash args.sh 'board A' '' 'board B'. Expected: argc=3, followed by <board A>, <> and <board B> on separate lines. The empty argument survives. $# is argument count; $1 is first argument; "$@" preserves each argument, unlike "$*" which joins them. $0 is invocation name. $? reports the immediately preceding command status.

Compare:
```bash
path='build output.log'
printf '<%s>\n' "$path"
printf '<%s>\n' $path
```

The second line intentionally demonstrates unsafe splitting; expect two arguments under ordinary default IFS. Unquoted expansion may also trigger globbing. Command substitution removes trailing newlines, so it is unsuitable for serializing arbitrary filenames. Use NUL-separated inventories for arbitrary paths. Never use eval to turn user data into shell commands.

## 4. Functions and arrays

![Figure 6.3 — A function returns a numeric status.](../Images/Part_01/ch06_beginner_function.svg)

*Figure 6.3 — A function returns a numeric status.*


```bash
check_tool() {
    local tool=$1
    if command -v "$tool" >/dev/null 2>&1; then
        printf 'available: %s\n' "$tool"
        return 0
    fi
    printf 'missing: %s\n' "$tool" >&2
    return 1
}
check_tool bash
check_tool no_such_demo_tool_12345
```

local confines the variable to Bash's function dynamic scope; command -v checks resolution; the redirections discard that preliminary check's output; >&2 writes a diagnostic to stderr; return provides a status rather than returning a string. Execute these examples without errexit because missing tools are expected. A command that resolves may still fail when run.

Arrays preserve boundaries:
```bash
args=(printf '<%s>\n' 'board A' '')
"${args[@]}"
```

Expected two lines: <board A> and <>. Each array element becomes an argument. This is safer than reconstructing a command string. Arrays and [[ ... ]] are Bash-specific.

## 5. Conditions, loops and case

![Figure 6.4 — Iterating over a fixed tool inventory.](../Images/Part_01/ch06_beginner_loop.svg)

*Figure 6.4 — Iterating over a fixed tool inventory.*


```bash
for tool in bash df no_such_demo_tool_12345; do
    if command -v "$tool" >/dev/null 2>&1; then
        printf 'OK %s\n' "$tool"
    else
        printf 'MISSING %s\n' "$tool"
    fi
done
```

for selects each item; if tests command exit status (zero means success); else handles failure; fi ends the condition and done ends the loop. The script continues past missing tools. Actual availability depends on the host.

```bash
action=collect
case "$action" in
    collect) printf 'Collect requested\n' ;;
    help) printf 'Show usage\n' ;;
    *) printf 'Unknown action\n' >&2 ;;
esac
```

case selects a matching pattern; ;; ends a branch. For reading a text file, use IFS= read -r to preserve backslashes and whitespace, accounting for an unterminated final line. For filename records use find -print0 and read -d ''. A pipeline-fed loop commonly executes in a subshell; its variable changes may not survive. Check a critical inventory producer's status separately.

## 6. Exit status and pipelines

![Figure 6.5 — Why pipefail matters.](../Images/Part_01/ch06_beginner_pipeline.svg)

*Figure 6.5 — Why pipefail matters.*


```bash
(
    set +o pipefail
    false | true
    printf 'default=%s stages=%s\n' "$?" "${PIPESTATUS[*]}"
    set -o pipefail
    false | true
    printf 'pipefail=%s stages=%s\n' "$?" "${PIPESTATUS[*]}"
)
```

Expected default=0 stages=1 0, then pipefail=1 stages=1 0. Run without errexit. Capture statuses immediately; later commands overwrite them. grep status 1 is normally no match, not necessarily a read error. When the original status matters, use if command; then ...; else rc=$?; fi, not if ! command followed by rc=$?. set -e has contextual exceptions; explicit error handling remains essential.

## 7. Temporary files, cleanup and interruption

![Figure 6.6 — Disposable workspace versus retained evidence.](../Images/Part_01/ch06_beginner_resources.svg)

*Figure 6.6 — Disposable workspace versus retained evidence.*


```bash
(
    umask 077
    work=$(mktemp -d) || exit 73
    trap 'rm -rf -- "$work"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    printf 'temporary data\n' > "$work/data"
    cat "$work/data"
)
```

The private workspace is created atomically by mktemp. EXIT removes only the generated disposable directory. INT and TERM request controlled exit; traps may be deferred while waiting for a child. SIGKILL and power loss cannot run cleanup. The actual collector uses a different policy: preserve evidence, including interrupted reports. Do not delete a path obtained from untrusted input.

## 8. Build the P01 mental model

![Figure 6.7 — Collector architecture and final status.](../Images/Part_01/ch06_beginner_collector.svg)

*Figure 6.7 — Collector architecture and final status.*


The original collector performs eight read-only probes: kernel identity, memory, CPU counters, process summary, filesystem capacity, compiler version, Make version and Git version. It creates a private report under a trusted caller-owned parent. The parent must not be a symlink or group/world writable, and its ancestors must be trusted. These checks do not defend against hostile concurrent path replacement.

![Figure 6.8 — A bounded probe and its recorded outcome.](../Images/Part_01/ch06_beginner_probe.svg)

*Figure 6.8 — A bounded probe and its recorded outcome.*


Each probe uses a fixed label and an argument vector. It checks command availability, runs GNU timeout with a five-second TERM deadline and two-second KILL escalation, bounds each output file nominally to 1 MiB, separates stdout and stderr and records the actual status. Missing tools are recorded without execution. Uninterruptible kernel waits or escaped descendants can defeat strict wall-clock bounds. Limits do not guarantee disk space.

![Figure 6.9 — Report structure and incomplete marker.](../Images/Part_01/ch06_beginner_report.svg)

*Figure 6.9 — Report structure and incomplete marker.*


status.tsv has fixed columns check, state, exit. OK means the observation command succeeded, not that the system is healthy. FAILED records nonzero execution status; MISSING records absent tools. INCOMPLETE is removed after finalization; it is not a durability guarantee. Partial reports can still provide evidence.

| Exit | Contract |
|---|---|
| 0 | All probes successful |
| 2 | One or more missing or failed probes |
| 64 | Invalid argument count |
| 69 | Essential dependency unavailable |
| 73 | Output destination failure |
| 74 | Metadata/finalization failure |
| 130 / 143 | Interrupt / termination |

Other unexpected failures may return other statuses.

## 9. Run the original collector and understand the code

Download [collector.sh](../Chapter_06_work/collector.sh), review it and run as an ordinary user with trusted PATH:
```bash
parent=$(mktemp -d) || exit 1
bash -n collector.sh
bash collector.sh "$parent"
rc=$?
printf 'collector status=%s\n' "$rc"
```

Retain the report for review; remove it only under your approved retention policy. Inspect status.tsv, metadata.txt and individual stderr files. Never upload raw operational reports without reviewing their data classification.

| Original code | Purpose |
|---|---|
| set -u -o pipefail | Detect many unset variables and pipeline failures |
| umask 077 | Restrict newly created output |
| $# / $1 | Validate interface and obtain parent |
| -O / -L / mode mask | Check caller ownership, symlink and writable bits |
| mktemp -d | Unique report directory |
| INCOMPLETE | Preserve interruption evidence |
| record() | Write fixed TSV outcome |
| local label; shift | Separate label from argument vector |
| command -v | Detect missing optional command |
| ulimit -f | Bound individual output file size |
| timeout -k 2s 5s "$@" | Request bounded execution |
| rc=$? | Preserve actual failure status |
| failures=$((failures+1)) | Count incomplete observations |
| rm INCOMPLETE | Finalize report after metadata |
| exit 2 | Expose partial success to callers |

A successful collection is not proof of healthy hardware. /proc counters are generated at read time and are not a globally atomic snapshot. The nominal eight-probe timeout budget is 56 seconds plus overhead, not a hard deadline; nominal aggregate probe file ceiling is 16 MiB plus metadata, with no total retention limit.

## 10. Automation with cron and systemd

![Figure 6.10 — Scheduler, collector and independent retention policy.](../Images/Part_01/ch06_beginner_schedule.svg)

*Figure 6.10 — Scheduler, collector and independent retention policy.*


Cron starts commands according to schedules, often with a limited environment. Example: minute 15 every hour is expressed as 15 * * * *. Use reviewed absolute paths, a trusted PATH and restrictive output permissions. Cron does not prevent overlap by default. The original chapter includes an illustrative user service and hourly systemd timer; study them before enabling recurrence. A timer activates a service, not a guaranteed hard real-time task. Persistent calendar timers may catch up a missed activation but do not replay every missed instance. An already active unit is not started again by its timer. Other launch mechanisms may overlap. Buildroot may use a different init system.

## 11. P01 integration and failure-injection tests

![Figure 6.11 — P01 acceptance evidence.](../Images/Part_01/ch06_beginner_testing.svg)

*Figure 6.11 — P01 acceptance evidence.*


The original project requires ordinary-user tests for full report, missing tool, actual permission denial through a synthetic command, unwritable destination and timeout. Use a private PATH with controlled utility substitutions and synthetic files; never alter real procfs permissions. Verify restrictive report modes, eight success rows, partial status 2 and expected stderr, destination status 73 and timeout probe status 124. The historical chapter includes a successful five-case transcript. The newly published supplemental harness is an independently authored reproduction, not the recovered original test.sh. It has not been executed in this publication.

Download [beginner_test.sh](../Chapter_06_work/beginner_test.sh) into the same directory as collector.sh, inspect it, then run bash beginner_test.sh as an unprivileged user on a trusted GNU/Linux host. See [validation record](../Chapter_06_work/BEGINNER_VALIDATION.md).

Automotive assessment: design a collector for a read-only ECU rootfs with a separate writable diagnostic partition. Specify data allowlist, service identity, retention quota, timeout, overlap prevention and recovery from interrupted writes. Redact vehicle/customer identifiers, credentials, remote URLs and full environments. Add an explicitly approved build revision manifest as required by the original P01 checkpoint. Do not deploy unattended until security, retention and target compatibility are reviewed.

## 12. Exercises with explained answers

1. Why quote "$@"? Preserve argument boundaries, including empty values.
2. Why avoid eval? It reinterprets data as shell syntax and can execute unintended commands.
3. Is grep status 1 always a failure? No; it usually means no match.
4. Why enable pipefail? A failed upstream command must not be hidden by a successful last stage.
5. Can EXIT clean up after SIGKILL? No.
6. Why use mktemp? Avoid predictable-name collisions and create a unique resource.
7. Why retain stderr? It helps distinguish actual execution errors from absent tools or healthy no-match outcomes.
8. Why not collect full command lines? They may contain secrets or personal identifiers.
9. Why is status 2 useful? Partial evidence remains available without claiming complete success.
10. Why is an hourly timer not a deadline guarantee? Load, scheduling, clock behavior and manager availability affect execution.

## 13. Glossary and completion gate

Interpreter: program executing script language; positional parameter: invocation argument; array: ordered argument storage; pipefail: pipeline status policy; trap: registered shell action on specified event; TSV: tab-separated values; timeout: bounded-execution mechanism with limitations; procfs: kernel-provided filesystem view; retention: controlled evidence storage and deletion policy; failure injection: controlled reproduction of error conditions.

Before Chapter 07, reproduce the original six exercises, run and inspect the P01 tests, document the approved build metadata extension and explain all five failure scenarios. Record actual results and limitations. The original 18 sections and references remain the advanced source. Historical author tests are not independent learner acceptance or production qualification.
