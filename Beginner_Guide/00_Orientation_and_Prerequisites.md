# Phase 00 — Beginner orientation and prerequisite bridge

This is supplementary material for the Professional Embedded Linux Engineering curriculum V2.0. It does not replace or renumber any of the 44 chapters, alter the nine projects, or increase the 340 allocated core hours. The source curriculum assumes an experienced embedded C engineer; this bridge helps a less experienced reader acquire the entry skills. Suggested additional study: 20–35 hours, depending on experience; this is an editorial estimate, not measured learner performance.

## 1. How to study

Read the explanation before running commands. Predict the output, execute the example, compare the result and explain any discrepancy. Change one parameter at a time. Keep a notebook recording commands, tool versions, observed output and unresolved questions. Do not confuse an illustrative output with a measured result.

| Learner | Starting point |
|---|---|
| No programming background | Complete all bridge exercises and a separate introductory C course if necessary |
| C programmer new to Linux | Sections 2–4, 7–9 |
| Bare-metal or RTOS developer | Sections 2–3, 5–9 |
| Experienced Linux application developer | Diagnostic readiness check, then Chapter 01 |

## 2. Computer, operating system and shell

A processor executes machine instructions; memory holds working data; storage holds data across power cycles. The operating system manages resources and provides abstractions. Linux is the kernel; a distribution combines it with libraries, utilities and packaging. A terminal displays text; a shell interprets commands. An application is not the kernel.

Example: a gateway reads a sensor, logs measurements and communicates with another ECU. On bare metal the firmware owns the hardware directly. On Linux the application generally requests services through kernel interfaces, while device drivers manage hardware. Timing guarantees depend on the entire design, not on the operating system name alone.

```mermaid
flowchart TD
 A[Application] --> B[Library and system call interface]
 B --> C[Linux kernel]
 C --> D[Device drivers]
 D --> E[Hardware]
```

The core text uses Ubuntu 24.04 LTS, C11 user-space examples, Linux 6.12 LTS kernel references and AArch64/QEMU virt as the target. A host may use a different kernel version. Record the exact versions during Chapter 05; do not assume the host and target toolchains are interchangeable.

On a phone, read Markdown and inspect examples; execute the labs later on a Linux host or authorized Linux VM. Do not treat Android's environment as the required Ubuntu host.

## 3. First terminal exercise

Use an ordinary user account and a new workspace. Do not run unfamiliar commands with sudo.

```sh
mkdir -p "$HOME/embedded-linux-bridge"
cd "$HOME/embedded-linux-bridge"
pwd
printf '%s\n' 'first measurement' > sample.txt
cat sample.txt
wc -l sample.txt
ls -l sample.txt
```

| Command | Meaning |
|---|---|
| mkdir -p | Create directories, including missing parents |
| cd | Change the current shell's working directory |
| pwd | Print the current directory |
| printf | Write formatted text; the format explicitly includes a newline |
| > | Shell redirection: creates or truncates the destination |
| cat | Read the file and write its contents to standard output |
| wc -l | Count newline characters |
| ls -l | Inspect file metadata |

Expected: sample.txt contains one line and wc reports one newline. The path and metadata vary. If cd fails, stop; do not continue commands in an unexpected directory. To explore quoting, create a file named 'sensor log.txt' and read it with quotes around the filename. Unquoted spaces split arguments.

**Check:** Why is redirecting into an existing file dangerous? Answer: > truncates it before the command writes; choose a new filename or preserve the original.

## 4. First C program

Save as hello.c in the bridge workspace.

```c
#include <stdio.h>

int main(void)
{
    int temperature = 25;
    if (printf("Temperature: %d C\n", temperature) < 0) {
        return 1;
    }
    return 0;
}
```

Line-by-line: stdio.h declares printf. main is the hosted program entry point. The local int represents a sample value. %d formats an int as decimal. The if detects a negative printf return (output failure). Returning 1 signals failure; returning 0 signals success. Buffered output can fail later; more robust output handling is introduced in the core.

```sh
gcc -std=c11 -Wall -Wextra -Wpedantic -Werror hello.c -o hello
./hello
printf 'status=%s\n' "$?"
```

Expected on a functioning host: Temperature: 25 C followed by status=0. The compiler flag -std selects the language mode; -Wall/-Wextra/-Wpedantic enable warning classes; -Werror treats warnings as errors; -o selects the output file. ./ specifies a file in the current directory rather than searching PATH.

If gcc is unavailable, follow Chapter 05's setup steps. If the executable is for another architecture, it may fail with an executable-format error. Use file hello to inspect it.

## 5. C memory essentials

An object stores a value; a pointer stores an address of an object of an appropriate type (or a null pointer). A pointer is not the object. An array has a fixed number of elements in this example.

