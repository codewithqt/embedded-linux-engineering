# Chapter 01 — Beginner-to-advanced guided tutorial

Read this before and alongside the [original professional chapter](Chapter_01.md). It supplements rather than replaces its 18 sections. The original four-hour allocation and curriculum objective remain unchanged; repeat these exercises at your own pace. Prerequisite C and shell instruction is in the [orientation guide](../Beginner_Guide/00_Orientation_and_Prerequisites.md).

## 1. Start with a problem, not an operating system

Imagine a temperature-monitoring controller. Every 100 ms it obtains a measurement, updates a warning and occasionally reports data. A single C superloop may be sufficient. Now add Ethernet, persistent diagnostic logs, several concurrent clients, authenticated software updates and a user interface. Who schedules these jobs? Who manages memory, protects one program from another, implements network protocols and handles storage failures?

An OS provides reusable mechanisms for managing those responsibilities. It does not remove the need to design deadlines, bound queues, validate input or recover from faults.

**Think first:** A file upload stalls for 500 ms. Should that delay an independently required 10 ms control action? No. Separate the responsibilities and analyze the shared resources. The durations here are illustrative requirements, not measured ECU behavior.

## 2. Hardware, firmware, operating system and applications

A CPU executes instructions. RAM stores working data. Persistent storage retains images and records. Peripheral controllers communicate with devices. A microcontroller typically combines CPU, memory and peripherals; a Linux-capable SoC often includes application processors and controllers with external RAM. The distinction is not absolute.

An application implements product behavior. A kernel manages CPU execution, memory, files and devices, enforcing privilege and access rules. A device driver translates a subsystem's requests into device-specific operations. A library supplies reusable functions. A distribution assembles a kernel and user-space software with configuration and a maintenance strategy.

```mermaid
flowchart TD
 A[Gateway application] --> B[User-space libraries]
 B --> C[Controlled system call interface]
 C --> D[Linux kernel and subsystems]
 D --> E[Device driver]
 E --> F[Peripheral hardware]
```

Read the diagram from top to bottom as one possible I/O request. Not every library call enters the kernel, and a request may be completed without touching hardware, for example by reading cached data.

## 3. Three execution models through one example

![Bare metal, RTOS and Linux](../Images/Part_01/ch01_beginner_execution_models.svg)

*Compare responsibility for scheduling, services and timing.*


### Bare metal: the program organizes the work

```c
/* Conceptual pseudocode; not an executable hardware example. */
for (;;) {
    sample_if_due();
    update_warning();
    communicate();
}
```

A loop repeatedly calls functions in order. If communicate blocks for 500 ms, later loop iterations are delayed. Interrupts and nonblocking state machines can improve the design, but engineers must establish the timing bounds themselves.

### RTOS: tasks and explicit scheduling

A control task can have higher priority than a communication task. If the latter is runnable, the scheduler may preempt it to run the control task. The control task may still be delayed by interrupt masking, locks, resource contention or its own execution. A typical MCU RTOS shares an address space, although protection-enabled configurations exist.

### Linux: processes and kernel-managed services

The gateway, logging service and update agent may run as separate processes. A thread waiting for network input can sleep; another runnable thread can execute. Linux provides memory protection and broad system services, but general-purpose Linux does not guarantee every deadline.

| Question | Bare metal | Typical MCU RTOS | ARM64 Linux |
|---|---|---|---|
| Who schedules work? | Application | RTOS | Kernel |
| Typical organization | Loop and ISRs | Tasks and ISRs | Processes and threads |
| Memory isolation | Design dependent | Configuration dependent | MMU-backed process address spaces |
| Network/storage services | Added as needed | Middleware dependent | Rich subsystems |
| Hard timing guarantee? | Must establish | Must establish | Must establish |

**Exercise:** Pick one architecture for a simple battery-powered LED controller and one for an Ethernet diagnostic gateway. Explain resource, timing and maintenance trade-offs rather than choosing by popularity.

## 4. Program, process and thread: a mental model

![Program, process and threads](../Images/Part_01/ch01_beginner_process_threads.svg)

*Threads share their process address space; different processes normally have separate address spaces.*


A program is a stored set of instructions. A process is a running instance with resources and a virtual address space. A thread is an execution context; threads in a process normally share its memory.

Think of a program as a recipe, a process as a kitchen preparing that recipe, and threads as workers in that kitchen. Workers sharing a counter must coordinate. The analogy does not describe the actual memory translation or scheduler.

```mermaid
flowchart TD
 P[Executable program] --> A[Process A]
 P --> B[Process B]
 A --> A1[Thread A1]
 A --> A2[Thread A2]
 B --> B1[Thread B1]
```

Process A and B normally have distinct address spaces. Shared mappings can be deliberately created. An address printed in A is not necessarily a physical address and does not identify the same object in B even when the numerical address matches.

## 5. First observation lab — identify the OS layers

