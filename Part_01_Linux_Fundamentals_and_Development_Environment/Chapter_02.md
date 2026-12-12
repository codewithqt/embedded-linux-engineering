# Chapter 02 — Linux Shell, Filesystem Hierarchy and Everyday Development Commands

**Professional Embedded Linux Engineering | Part 01 — Linux Fundamentals and Development Environment**  
**Curriculum:** V2.0 | **Estimated learning time:** 5 hours (5 non-project + 0 project)  
**Prerequisite:** Chapter 01 | **Project mapping:** P01 — Linux Diagnostic Collection and Automation Toolkit  
**Status:** Ready for Review; not yet approved.

## 1. Chapter introduction

Imagine that a gateway image fails to build after a BSP update. Your workspace contains several thousand files, generated kernel configurations, compiler output and logs from multiple build variants. The IDE reports only that the build failed. Before attaching GDB or changing source code, you need to discover which build failed, locate the relevant artifacts and preserve evidence. The Linux shell is an engineering interface for precisely this work.

In a microcontroller IDE, many operations are hidden behind graphical menus. On a Linux host, those operations are usually explicit programs manipulating files and streams. Understanding what the shell does before a program runs, and what the kernel does once it runs, prevents subtle mistakes that can destroy build artifacts or conceal failures.

This chapter develops that mental model. Chapter 03 will extend it into permissions and administration; Chapter 06 will develop reusable automation. The present chapter concentrates on safe interactive use and a small reproducible diagnostic exercise.

## 2. Learning objectives

The exact curriculum objective is **Navigate and inspect a Linux development host safely and efficiently.** On completion you should be able to:

- Explain the filesystem hierarchy, mounts and the distinction between a path and a file object.
- Navigate absolute and relative paths, and distinguish hard and symbolic links.
- Predict shell argument expansion and preserve filenames with whitespace or unusual characters.
- Explain descriptors, redirection ordering, pipelines and their failure semantics.
- Select and combine `grep`, `find`, `sort`, `awk` and `sed` to inspect build evidence.
- Interpret basic read-only observations from `/proc`, `/sys` and `/dev`.
- Use manual pages to verify unfamiliar commands and their portability.
- Find and summarize build logs, preserve filenames containing spaces, and explain every pipeline stage (the curriculum's practical completion evidence).

Suggested five-hour allocation: filesystem and navigation 55 min; shell expansion 55 min; descriptors and pipelines 55 min; search and processing 55 min; kernel interfaces 30 min; integrated lab and assessment 50 min. Total 300 min.

## 3. Prerequisites and conceptual foundation

Chapter 01 introduced processes, user/kernel boundaries and system calls. A **terminal** provides interactive input/output; a **shell** interprets command language. They are not synonymous. Bash is the shell used for exercises. A terminal emulator such as GNOME Terminal can host Bash, a debugger or other interactive programs. A shell can also run without a terminal in CI.

An external command is normally an executable found through `PATH` (or specified by pathname); a builtin runs as part of the shell's implementation. `cd` must change the shell's own working directory to affect later commands. An external child changing its directory cannot change its parent's working directory.

Baseline: Ubuntu 24.04 LTS host; Linux 6.12 LTS reference kernel; ARM64/AArch64 target; QEMU, Buildroot, U-Boot and GCC; C11 for later user-space programming. These shell labs require Bash and GNU user-space utilities on the host, not root, QEMU or a physical board. The host kernel need not be 6.12. Embedded BusyBox utilities may support fewer options; do not assume GNU extensions are available on a target.

Start by identifying the environment (read-only):

```bash
cat /etc/os-release
uname -srmo
printf 'Current Bash: %s\n' "$BASH_VERSION"
command -v find grep sort awk sed
```

`uname` describes the running kernel, not the distribution version. `$SHELL` usually describes your configured login shell, not necessarily the interpreter executing a script. `$BASH_VERSION` is Bash-specific. If needed, start `bash` explicitly. Commands in this chapter assume Bash, unless noted.

## 4. Engineering motivation and problem statement

A build system produces files and returns status codes. A diagnostic service emits records. A device driver exposes interfaces. All three can be examined through ordinary Linux tools, but that shared interface can be deceptive: a regular file stores bytes, while a sysfs attribute may invoke kernel code on access. A command that merely reads a build log may block or have other effects when used on a device node.

Three frequent engineering problems are locating artifacts in a tree with symbolic links and multiple mounted filesystems, selecting exact error records without losing filenames, and distinguishing a successful filter from a failed upstream command. The shell solves these through composable commands, but only if arguments, data streams and exit status are treated as different interfaces.

## 5. Theoretical fundamentals

### 5.1 Filesystem hierarchy and mounts

Linux presents a tree rooted at `/`. Unlike typical Windows drive-letter paths, other filesystems can be attached to directories within that tree. A mount is an attachment of a filesystem at a location in a mount namespace. A container or another process may see a different mount topology. A mount can hide the underlying directory contents until it is detached.

The Filesystem Hierarchy Standard (FHS 3.0) specifies conventional placement, not a guarantee that every minimal embedded image contains every directory. Ubuntu uses a merged `/usr` layout on standard installations; for example `/bin` may be a symlink to `/usr/bin`. Verify rather than assuming separate partitions.

| Directory | Typical role | Embedded engineering example |
|---|---|---|
| `/` | Root of the visible hierarchy | Target root filesystem |
| `/bin`, `/sbin` | Essential commands, administration tools; may link into `/usr` | Boot/recovery utilities |
| `/usr/bin`, `/usr/sbin` | Installed programs | Diagnostic executables |
| `/lib`, `/usr/lib` | Libraries and related runtime files | Dynamic loader and shared objects |
| `/etc` | Host-specific configuration | Service and network settings |
| `/home` | User home directories | Development workspace |
| `/root` | Root user's home | Not the root directory `/` |
| `/var` | Variable data | Logs, cache, persistent application state |
| `/run` | Runtime state | PID files, sockets; often tmpfs |
| `/tmp` | Temporary files | Scratch tests; retention not guaranteed |
| `/boot` | Boot artifacts where applicable | Kernel and boot configuration |
| `/dev` | Device nodes and special interfaces | UART nodes, null device |
| `/proc` | Kernel/process observations and controls | Memory and process status |
| `/sys` | Kernel object/attribute view | Device and driver relationships |
| `/opt` | Add-on packages | Vendor SDK installation |
| `/mnt`, `/media` | Conventional mount locations | Test rootfs or removable storage |

For a target, inspect the actual rootfs rather than assuming the host layout. A Buildroot image may omit package management, systemd or GNU tools entirely. A read-only rootfs may keep writable data in separately mounted storage. `/var/log` is not a guarantee of persistent logs.

Read-only observations: `ls -ld /bin /usr/bin /run`, `findmnt -T /`, `findmnt -T /proc`. `findmnt` is a util-linux command, not a shell builtin. `-T` resolves the filesystem containing the specified path. Output depends on mounts and namespaces.

### 5.2 Paths and working directory

An absolute path begins with `/`; a relative path begins from the current working directory (or from a directory descriptor for some system calls). `.` represents the current directory, `..` the parent under applicable resolution rules. `~` is shell expansion, not a special kernel pathname. Linux paths are case-sensitive on typical native Linux filesystems, but filesystem-specific exceptions exist.

```bash
pwd
pwd -P
cd -- "$HOME"
ls -lah -- .
```

`pwd -P` reports the physical working directory rather than Bash's logical symlink-based view. `ls -l` displays metadata, `-a` includes hidden entries and `-h` makes sizes human-readable. `--` terminates option parsing for these commands. Do not parse `ls` output as a machine-readable filename list.

### 5.3 Inodes, directory entries and links

An inode represents filesystem object metadata (type, permissions, ownership, timestamps, link count and filesystem-specific storage information). A directory maps names to objects; a name is not generally stored as the canonical name in the inode. Inode numbers are meaningful within a filesystem, not globally unique. Compare device and inode together when determining object identity.

A **hard link** adds a directory entry referring to the same inode. Changes to the file through either name are visible through both. Ordinary hard links cannot span filesystems; hard links to directories are generally prohibited. A **symbolic link** is a separate filesystem object containing a pathname. A relative target is resolved relative to the directory containing the link, not the caller's working directory. Symlinks may cross filesystems and may dangle.

```text
build.log ───────┐
                 ├── inode 417 ── file data
hard.log ────────┘

symbolic.log ── inode 812 ── pathname "build.log"
                                  │
                                  └── resolution to inode 417
```

Conceptual inode numbers only. Removing `build.log` removes one directory entry, not necessarily the file data. A hard link remains usable; a symlink targeting the removed name may dangle. Even after the last hard link is removed, an open file can remain accessible until references are released. This is why deleting a log may not immediately free its disk space if a service still holds it open.

### 5.4 Shell parsing, expansions and quoting

When you type `grep ERROR "$file"`, the shell recognizes command words, performs applicable expansions, removes syntactic quotes and passes arguments to the program. Quotes are not usually included in the argument itself. Bash performs brace expansion first, then tilde/parameter/arithmetic/command substitution (and process substitution where supported), followed by word splitting, filename expansion and quote removal, subject to context-specific rules.

| Form | Meaning |
|---|---|
| `'literal $HOME'` | Single quotes preserve the enclosed literal text |
| `"$HOME"` | Double quotes permit parameter expansion while protecting its result from ordinary word splitting and globbing |
| `\ ` | Escapes a space outside quotes |
| `"$(command)"` | Command substitution; trailing newlines removed |
| `$((2+3))` | Arithmetic expansion |
| `*.log` | Shell pathname expansion |
| `'*.log'` | Literal pattern passed to another command |
| `"${name}"` | Explicit variable-name boundary |

Example, run anywhere (no writes):

```bash
file='ecu A/build.log'
printf '<%s>\n' "$file"
printf '<%s>\n' $file
printf '%s\n' 'literal $HOME' "$HOME"
```

The first `printf` receives one filename argument; the second normally receives two words under default IFS. Unquoted expansion can also trigger globbing. Never use `for f in $(find ...)` to enumerate arbitrary filenames. Command substitution removes trailing newlines and cannot preserve NUL bytes in Bash variables.

Bash normally leaves unmatched globs literal; `nullglob` removes unmatched patterns and `failglob` reports an error. Hidden names are normally excluded by globbing unless explicitly matched or options change. `find -name '*.log'` quotes the pattern so `find`, not Bash, evaluates it for each candidate. `grep` regular expressions are another pattern language: `.*` is a regex, while `*` is a shell glob. Use `grep -F` for fixed text when regex is unnecessary.

### 5.5 Everyday commands and safe usage

| Command | Use and important options | Side effects / caution |
|---|---|---|
| `pwd`, `cd` | Inspect/change working directory | `cd` affects current shell |
| `ls -lah` | Human-readable listing | No machine-safe filename encoding assumed |
| `mkdir -p` | Create missing directories | Writes filesystem; verify path |
| `touch` | Create empty file or update timestamps | Changes metadata of existing file |
| `cp -a` | Copy while preserving attributes as supported | Destination may be overwritten |
| `mv -i` | Move or rename with overwrite prompt | Across filesystems may copy then remove |
| `rm -i` | Remove selected entries with prompt | No general undo; never test on system paths |
| `rmdir` | Remove empty directory | Safer than recursive removal for empty dirs |
| `stat` | Examine file metadata | Read-only; default behavior differs for symlink dereference |
| `file` | Identify content type heuristically | Not a security or ABI guarantee |
| `cat`, `less` | Read text; `less` for large output | Avoid indiscriminate reads of device nodes |
| `head`, `tail` | First/last lines | `tail -F` follows by name with retry (GNU) |
| `wc -l` | Count newline characters | A final unterminated line is not counted |
| `du`, `df` | File-tree usage vs filesystem capacity | Different measurements, covered in Ch03 |
| `cmp`, `diff -u` | Compare bytes or text | Exit status 1 means difference, not tool failure |
| `command -v`, `type -a` | Discover command resolution | Does not prove binary is trustworthy |

Practice only in the disposable lab directory in Section 9. Commands that modify files require write permission on the appropriate objects/directories; no `sudo` is needed here. Do not use `chmod 777` or root as a troubleshooting shortcut.

## 6. Internal working

### 6.1 Path resolution through VFS

The virtual filesystem (VFS) is the kernel abstraction that lets applications use common file operations across different filesystems. A pathname lookup starts at the process's root or working directory and resolves components using dentries (cached directory-entry representations), inodes and mount relationships. Permission checks and symlink resolution occur during the walk as appropriate. The dentry cache can accelerate repeated lookups; it does not guarantee that a future lookup sees the same object if another process renames a path.

When an application opens a regular file, the kernel associates an open file description (kernel `struct file`) with a file descriptor in that process's descriptor table. File position and status flags belong to the open description; descriptor flags such as close-on-exec belong to the descriptor. Duplication can make multiple descriptors refer to the same open description. Reads may use the page cache, filesystem operations and ultimately storage I/O on a cache miss. Not all files use the same path (procfs/sysfs are examples).

Linux 6.12 reference source navigation: `fs/namei.c` (pathname lookup), `fs/open.c` (open-related implementation), `fs/read_write.c` (read/write paths), `include/linux/fs.h` (core VFS types). This is a conceptual walkthrough, not a claim that every filesystem or every I/O mode executes one identical call chain. Detailed APIs arrive in Chapters 11–12.

### 6.2 File descriptors and redirections

By convention descriptor 0 is standard input, 1 standard output and 2 standard error. A descriptor is a small integer index into the process's descriptor table. The shell can arrange these before executing a command. Redirection changes descriptor associations, not the program's source code.

| Syntax | Effect |
|---|---|
| `cmd >out.txt` | Open/create and normally truncate output file; assign stdout |
| `cmd >>out.txt` | Append stdout |
| `cmd 2>err.txt` | Redirect stderr |
| `cmd <in.txt` | Redirect stdin |
| `cmd >all.txt 2>&1` | Redirect stdout then duplicate its current destination to stderr |
| `cmd 2>&1 >out.txt` | Duplicate original stdout to stderr first; then redirect stdout only |
| `cmd1 | cmd2` | Connect stdout of cmd1 to stdin of cmd2 |

`2>&1` duplicates the current descriptor association; it does not create a permanently linked alias that follows later redirections. Redirection happens before command execution, so `cat file >file` can truncate the input before `cat` reads it. Never use that pattern to edit a file.

### 6.3 Pipelines, blocking and scheduling

A pipe is a kernel-managed byte stream with read and write endpoints. Bash generally arranges processes and descriptor duplication, closes unused endpoints and executes commands (external utilities typically via an exec-family mechanism). Linux pipe implementation is in `fs/pipe.c`; descriptor handling includes `fs/file.c`. Pipeline commands may run concurrently, including on different cores. A read from an empty pipe blocks when writers remain and blocking mode is used; when all write endpoints are closed, a drained pipe yields EOF. A full pipe can block a writer. If no readers remain, a write normally generates SIGPIPE and fails with EPIPE if the process survives the signal. Capacity and atomic-write limits are distinct; do not assume a universal pipe capacity.

An RTOS queue preserves message boundaries in many implementations; a Linux pipe is a byte stream. Newline-separated logs are an application convention, not a pipe guarantee. A command may perform buffered I/O in user space as well, explaining delays in real-time-looking pipelines.

Bash returns the last command's status by default. With `set -o pipefail`, the pipeline returns the rightmost nonzero status, or zero if all succeed. `PIPESTATUS` provides individual statuses and must be captured immediately. `grep` returns 0 for a match, 1 for no matches and normally 2 for an error; treat those conditions differently. `pipefail` is useful, but a deliberately early consumer such as `head` can induce SIGPIPE upstream. Do not blindly classify every nonzero pipeline result as data corruption.

## 7. Architecture and execution flow

```mermaid
flowchart TD
    A[Terminal command] --> B[Shell parses syntax]
    B --> C[Expands words and prepares arguments]
    C --> D[Creates pipes and opens redirection files]
    D --> E[Runs builtin or launches executable]
    E --> F[Kernel resolves file descriptors and paths]
    F --> G[Filesystem or device operations]
    G --> H[Output and exit status]
    H --> I[Shell reports result]
```

Figure 1. Conceptual execution flow. Some builtins need no child; a pipeline contains multiple execution contexts and the precise expansion/redirection sequence depends on command syntax.

```text
              fd 1                   fd 1
find ──────────────────> sort ──────────────────> inventory file
        kernel pipe          open file description
  fd 2 ──> terminal      fd 2 ──> terminal
```

Figure 2. Data flow for a filename inventory. `find` emits bytes, `sort` orders them, Bash establishes output redirection. Errors remain visible on stderr unless separately redirected. Using NUL records end-to-end preserves filename boundaries. A pathname can contain newline but not NUL, and an individual component cannot contain `/`.

## 8. Practical embedded Linux use cases

### 8.1 Build failure triage

For a failed gateway build, identify the build variant and find its logs before searching the entire filesystem. Work inside the known workspace. Inspect timestamps and artifact names, then search specific patterns. A message such as `ERROR CAN timeout` in a simulated log is evidence of a reported symptom, not proof that a physical CAN controller failed. Preserve raw logs and report the selected filters and command status.

### 8.2 Host versus target confusion

A developer may inspect `/proc/cpuinfo` on the x86 host while debugging an ARM64 target. The result describes the environment where the command runs. Identify host/target explicitly using `uname -m` and image metadata. In QEMU user-mode emulation, the host kernel still provides system calls; system-mode emulation boots a guest kernel. Chapter 28 develops that distinction.

### 8.3 Kernel observations through special files

Read-only examples (availability and permissions vary):

```bash
head -n 5 /proc/meminfo
cat /proc/uptime
head -n 12 /proc/$$/status
ls -l /proc/$$/fd
ls -l /sys/class/net
ls -l /dev/null /dev/zero
stat -c '%F %t:%T %n' /dev/null
```

`$$` identifies the invoking Bash process in this interactive example. `/proc/<pid>/status` reports process attributes; `/proc/<pid>/fd` contains symbolic representations of open descriptors, with access restrictions. `/proc/meminfo` reflects kernel-reported memory metrics, not necessarily a container's cgroup limit. `/sys/class/net` exposes network-device relationships; names vary and links can disappear during hotplug. `/dev/null` is a character device that discards writes and yields EOF on reads; `/dev/zero` supplies zero bytes. `stat %t:%T` shows device major/minor in hexadecimal for special files. Do not run unbounded `cat /dev/zero`.

Procfs exposes process and kernel data; sysfs represents kernel objects and attributes, where reads can invoke subsystem callbacks. Device nodes connect file operations to kernel device implementations. These are not ordinary persistent log files. Never write to `/proc/sys`, `/sys` or arbitrary `/dev` nodes in this introductory lab. Reading some device interfaces can also have side effects or block.

## 9. Complete command examples

### 9.1 Create a safe workspace and run the integrated lab

Save the following as `lab.sh`, or use the bundled `lab.sh`. Execute `bash -n lab.sh` to check syntax, then `bash lab.sh`. It requires Bash, GNU findutils/coreutils/grep, awk and ordinary user permissions. It creates a private temporary directory and retains results for review. It does not modify system files or require privileged access. The input is synthetic, not actual vehicle logs.

```bash
#!/usr/bin/env bash
# Run as a normal user. All writes stay in a new private temporary directory.
set -euo pipefail
export LC_ALL=C
umask 077
lab=$(mktemp -d "${TMPDIR:-/tmp}/embedded-linux-ch02.XXXXXXXX")
printf 'Lab directory: %s\n' "$lab"
cd -- "$lab"
mkdir -p -- 'logs/ecu A' 'logs/ecu B' reports
printf '%s\n' 'INFO startup' 'ERROR CAN timeout' 'WARN retry' 'ERROR CAN timeout' > 'logs/ecu A/build.log'
printf '%s\n' 'INFO startup' 'ERROR link failure' 'WARN retry' > 'logs/ecu B/build.log'
printf '%s\n' 'INFO clean build' > 'logs/clean.log'
printf '%s\n' 'ERROR test fixture' > 'logs/-test file.log'
printf '%s\n' 'INFO newline filename' > $'logs/line\nbreak.log'
# NUL-separated inventory retains spaces and even embedded newlines.
find logs -type f -name '*.log' -print0 | sort -z > reports/files.nul
count=0
while IFS= read -r -d '' file; do
    printf 'FILE %q\n' "$file"
    count=$((count + 1))
done < reports/files.nul
[[ $count -eq 5 ]]
# Preserve file arguments; fail on read errors but accept grep's no-match status.
find logs -type f -name '*.log' -exec bash -c '
    grep -hE "^ERROR " -- "$@" || { rc=$?; [[ $rc -eq 1 ]] || exit "$rc"; }
' bash {} + | sort | uniq -c | sort -k1,1nr -k2 > reports/errors.txt
cat reports/errors.txt
printf '%s\n' '      2 ERROR CAN timeout' '      1 ERROR link failure' '      1 ERROR test fixture' > reports/expected.txt
# Compare counts and text, ignoring uniq's implementation-specific padding.
awk '{$1=$1; print}' reports/errors.txt > reports/actual.normalized
awk '{$1=$1; print}' reports/expected.txt > reports/expected.normalized
cmp reports/actual.normalized reports/expected.normalized
# Link experiment: same inode for hard link; distinct inode for symlink.
ln -- 'logs/ecu A/build.log' reports/hard.log
ln -s -- '../logs/ecu A/build.log' reports/symbolic.log
[[ 'logs/ecu A/build.log' -ef reports/hard.log ]]
[[ -L reports/symbolic.log ]]
cmp 'logs/ecu A/build.log' reports/symbolic.log
printf 'PASS: inventory, error summary and links\n'
printf 'Artifacts retained in %s\n' "$lab"
```

Expected summary (spacing may vary):

```text
      2 ERROR CAN timeout
      1 ERROR link failure
      1 ERROR test fixture
PASS: inventory, error summary and links
```

There are five inventory entries, including a filename with a newline and one with a leading hyphen in its basename. The script prints Bash-escaped representations for inspection. It retains files in the printed lab directory. Enter that directory using `cd -- '/tmp/embedded-linux-ch02.REPLACE_WITH_ACTUAL_SUFFIX'` with the actual path, not the literal placeholder. All subsequent workspace examples assume that directory. Do not delete it until you have reviewed the results. For cleanup, inspect `pwd -P`, leave the directory, and remove only the specific generated directory using your normal file manager or interactive removal; never recursively remove a variable of uncertain value.

### 9.2 Navigation and metadata exercises

```bash
pwd -P
ls -lah -- logs reports
find logs -type f -name '*.log' -print
stat -c 'device=%d inode=%i links=%h %n' -- 'logs/ecu A/build.log' reports/hard.log
stat -c '%F inode=%i %n' -- reports/symbolic.log
readlink -- reports/symbolic.log
```

`find -print` is useful for human observation but ambiguous with embedded newline names. The lab's `-print0` is the machine-safe version. The two hard-link names have the same device/inode and a link count of two in this fixture. The symbolic link has separate metadata, and `readlink` shows its relative target. GNU `stat -L` follows a symlink. Exact inode numbers vary.

### 9.3 Search, transform and aggregate

```bash
grep -nF -- 'ERROR CAN timeout' 'logs/ecu A/build.log'
grep -nE -- '^(ERROR|WARN) ' 'logs/ecu B/build.log'
find logs -type f -name '*.log' -exec grep -HnF -- 'ERROR' {} +
awk '$1 == "ERROR" {print $2, $3}' 'logs/ecu A/build.log'
sed -n 's/^ERROR /FAULT /p' 'logs/ecu A/build.log'
LC_ALL=C sort reports/errors.txt
```

`grep -n` includes line numbers; `-F` matches literal text, `-E` enables extended regex, `-H` includes filename. `find -exec ... {} +` batches paths as individual arguments, avoiding word splitting and excessive process startup. The third command is an interactive inspection example, not a robust machine-readable report: filename prefixes can contain delimiters or newlines; use the integrated lab's explicit error policy for automated processing. `awk` selects fields and applies conditions; its default field splitting treats runs of whitespace as separators. `sed -n` disables default printing and the substitution's `p` prints matching modified lines; it does not change the source file. `sort` orders records; its locale can affect comparisons. `LC_ALL=C` provides reproducible byte-oriented sorting for this fixture.

Expected first command: lines 2 and 4 contain `ERROR CAN timeout`. The `awk` command produces `CAN timeout` twice; `sed` produces `FAULT CAN timeout` twice. The final sort is lexicographic, not necessarily numerical. `sort -n` or `sort -k1,1nr` is appropriate when the leading field is a count.

### 9.4 Redirection order and status lab

Run inside the generated workspace. This creates two new report files; the names are intentionally different from lab evidence.

```bash
{ printf 'OUT\n'; printf 'ERR\n' >&2; } >reports/both.txt 2>&1
{ printf 'OUT\n'; printf 'ERR\n' >&2; } 2>&1 >reports/only-out.txt
cat reports/both.txt
cat reports/only-out.txt
(
    set +e
    set -o pipefail
    false | true
    printf 'pipeline=%s stages=%s\n' "$?" "${PIPESTATUS[*]}"
)
```

The second group emits `ERR` to the original stdout (normally terminal). `both.txt` contains OUT and ERR; `only-out.txt` contains OUT only. The status demonstration runs in a subshell to avoid changing the caller's settings. Expected `pipeline=1 stages=1 0`. The expansion captures both statuses before `printf` itself changes them. Only two files are created by this example; no system state is modified.

### 9.5 Discovering commands with manual pages

```bash
help cd
man 1 grep
man 1 find
man 2 open
man 5 proc
man -k 'file descriptor'
```

`help` documents Bash builtins. `man` section 1 contains user commands, 2 system calls, 3 library interfaces, 4 device/special files, 5 file formats and conventions, 7 miscellaneous and 8 administration. `man -k` searches the installed whatis database. Minimal images may not ship manual pages; use the development host or matching official documentation. On Ubuntu, the `man-db`, `manpages` and `manpages-dev` packages may be useful; installation changes the host and is not required for the core lab. Verify local options with `--help` and version output; not every utility implements GNU flags.

## 10. Logical explanation of the integrated lab

1. `set -euo pipefail` enables early exit in applicable contexts, unset-variable errors and pipeline failure propagation. It is not a complete error-handling strategy: `errexit` has exceptions in conditionals and lists. The grep return-code policy is explicit.
2. `LC_ALL=C` fixes the sorting locale; `umask 077` limits default access to newly created files. `mktemp -d` creates a unique directory rather than reusing a predictable shared path. `cd -- "$lab"` protects whitespace and option interpretation.
3. Each `printf` writes a controlled fixture. `%s\n` emits one record per argument without interpreting it as a format string. Bash `$'...'` creates the newline-containing filename.
4. `find ... -print0` emits NUL-terminated filenames. `sort -z` preserves these record boundaries (GNU extension). `read -r -d ''` consumes one NUL record without backslash interpretation; `IFS=` prevents trimming whitespace. `%q` is Bash's human-readable escaped representation, not a portable interchange format.
5. `find -exec bash -c '...' bash {} +` passes filenames as positional arguments to a child Bash. The first `bash` after the script becomes `$0`; the remaining arguments are `$@`. Quoted `"$@"` preserves each original filename separately. `--` prevents accidental option interpretation. GNU find reports a failed `-exec ... {} +` invocation with nonzero overall status.
6. `grep -hE '^ERROR '` emits matching records without filename prefixes. On status 1, no matches are acceptable; other failures are propagated. Under `pipefail`, a failed search prevents successful completion, even if downstream commands wrote partial output. The lab directory is private and a failed run is not a valid report.
7. `sort | uniq -c` places identical lines together and counts them; `sort -k1,1nr -k2` orders by descending count and then message. This aggregation intentionally discards provenance; in production retain the raw logs and a per-source report as well. It counts identical records, not independent physical faults.
8. `awk '{$1=$1; print}'` normalizes whitespace in the controlled fixture. `cmp` asserts expected data exactly after normalization. Do not normalize arbitrary diagnostic messages without understanding the schema.
9. `ln` creates a hard link, `ln -s` creates a symbolic link. Bash `-ef` checks the same device/inode after dereferencing; `-L` checks symbolic-link type. `cmp` verifies the link resolves to identical contents. The lab verifies behavior, not filesystem implementation internals.

## 11. Technical diagrams and illustrations

The execution-flow diagram in Section 7 and the inode relationship in Section 5 are original conceptual illustrations. An additional standalone SVG below depicts shell-to-kernel relationships (not a hardware schematic).

![Shell command execution, descriptor table, VFS and filesystem objects](../Images/Part_01/ch02_shell_vfs.svg)

Figure 3. Shell expansion constructs arguments; descriptors represent open interfaces; VFS connects path lookup and file operations to the selected filesystem. A pipeline uses kernel pipes rather than routing all bytes through the shell itself.

## 12. Debugging and failure analysis

Use a consistent approach: symptom → reproduce in a small fixture → inspect arguments and exit status → identify the responsible layer → correct → verify and add a regression test.

| Symptom | Likely cause | Investigation | Correction |
|---|---|---|---|
| `No such file or directory` | Wrong cwd, misspelling, dangling link | `pwd -P`, `ls -ld`, `readlink` | Correct path; check mount and link target |
| `Permission denied` | Access checks on file or parent | `id`, `ls -ld`, `namei -l` (util-linux) | Obtain intended access; avoid root shortcut |
| Filename split into two arguments | Unquoted variable | `printf '%q\n' "$file"`, compare argument list | Quote expansion; use arrays/NUL records |
| `find` returns no logs | Shell expanded pattern or wrong root | Check cwd and quote pattern | `find logs -name '*.log'` |
| Report is empty despite failure | Upstream stderr or status discarded | Inspect stderr, use `pipefail`, capture statuses | Propagate failures, retain raw logs |
| `sort` order differs across hosts | Locale differences | `locale`, compare `LC_ALL=C` output | Pin locale if ordering is part of contract |
| Deleted log still occupies disk | Process holds open file | Inspect authorized process fd links; `lsof +L1` if available | Coordinate log reopen/rotation |
| `cat` appears to hang | FIFO/device or producer not closed | Inspect object type with `stat`; check process state | Use intended interface and bounded reads |

To see shell-expanded commands, use `bash -x lab.sh` in the synthetic lab. Trace output goes to stderr by default and can expose secrets in real deployments. It does not show kernel syscalls. Optional read-only syscall observation if `strace` is installed: `strace -e trace=openat,read,close cat /proc/uptime`. This traces the spawned process, including loader activity; exact calls vary by libc and implementation. `strace` uses tracing facilities and can change timing. Do not attach to a production ECU process without authorization.

A frequent mistake is reading the last command's exit code and assuming the entire pipeline worked. Reproduce with `false | true`, then enable `pipefail`. For `grep` no-match, explicitly map status 1 to an empty valid result only when that is permitted by the requirement. If a report is used by CI, publish it only after successful validation (e.g., stage it in a private file and rename within one filesystem). Atomic rename visibility is not equivalent to power-loss durability.

## 13. Performance and resource analysis

| Operation | Cost driver | Engineering choice |
|---|---|---|
| Directory traversal | Number of entries, metadata cache, filesystem latency | Restrict search root; consider `-xdev` when mount boundaries matter |
| `find -exec ... {} \\;` | One process per match | Batch with `{}` `+` where semantics allow |
| `grep` streaming | Bytes examined, pattern complexity, I/O | Fixed strings when appropriate; filter early |
| `sort` | Comparisons, memory and temporary spill I/O | Restrict input, budget temporary storage |
| Pipelines | Processes, pipe copies, buffering, scheduling | Combine logically; measure rather than assume |
| Repeated sysfs reads | Kernel callback work and device-specific behavior | Avoid high-rate polling without subsystem guidance |

For N fixed-size records, comparison sorting is typically O(N log N) comparisons; real time also depends on variable record lengths, locale and spill behavior. A streaming filter generally requires bounded working state for simple records, but implementation and unusually long lines matter. A pipeline can overlap computation, but that does not guarantee lower latency. Avoid claiming that one tool is always faster than another.

Optional measurement in the lab: `time find logs -type f -name '*.log' -exec wc -l {} +` versus `time find logs -type f -name '*.log' -exec wc -l {} \;`. The first can emit an extra total line and is not an identical output interface; compare process invocation overhead, not output bytes. Tiny fixtures are dominated by startup noise. Repeat with a larger synthetic tree, same conditions and several runs. Do not drop system caches or run stress tests on a shared build host. Record elapsed/user/system time, record count, versions, cache conditions and storage type. No benchmark numbers are claimed here.

## 14. Security, reliability and production considerations

Shell scripts are part of the build and diagnostic attack surface. A malicious or simply unusual filename must remain data, not become shell syntax. Avoid `eval`, interpolating untrusted text into `bash -c`, and executing generated log content. Use positional parameters and `--` where supported. Quoting prevents argument splitting but does not by itself prevent option injection, unsafe path traversal, or time-of-check/time-of-use races. Security-sensitive file handling requires stronger directory and descriptor-based designs introduced later.

Use least privilege. Do not install arbitrary tools or run unknown commands with `sudo`. A private temporary directory avoids many shared `/tmp` naming hazards. Treat environment variables, PATH, shell startup files, aliases and locale as configuration inputs; use a controlled environment for CI. Record tool versions and the exact command. Avoid logging vehicle identifiers, credentials or diagnostic payloads without a defined retention and access policy. Raw evidence and derived reports have different integrity and privacy requirements.

For automotive targets, remember that BusyBox command subsets vary by configuration; `/proc` may restrict visibility, `/sys` may be read-only, and device nodes may be permission-controlled. A diagnostic collector must fail clearly if expected interfaces are absent. It must also bound output size and runtime, handle disappearing devices and avoid perturbing critical workloads. The introductory script is not a production collector: it has controlled inputs and no quotas, timeout enforcement or adversarial directory traversal guarantees.

## 15. Common mistakes and engineering best practices

- **Using absolute host paths in target scripts:** host paths may not exist on the target. Parameterize deployment roots and verify architecture and environment.
- **Parsing `ls` or newline-delimited filenames:** ambiguous names corrupt processing. Use NUL records or `find -exec`.
- **Assuming symlink and hard link are interchangeable:** deleting or replacing a target name changes symlink behavior and may leave hard links on the old inode. Verify identity with device/inode metadata.
- **Using `>` when append was intended:** truncation can happen before command execution. Use explicit output destinations and inspect before overwriting.
- **Suppressing all stderr:** hides permission, I/O and syntax failures. Preserve error channels and check status.
- **Confusing shell glob and regex:** quote the pattern intended for the receiving utility. Use `grep -F` for literal input.
- **Searching `/` indiscriminately:** can traverse pseudo-filesystems, removable devices and large network mounts. Search a known root and use mount constraints when appropriate.
- **Treating a passing command as a production test:** a command result is evidence only for the tested environment and conditions. Record limitations.

## 16. Hands-on exercises and labs

Complete these in the generated private workspace. Do not use system paths for destructive operations. Full solutions are intentionally not supplied; the integrated example provides the foundation.

| Exercise | Requirement | Acceptance criteria / hint |
|---|---|---|
| 1. Hierarchy inventory | Classify `/etc`, `/var`, `/run`, `/proc`, `/sys`, `/dev` | Explain stored vs generated data and mount differences |
| 2. Path navigation | Reach both ECU directories using absolute and relative paths | Show `pwd -P`; preserve whitespace |
| 3. Link lifetime | Create a disposable regular file, hard link and symlink; rename original | Predict each link's behavior; inspect device/inode and dangling link |
| 4. Quoting | Add a filename containing `[` and spaces | Inventory must contain it exactly once; avoid shell expansion |
| 5. Build-log analysis | Extend fixture with a new error record and regenerate summary | Correct counts, deterministic order, explain every stage |
| 6. Failure injection | Use a nonexistent path or invalid grep regex in a separate test pipeline | Report nonzero failure; distinguish no-match from errors |
| 7. Kernel observation | Compare host `/proc/uptime`, `/proc/$$/status`, `/sys/class/net` | Explain environment dependence; no writes |
| 8. Manual pages | Find documentation for `open`, `find`, `grep` | Explain why section 2 differs from section 1 and identify GNU extensions |
| 9. Design challenge | Sketch a P01 collector for two build variants | Preserve raw evidence, machine-safe names, errors, locale and bounded output |

Completion evidence: saved `reports/files.nul`, `reports/errors.txt`, successful comparison with expected results, and a written explanation of the pipeline and failure policy. For the link exercise use new disposable filenames rather than modifying the baseline evidence. A successful run of the supplied lab is a starting point, not a substitute for completing the exercises independently.

## 17. Interview and design questions

### Q1. Why is `cd` a builtin?

A working directory is process state. A child can change its own directory but cannot ordinarily change its parent's directory. A builtin changes the executing shell's state, so subsequent commands resolve relative paths from the new location. A subshell's `cd` still affects only that subshell.

### Q2. What is the distinction between an inode and a pathname?

A pathname is a sequence of names used to resolve an object within a directory and mount hierarchy. An inode represents filesystem metadata and identity. Multiple hard links may resolve to the same inode. The path can be renamed while an open descriptor continues to refer to the original object. Device plus inode is a useful identity comparison within the observed environment, not a permanent global ID.

### Q3. Why can a deleted log still consume storage?

Removing a directory entry does not necessarily release an open file. A process may retain an open file description, keeping the object alive after its last name disappears. Inspect authorized descriptor links and coordinate with the service to reopen logs. Space release and filesystem accounting can have additional filesystem-specific details.

### Q4. Why does `find . -name '*.c'` require quoting?

The pattern is intended for `find`. Without quotes Bash may expand it against the current directory before launching `find`, resulting in an incorrect or syntactically invalid argument list. Quotes preserve the pattern for evaluation against each candidate basename.

### Q5. How do you safely handle arbitrary filenames in pipelines?

Use `find -print0` with NUL-aware consumers or pass paths directly using `find -exec ... {} +`. Newlines are allowed in filenames, so a newline-delimited list is not unambiguous. Preserve individual arguments with `"$@"` or arrays and use option termination where supported.

### Q6. Explain `2>&1 >out` versus `>out 2>&1`.

Redirections are processed left to right. In the former, stderr duplicates the original stdout before stdout is redirected; stderr remains at the original destination. In the latter both descriptors refer to the newly opened output file. Duplication shares the current open description; it does not dynamically track later descriptor changes.

### Q7. Why can a pipeline stall even when CPU utilization is low?

The consumer may wait for input, the producer may block on a full pipe, a program may buffer user-space output, or I/O may be waiting on storage. Examine process state and syscall activity rather than assuming a CPU bottleneck. Ensure unused pipe endpoints are closed so EOF can be observed.

### Q8. Why is `grep` status 1 not necessarily a failure?

It means no matching records were selected. If the requirement allows no errors, an empty match set is valid. A status indicating an operational error is different. A robust pipeline preserves that distinction and does not suppress all failures with an unconditional `|| true`.

### Q9. How do procfs and sysfs differ from persistent files?

They expose kernel-generated information and interfaces. Reads may invoke kernel operations rather than retrieve stored disk bytes. Some files permit writes with real system effects. Procfs centers on process and kernel information; sysfs represents kernel objects and attributes. Access depends on configuration, permissions, namespaces and device lifetime.

### Q10. Why might a diagnostic command work on Ubuntu but fail on an embedded target?

The target may use BusyBox with different options, lack an executable or mount, use different libc or kernel configuration, or enforce different access policies. Identify the target environment and consult its local tooling. Validate the deployed implementation rather than inferring compatibility from a host run.

## 18. Chapter summary and knowledge assessment

The shell is a command interpreter, not the kernel. It converts command syntax into arguments and descriptor arrangements. Paths resolve through a filesystem namespace, while open descriptors refer to kernel-managed objects. Quoting and record delimiters protect data boundaries; pipelines compose tools but require deliberate error propagation. The filesystem hierarchy provides useful conventions, not a universal layout. Procfs, sysfs and device nodes require different assumptions from ordinary files.

Self-assessment (answer without executing first, then verify in the lab):

- Predict the number of arguments in `printf '%s\n' "$name"` and its unquoted equivalent when `name='ecu A'`.
- Explain why a symlink can dangle while a hard link survives a rename.
- Draw descriptor associations after each of the two redirection orders in Section 9.
- Explain why `find ... -print | xargs ...` is not safe for arbitrary filenames.
- Design a report that distinguishes zero matches from an unreadable log.
- Identify which filesystem interface you would inspect to observe a process's descriptors and why it may be inaccessible.

Suggested assessment criterion: independently complete exercises 1–8, explain all six assessment questions, and present a defensible P01 collector design. If you cannot predict expansion or pipeline status, repeat the relevant lab before progressing. Chapter 03 extends this foundation into access permissions, storage and administration.

### References and version notes

- [Filesystem Hierarchy Standard 3.0 — HTML directory](https://refspecs.linuxfoundation.org/FHS_3.0/fhs/): filesystem placement conventions.
- [Bash manual page](https://man7.org/linux/man-pages/man1/bash.1.html) and [GNU Bash manual](https://www.gnu.org/software/bash/manual/html_node/index.html): expansions, quoting, pipelines and redirections. Check installed Bash version for exact local behavior.
- [GNU Findutils manual](https://www.gnu.org/software/findutils/manual/html_mono/find.html), [GNU Coreutils manual](https://www.gnu.org/software/coreutils/manual/html_node/index.html), [GNU Grep manual](https://www.gnu.org/software/grep/manual/grep.html), [GNU sed manual](https://www.gnu.org/software/sed/manual/sed.html), [GNU awk manual](https://www.gnu.org/software/gawk/manual/gawk.html): tool semantics and extensions; the lab uses generic awk syntax.
- [Linux 6.12 VFS documentation](https://docs.kernel.org/6.12/filesystems/vfs.html), [procfs documentation](https://docs.kernel.org/6.12/filesystems/proc.html), [sysfs documentation](https://docs.kernel.org/6.12/filesystems/sysfs.html): kernel interfaces.
- [Linux man-pages: path_resolution(7)](https://man7.org/linux/man-pages/man7/path_resolution.7.html), [inode(7)](https://man7.org/linux/man-pages/man7/inode.7.html), [open(2)](https://man7.org/linux/man-pages/man2/open.2.html), [pipe(7)](https://man7.org/linux/man-pages/man7/pipe.7.html): system-call and object semantics.
- Linux reference source locations: `fs/namei.c`, `fs/open.c`, `fs/read_write.c`, `fs/pipe.c`, `fs/file.c`, `include/linux/fs.h`. Source locations are provided for further reading; a local Linux 6.12 source tree was not built or instrumented.

### Validation record

| Check | Result |
|---|---|
| Exact curriculum title, objective, prerequisites, hours and P01 mapping | Matched Curriculum V2.0 |
| All 18 mandatory sections | Present |
| Integrated lab syntax and execution | Passed on available Debian 13 x86_64 host, Linux 6.18.64, Bash 5.2.37 |
| Five filename records including whitespace and newline | Passed |
| Error aggregation compared to expected fixture | Passed |
| Hard-link identity and symlink type/content | Passed |
| Redirection order and pipeline status | Executed; expected results observed |
| Other interactive commands and independent exercises | Reasoned, not comprehensively executed |
| Mermaid | Manually reviewed; parser not available in this environment |
| Ubuntu 24.04, Linux 6.12 runtime, ARM64/QEMU and physical ECU | Not executed |
| Production workload measurements | Not performed |

No C example is necessary in this command-focused chapter; C system programming is introduced progressively. No chapter or project approval is inferred from the request to proceed. The lab and validation log accompany the Markdown and illustration in the chapter bundle. No next chapter has been started.