```c
#include <stdio.h>
#include <stddef.h>

int main(void)
{
    int samples[] = {10, 20, 30};
    size_t count = sizeof samples / sizeof samples[0];
    int *p = &samples[1];
    *p = 42;
    for (size_t i = 0; i < count; ++i) {
        printf("%d\n", samples[i]);
    }
    return 0;
}
```

Trace: initial array [10,20,30]; p refers to element index 1; assignment through p changes that element; the loop visits indexes 0,1,2. Expected output: 10, 42, 30 on separate lines. sizeof samples measures the array here, not its pointer. Passing an array as a function parameter changes this calculation's applicability. Do not dereference null pointers or access samples[count]; the latter is outside the array. Learn automatic, static and allocated storage lifetimes; never use an object's address after its lifetime ends.

Practice: write a function taking a pointer and explicit length; find the largest element, reject a null pointer or zero length, and test one-element and all-negative arrays. Use the existing curriculum for deeper memory and debugging work.

## 6. Embedded hardware concepts

| Term | Mental model | Important qualification |
|---|---|---|
| GPIO | Digital input or output pin | Electrical levels and pin multiplexing matter |
| UART | Serial communication using agreed framing | Both endpoints must agree on parameters |
| I2C | Shared addressed serial bus | Pull-ups and bus timing matter |
| SPI | Clocked serial transfers with device selection | Clock mode and chip-select behavior matter |
| Interrupt | Hardware/software event requesting CPU attention | Handler restrictions depend on execution context |
| DMA | Device/controller transfers data without CPU copying every byte | Ownership, mappings and cache ordering still matter |
| Timer | Hardware or software time-based event | Delay is not automatically a deadline guarantee |
| RTOS | OS designed around real-time requirements | Schedulability must still be established |

Example: a UART receive event may trigger an interrupt, which records incoming data and defers longer processing. A consumer must not read a buffer while another actor is modifying it without a valid synchronization/ownership protocol. Never assume volatile provides mutual exclusion.

## 7. Concurrency and isolation

A program is stored instructions; a process is a running instance with resources and an address space. Threads within a process generally share that address space. Concurrent operations can interleave even on one CPU. Parallel operations may run on multiple CPUs.

A race example: two threads both read a shared counter value 10, compute 11 and store 11. The intended result was 12. In C, unsynchronized conflicting non-atomic accesses in threads can be undefined behavior; this numerical example is a conceptual interleaving, not a guaranteed execution. Use mutexes or suitable atomic operations and establish ownership.

## 8. Git and engineering evidence

A working tree holds editable files; staging selects changes; a commit records a snapshot; a branch identifies a line of history. GitHub hosts repositories but is not Git itself.

```sh
mkdir -p "$HOME/embedded-linux-bridge/git-demo"
cd "$HOME/embedded-linux-bridge/git-demo"
git init
git status
printf '%s\n' '# Lab notes' > README.md
git add README.md
git diff --cached
git commit -m "Add lab notes"
git log --oneline
```

If Git requests an identity, configure an appropriate name and email for this lab repository. Review staged content before committing; do not commit credentials, personal records or generated binaries. A local commit is not a remote push.

Evidence checklist: command, version, configuration, input, actual output, exit status, expected behavior, discrepancy, and test limitations.

## 9. Readiness assessment with answers

1. What distinguishes a kernel from a distribution? Kernel manages system resources; a distribution packages it with user-space software.
2. What does an absolute path begin with on Linux? A slash.
3. Why quote a filename containing spaces? To keep it as one shell argument.
4. What does gcc -o do? Select output filename.
5. What does an exit status of zero conventionally indicate? Success.
6. Does an array with three elements permit index 3? No.
7. Does volatile make a counter atomic? No.
8. Why must DMA buffer lifetime extend until confirmed completion or quiescence? A device may still access the memory.
9. Does a successful cross-build prove target execution? No.
10. Does committing a file publish it to GitHub? No; publication requires a remote operation.

Practical exit criteria: independently create and inspect a workspace; compile and run a small C program with strict warnings; explain pointer lifetime and array bounds; inspect a Git diff; describe an interrupt and DMA at a conceptual level; distinguish build evidence from runtime evidence. If any criterion is unmet, repeat that section or take a dedicated introductory course.

## 10. Transition to the core curriculum

Chapter 01 builds the Linux execution-model mental picture; Chapters 02–10 develop shell, administration and engineering workflows. Continue in the curriculum order through system programming, boot integration and kernel fundamentals. The bridge is not a substitute for the core labs or the separate automotive specialization.

Validation status: examples and expected outputs are instructional drafts, not execution evidence. No host or target test is claimed for this guide.
