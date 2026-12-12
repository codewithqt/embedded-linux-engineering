# Chapter 02 — Linux Shell, Filesystem Hierarchy and Everyday Development Commands
## Beginner-to-advanced guided tutorial

Read this guide before the [professional chapter](Chapter_02.md). The original 18 sections, five-hour core allocation and P01 mapping remain unchanged. Additional practice is optional and may take longer. Use Bash and GNU utilities on an ordinary Linux user account; no root access is required. Ubuntu 24.04 is the curriculum host baseline. BusyBox target utilities may differ.

## 1. Why learn the shell?

![Terminal, shell, command and kernel](../Images/Part_01/ch02_beginner_shell_layers.svg)

*Follow an interactive command from input to kernel services.*


A gateway build fails. There are hundreds of log files and the IDE reports only failure. Instead of opening every file, we can ask Linux to locate logs, search for errors and summarize them. The shell lets us compose small tools into a repeatable investigation. It is not the kernel and is not the terminal. The terminal supplies input and output; Bash interprets commands; programs use kernel services.

```mermaid
flowchart TD
 U[Engineer] --> T[Terminal]
 T --> S[Bash shell]
 S --> P[Command or builtin]
 P --> K[Kernel interfaces]
 K --> F[Files and devices]
```

A builtin such as cd changes the shell itself. An external program normally runs in another process; changing that child's directory cannot change its parent's directory.

## 2. Your first safe workspace

Run the following in Bash, one line at a time. Stop if any command fails.

```bash
work=$(mktemp -d)
cd "$work" || exit 1
pwd
mkdir -p logs src
printf '%s\n' 'INFO boot' 'ERROR timeout' > 'logs/board A.log'
printf '%s\n' 'INFO boot' 'ERROR timeout' 'ERROR checksum' > 'logs/board B.log'
ls -l logs
cat 'logs/board A.log'
```

| Expression | Explanation |
|---|---|
| mktemp -d | Creates a fresh temporary directory and prints its path |
| work=$(...) | Captures command output in a shell variable |
| "$work" | Expands the variable as a single argument |
| cd | Changes the working directory |
| || exit 1 | Stops this shell on failed navigation; use a dedicated lab shell |
| mkdir -p | Creates missing parent directories |
| printf '%s\n' | Writes each supplied string followed by a newline |
| > | Creates or truncates the destination file |
| ls -l | Lists directory entries with metadata |
| cat | Prints file contents |

Expected: two log files exist, each with a space in its name. The first contains INFO boot and ERROR timeout. Temporary paths, ownership and timestamps vary. Keep this shell open for the following labs. Do not use sudo.

## 3. Filesystem hierarchy: a map before navigation

![Linux filesystem hierarchy](../Images/Part_01/ch02_beginner_filesystem_tree.svg)

*Locate common directories and understand the root of the tree.*


Linux exposes a tree rooted at /. A mounted filesystem can appear inside this tree. A path is a name used to locate an object, not necessarily the object itself.

| Directory | Typical purpose |
|---|---|
| / | Root of the visible filesystem tree |
| /home | Ordinary user home directories |
| /etc | System configuration |
| /usr | Programs, libraries and shared resources |
| /var | Variable data such as logs |
| /tmp | Temporary data |
| /boot | Boot-related files where applicable |
| /dev | Device nodes and other device interfaces |
| /proc | Process and kernel information |
| /sys | Kernel device model and attributes |
| /mnt | Conventional temporary mount location |

Modern Ubuntu may merge /bin and /lib into /usr via symlinks. Embedded images may omit directories or use different mount arrangements.

```mermaid
flowchart TD
 R["/"] --> H[home]
 R --> E[etc]
 R --> U[usr]
 R --> V[var]
 R --> P[proc]
 R --> S[sys]
 R --> D[dev]
 V --> L[log]
```

Try pwd, ls -la, cd logs, pwd, cd .. and pwd. An absolute path begins with /; a relative path is interpreted from the current working directory. A dot means the current directory; two dots refer to its parent subject to path resolution. Bash tilde expansion refers to a home directory in applicable contexts. Quoted tilde does not expand.

**Check:** From the lab root, logs/board A.log is relative. From inside logs, board A.log is relative. Quote both names when passing them as arguments.

## 4. Files, inodes and links

![Hard links and symbolic links](../Images/Part_01/ch02_beginner_links.svg)

*Two hard links name the same inode; a symlink stores a pathname.*


An inode represents filesystem object metadata and its data mapping; a directory entry associates a name with an object. A hard link is another name for the same inode on the same filesystem. A symbolic link is a separate object containing a pathname.

```bash
printf '%s\n' 'calibration=42' > original.txt
ln original.txt hard.txt
ln -s original.txt soft.txt
ls -li original.txt hard.txt soft.txt
printf '%s\n' 'calibration=43' > hard.txt
cat original.txt soft.txt
rm -- original.txt
cat hard.txt
test -L soft.txt && ! test -e soft.txt && printf '%s\n' 'dangling symlink'
```