Run as an ordinary user on a Linux host. No sudo or system configuration changes are needed.

```sh
uname -srm
cat /etc/os-release
ps -p 1 -o pid,comm,args
ps -p $$ -o pid,ppid,comm
head -n 8 /proc/$$/maps
```

| Expression | Explanation | What to inspect |
|---|---|---|
| uname -srm | Kernel name, release, machine architecture | Linux and architecture such as x86_64 or aarch64 |
| cat /etc/os-release | Read the user-space OS identity file | Distribution name/version |
| ps -p 1 | Select process ID 1 | Init process in the current PID namespace |
| -o pid,comm,args | Select displayed columns | Identity, command name, arguments |
| $$ | Shell expands its own process identifier | Compare shell and parent PID |
| head -n 8 | Print first eight lines | Virtual mappings exposed by procfs |

Do not expect a fixed PID, exact address or identical init process. Containers can expose their own distribution identity and PID namespace while sharing a host kernel. A minimal embedded rootfs may have different command options.

If a command is missing, record it and consult the host setup chapter. If procfs is absent, record that limitation. Do not change the target just to force matching output.

## 6. Minimal runnable C example

Save as process_identity.c. This is the professional chapter's example, with an expanded walkthrough below.

```c
#define _POSIX_C_SOURCE 200809L
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

int main(void)
{
    const pid_t pid = getpid();
    const pid_t parent = getppid();
    int local_value = 42;

    if (printf("PID=%jd PPID=%jd local=%p value=%d\n",
               (intmax_t)pid, (intmax_t)parent,
               (void *)&local_value, local_value) < 0) {
        return EXIT_FAILURE;
    }
    if (fflush(stdout) == EOF) {
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
}
```

### Read every statement

| Statement | Why it exists |
|---|---|
| _POSIX_C_SOURCE | Request POSIX declarations before including headers |
| inttypes.h | Provides intmax_t and integer-format facilities |
| stdio.h | Declares printf, fflush and stdout |
| stdlib.h | Defines portable termination status macros |
| unistd.h | Declares POSIX process identity APIs |
| int main(void) | Hosted C entry point with no argument parameters |
| const pid_t pid | Store the process ID without subsequent reassignment |
| getpid() | Obtain current process identity |
| getppid() | Obtain parent identity, which may change if parent exits |
| int local_value = 42 | Create an automatic object for observation |
| printf | Format the identity, address and value |
| (intmax_t) | Match the %jd format without assuming pid_t equals int |
| (void *)&local_value | Match the %p format's pointer argument |
| < 0 | Detect a negative printf error result |
| fflush(stdout) | Detect errors when flushing buffered output |
| EXIT_FAILURE | Indicate failed execution |
| EXIT_SUCCESS | Indicate successful execution |

```sh
gcc -std=c11 -Wall -Wextra -Wpedantic -Werror -O2 process_identity.c -o process_identity
./process_identity
./process_identity
```

gcc compiles and links a host-native executable. The dialect flag selects C11; warning flags detect questionable constructs; -Werror rejects warnings; -O2 enables optimization; -o selects the output filename. The shell starts the executable twice.

Illustrative output:
```text
PID=2401 PPID=2310 local=0x7ffd12345678 value=42
PID=2402 PPID=2310 local=0x7ffcfedcba98 value=42
```

Trace: shell starts process; C runtime calls main; identity functions obtain IDs; local object initialized; output formatted and flushed; process terminates; resources are reclaimed. The two runs do not establish isolation by themselves. PIDs can be reused; ASLR can affect virtual addresses.

**Experiment:** Change 42 to 100, recompile and predict the changed field. If compilation fails, do not execute an old binary and mistake it for the new program.

## 7. User mode and kernel mode

![User mode and kernel mode](../Images/Part_01/ch01_beginner_user_kernel.svg)

*A system call transfers control into the kernel and returns to user mode.*


Applications ordinarily execute with restricted hardware privilege. On the AArch64 baseline this is EL0; Linux commonly executes at EL1 (configuration-dependent virtualization arrangements exist). A system call provides a controlled way to request kernel services.

```mermaid
sequenceDiagram
 participant A as Application thread
 participant K as Kernel
 A->>K: Request kernel service
 K->>K: Validate and perform operation
 K-->>A: Return result
```

The same thread may return immediately. If it must wait, the scheduler can run another thread. A privilege transition is not automatically a scheduling context switch.

Advanced bridge: on native AArch64 Linux, the syscall number is in x8, arguments in x0 through x5, and svc #0 triggers a synchronous exception. Raw return value is in x0. A C library wrapper may translate kernel errors into an API return and errno. The full original chapter introduces Linux 6.12 entry and scheduler source paths; detailed investigation comes later.

## 8. From power-on to application

![Power-on to application](../Images/Part_01/ch01_beginner_boot_flow.svg)

*Follow firmware, bootloader, kernel, root filesystem, init and application startup.*


```mermaid
flowchart TD
 A[Power on and boot firmware] --> B[Bootloader]
 B --> C[Kernel initialization]
 C --> D[Root filesystem available]
 D --> E[Init and service manager]
 E --> F[Gateway services]
```

Boot ROM starts platform-specific firmware; a bootloader such as U-Boot loads and hands off to the kernel. Linux initializes memory, scheduling and devices. The root filesystem supplies executables, libraries and configuration; init starts services. Actual boot chains can include an initramfs, firmware stages and alternate boot mechanisms.

BSP means board support package: board-specific integration across boot, kernel configuration, device descriptions and related artifacts, not a single mandatory runtime binary. Buildroot produces embedded system artifacts on the development host; it is not a target service. QEMU helps validate a virtual platform but does not qualify real-board electrical or timing behavior.

## 9. Guided automotive gateway design

![Automotive gateway domains](../Images/Part_01/ch01_beginner_gateway_split.svg)

*Separate diagnostic services from deadline-critical control and evaluate their interface.*


Assume three illustrative requirements: receive Ethernet diagnostics, generate a periodic deadline-critical output, and orchestrate software updates.

| Function | Candidate location | Why | Evidence required |
|---|---|---|---|
| Ethernet diagnostics | Linux user process | Network stack and service tooling | Burst traffic, parser robustness, recovery |
| Deadline-critical output | Independent real-time controller or qualified partition | Analyze bounded execution and interference | Worst-case latency, blocking, fault containment |
| Update orchestration | Linux service plus recovery mechanism | Storage and network support | Interrupted update and rollback tests |

```mermaid
flowchart LR
 N[Vehicle Ethernet] --> L[Linux diagnostics and update services]
 L <-->|Validated messages and freshness rules| R[Real-time controller]
 R --> O[Deadline-critical output]
```

If Linux stops responding, specify whether stale commands are rejected, what independent function continues, how communication is supervised and how recovery is authorized. Shared clocks, power, buses and memory may defeat assumed independence. No OS choice by itself establishes functional safety.

## 10. Troubleshooting worked scenarios

| Symptom | First observation | Reasoning |
|---|---|---|
| uname and os-release differ | Inspect both | Kernel identity and distribution are different layers |
| Program says command not found | Check current directory and ./ prefix | Shell PATH is not necessarily the current directory |
| Executable format error | Inspect with file | Host may not support the executable architecture |
| Application missing after boot | Check rootfs, loader, library and init configuration | Successful kernel boot does not establish user-space readiness |
| Gateway stops during burst traffic | Collect queue depth, CPU and latency evidence | Average utilization cannot bound burst response |
| One process crashes | Inspect exit status and logs | Isolation helps but shared resources can propagate failure |

## 11. Knowledge checks and worked answers

1. Why not implement all gateway services in a superloop? Blocking and shared failure domains complicate timing and maintenance; more capable architectures can offer reusable services and isolation.
2. Is a Linux distribution just the kernel? No, it includes user-space software and configuration.
3. Does a library call always use a syscall? No, many functions perform purely user-space work.
4. Does every syscall switch threads? No, the same thread can continue.
5. Do equal virtual addresses in different processes prove sharing? No, mappings can refer to different physical memory.
6. What is the difference between a driver and an application? Driver handles device integration; application implements product behavior.
7. Can an RTOS guarantee timing merely by using priorities? No, execution time, blocking, interruptions and resource interference must be analyzed.
8. What can QEMU establish? Behavior for the modeled configuration, not physical-board qualification.
9. Why inspect rootfs after a successful kernel boot? The application and its dependencies may not be present or startable.
10. Why separate safety-related requirements from general diagnostic functionality? Assurance and timing obligations differ and require system-level evidence.

## 12. Glossary

| Term | Meaning |
|---|---|
| SoC | System on chip |
| MMU | Hardware for address translation and access protection |
| MPU | Region-based memory protection mechanism |
| PID | Process identifier |
| PPID | Parent process identifier |
| Syscall | Controlled request to the kernel |
| BSP | Board-specific software integration package |
| Rootfs | Root filesystem used by user space |
| Init | Initial user-space process/service startup role |
| ASLR | Address-space layout randomization |
| Middleware | Reusable software services between application and lower layers |
| Mixed criticality | Coexisting functions with different timing or assurance requirements |

## 13. Completion gate

Complete the original chapter's mandatory gateway allocation exercise and all three original labs. Explain the five learning objectives without notes. Draw the software stack and failure boundaries. Retain actual host output and identify what remains untested. Proceed to Chapter 02 only when you can explain why Linux is chosen, not merely list its features.

References and deeper technical content: original Chapter 01, including Linux 6.12 documentation and upstream source navigation. The new explanations, analogies and scenarios are instructional additions; illustrative values are not measurements. New walkthrough and Mermaid rendering have not been independently execution-tested in this publication.