Expected: original.txt and hard.txt share an inode number in this directory. Both names initially expose the same data; editing hard.txt changes original.txt. Removing original.txt leaves hard.txt usable, but soft.txt becomes dangling. Inode numbers are not globally unique across filesystems.

```mermaid
flowchart LR
 A[original.txt] --> I[Inode and data]
 B[hard.txt] --> I
 C[soft.txt] --> A
```

Deleting a name does not necessarily release storage immediately: other hard links or open file references may retain the object. Do not remove real system logs to demonstrate this.

## 5. What Bash does before a command runs

![Quoting and argument boundaries](../Images/Part_01/ch02_beginner_quoting.svg)

*See how quotes preserve a filename containing spaces.*


Bash parses syntax and performs applicable expansions before launching a command. Unquoted parameter expansion can undergo word splitting and pathname expansion. Quotes protect argument boundaries; they are not normally passed as literal quote characters.

```bash
name='logs/board A.log'
printf '<%s>\n' "$name"
printf '<%s>\n' $name
printf '<%s>\n' logs/*.log
printf '<%s>\n' 'logs/*.log'
```

Predict: the first prints one argument, the second two under ordinary default IFS, the third two matching filenames as separate arguments, the fourth the literal pattern. The intentionally unquoted example is for observation only.

Double quotes allow parameter expansion while preserving boundaries; single quotes preserve literal content. Do not use ls output or a whitespace-delimited list to iterate arbitrary filenames. For GNU find, use -print0 with a NUL-aware consumer such as Bash read -r -d '' or xargs -0.

```bash
find logs -type f -name '*.log' -print0 |
while IFS= read -r -d '' file; do
    printf 'file=<%s>\n' "$file"
done
```

The quoted pattern is interpreted by find, not prematurely expanded by Bash. The loop safely consumes spaces and newlines in filenames. Its human-readable display is not an unambiguous machine-readable format when names contain newlines.

## 6. Input, output and errors

![Standard input, output and error](../Images/Part_01/ch02_beginner_descriptors.svg)

*Identify the three conventional descriptors and their independent destinations.*

![Redirection order changes destinations](../Images/Part_01/ch02_beginner_redirection.svg)

*Redirections are evaluated left to right.*


Processes commonly start with descriptor 0 (standard input), 1 (standard output), and 2 (standard error). Descriptors are process-local handles. Redirection is applied by the shell before the command executes.

```bash
bash -c 'printf "normal\n"; printf "problem\n" >&2' >out.txt 2>err.txt
cat out.txt err.txt
bash -c 'printf "normal\n"; printf "problem\n" >&2' >both.txt 2>&1
cat both.txt
```

In the first command the two streams go to separate files; in the second, both go to both.txt. The shell processes redirections left to right. With 2>&1 >out.txt, descriptor 2 first duplicates the original descriptor 1, then descriptor 1 changes; stderr is not redirected to out.txt. A pipe normally connects stdout of its left command to stdin of its right command, not stderr.

```mermaid
flowchart LR
 A[Process A stdout] --> P[Kernel pipe buffer]
 P --> B[Process B stdin]
 A --> E[stderr separate]
```

A pipe can block when empty or full; low CPU utilization does not rule out waiting. EOF occurs when all write-end references are closed.

## 7. Search and summarize: a progressive diagnostic workflow

![Pipeline: recurring build errors](../Images/Part_01/ch02_beginner_pipeline.svg)

*Trace log selection, sorting and counting using the tutorial fixture.*


```bash
grep -n 'ERROR' 'logs/board A.log'
find logs -type f -name '*.log'
grep -h '^ERROR ' logs/*.log | sort | uniq -c
```

grep -n reports matching line numbers; -h suppresses filename prefixes; ^ anchors at the start of a line. sort groups identical lines and uniq -c counts adjacent identical lines. Expected counts: checksum once, timeout twice. Whitespace padding may vary.

Next extract only the message category:

```bash
grep -h '^ERROR ' logs/*.log | awk '{print $2}' | sort | uniq -c
sed -n '1,2p' 'logs/board B.log'
```

awk splits these simple records into fields; $2 selects the second field. sed -n disables default printing, and 1,2p prints the selected line range. These are teaching fixtures, not a general structured-log parser.

### Exit status matters

```bash
grep -q 'NO_SUCH_RECORD' 'logs/board A.log'
printf 'grep status=%s\n' "$?"
false | true
printf 'default pipeline status=%s\n' "$?"
(
    set -o pipefail
    false | true
    printf 'pipefail status=%s\n' "$?"
)
```

Expected: 1, 0, 1 respectively under default pipeline settings. grep status 0 means match, 1 no match, and normally 2 for an error. With -q, GNU grep can report success after a match despite an error, so do not use it as a comprehensive read-integrity check. pipefail exposes a failing stage, but expected no-match statuses still require handling. The subshell keeps pipefail local.

## 8. From command to kernel: the advanced bridge

A path lookup uses the VFS, mount context, directory entries and filesystem-specific operations; an open operation returns a file descriptor on success. Reads and writes may use cache or device-specific implementations rather than directly accessing storage each time.

```mermaid
flowchart TD
 A[User program] --> B[open read write]
 B --> V[VFS]
 V --> F[Filesystem or device operations]
 F --> C[Cache or backing resource]
```

The professional chapter identifies Linux 6.12 source paths in fs/namei.c, fs/open.c, fs/read_write.c and fs/pipe.c. Study those after understanding the observable behavior. No kernel instrumentation is claimed by this guide.

## 9. Observe a running Linux system without changing it

```bash
uname -srmo
cat /etc/os-release
head -n 5 /proc/meminfo
cat /proc/self/status | head -n 5
ls /sys/class
ls -l /dev/null
command -v grep find awk sed
man grep
```

/proc/self refers to the process accessing that path (cat here), not necessarily the interactive shell. /sys represents kernel objects and attributes; /dev includes device nodes. Some attributes are writable and may change hardware or kernel state; this exercise only reads. man may be absent on minimal images; q exits the typical pager. Check actual target utility help rather than assuming GNU options.

## 10. Integrated P01 preparation lab

Download [beginner_lab.sh](../Chapter_02_work/beginner_lab.sh) and run bash beginner_lab.sh on the host. It creates a private temporary directory, handles filenames containing spaces and a newline, compares the error summary with an expected fixture, demonstrates hard and symbolic links, and removes only its own generated workspace. The companion is not a replacement for the original integrated lab or P01 acceptance.

Expected final output: PASS: 3 filenames, error counts, links and pipeline status. This is an expected result, not a measured run in this publication. See the validation note.

## 11. Debugging scenarios

| Symptom | Investigate | Correction |
|---|---|---|
| No such file | pwd, ls -lb | Fix path and quoting |
| Search returns no output | grep exit status | Distinguish no match from error |
| Command sees too many arguments | printf argument boundaries | Quote variable expansion |
| Log suddenly empty | Redirection history | Avoid truncating the input with > |
| Pipeline succeeds despite error | Individual status or pipefail | Check expected statuses explicitly |
| Deleted file still occupies space | Open references and link count | Identify owner; coordinate safe closure |
| Target command rejects option | Utility version and help | Use supported syntax |
| Slow pipeline | Input size, I/O and blocked stages | Measure before optimizing |

Never run broad deletion, recursive permission changes or write to procfs/sysfs as a beginner troubleshooting shortcut.

## 12. Exercises with explained solutions

1. Locate only C files below src. Solution: find src -type f -name '*.c'; quote the pattern for find.
2. Read a filename with spaces stored in name. Solution: cat -- "$name"; -- ends GNU cat option parsing and quotes preserve the argument.
3. Append a diagnostic record. Solution: printf '%s\n' 'INFO ready' >> 'logs/board A.log'; >> appends rather than truncates.
4. Capture stdout and stderr in one file. Solution: command >capture.txt 2>&1; order matters.
5. Count timeout messages. Solution: grep -h '^ERROR timeout$' logs/*.log | wc -l; the anchored pattern selects the exact fixture lines.
6. Explain why removing original.txt did not remove hard.txt. Both named the same inode; another directory entry remains.
7. Identify an actual read failure versus no match. Use grep without -q, inspect status and stderr; 1 means no match, 2 normally means error.
8. Explain why /proc/meminfo changes without editing a disk file. It is kernel-provided information, not ordinary persistent file data.
9. Adapt an inventory to a name containing newline. Use NUL-delimited records; a line-oriented inventory is ambiguous.
10. Explain every stage of the diagnostic summary: find locates, grep selects, sort groups, uniq counts. Preserve file boundaries and propagate genuine read failures.

## 13. Glossary and completion gate

| Term | Meaning |
|---|---|
| Shell | Command-language interpreter |
| Builtin | Command implemented by the shell |
| PATH | Search list for executable commands |
| CWD | Current working directory |
| Inode | Filesystem object metadata and data mapping |
| VFS | Common kernel filesystem interface |
| Mount | Association of filesystem with visible tree |
| FD | File descriptor |
| Pipe | Kernel byte-stream IPC mechanism |
| Glob | Shell pathname pattern |
| Exit status | Command completion status |
| FHS | Filesystem Hierarchy Standard |

Before Chapter 03, independently locate and summarize logs, preserve whitespace-containing filenames, explain all pipeline stages, predict redirection results and distinguish read failures from no matches. Retain actual output. Repeat the original professional chapter's seven labs and assessment as applicable. Do not infer target validation or project acceptance from completing this tutorial.
