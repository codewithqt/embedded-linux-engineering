# Chapter 01 — Linux in Embedded and Automotive Systems

**Professional Embedded Linux Engineering | Part 01 — Linux Fundamentals and Development Environment**  
**Curriculum:** V2.0 | **Estimated learning time:** 4 hours (no project hours)  
**Prerequisites:** Entry profile | **Project mapping:** No direct project mapping  
**Status:** Ready for Review; not yet approved.

## 1. Chapter introduction

Consider a vehicle gateway that receives CAN messages, exchanges data with an Ethernet network, provides diagnostic services, records faults and supports software updates. On a traditional microcontroller, you might implement the functionality using an RTOS, statically allocated buffers, interrupt-driven peripherals and periodic tasks. On a more capable SoC, Linux offers a different execution model: independently managed processes, virtual address spaces, a common device abstraction, networking and storage subsystems, and a rich development ecosystem.

Linux is not simply an RTOS with more APIs. Its architecture changes how engineers assign responsibilities, isolate failures, handle hardware, deploy applications and reason about timing. This chapter establishes that mental model before subsequent chapters introduce shell tools, system calls, bootloader configuration and kernel implementation.

The goal is not to choose Linux for every ECU. It is to understand when Linux is appropriate, when an RTOS or bare-metal firmware is a better fit, and when a product should combine them.

## 2. Learning objectives

The curriculum objective is **Explain the Linux execution model and select suitable OS architectures.** After completing this chapter, you should be able to:

- Compare bare-metal, RTOS and Linux execution and isolation models.
- Distinguish a Linux kernel from a complete distribution and a board support package (BSP).
- Trace a representative request across the user/kernel boundary.
- Explain the responsibilities of a SoC, bootloader, kernel, root filesystem and middleware.
- Identify mixed-criticality boundaries and justify an OS allocation for a gateway.

Suggested study allocation (within the four-hour budget): 60 minutes architecture and comparison, 60 minutes execution and platform layers, 45 minutes observation lab, 45 minutes gateway design exercise, 30 minutes review and assessment.

## 3. Prerequisites and conceptual foundation

The entry profile assumes experienced embedded C development, interrupts, DMA, peripheral buses, basic Linux command-line familiarity and RTOS experience. No prior Linux kernel or POSIX system-programming expertise is required.

A **processor** executes instructions; a **SoC (system on chip)** integrates processors and other hardware such as memory controllers and peripheral controllers. An **operating system** manages execution and resources while offering abstractions to software. A **kernel** is the privileged core of an OS. A **scheduler** chooses which runnable execution context gets CPU time. A **process** is a running program instance with managed resources and an address space; a **thread** is an execution context within a process that normally shares that address space with other threads.

A **memory management unit (MMU)** translates virtual addresses into physical addresses and enforces access permissions. A memory protection unit (MPU), commonly used on microcontrollers, can enforce region permissions without providing the same general virtual-memory translation model. Linux on the selected ARM64 baseline uses an MMU. Some Linux configurations on other architectures differ; those are outside this baseline.

### Technical baseline

| Component | Selected baseline |
|---|---|
| Development host | Ubuntu 24.04 LTS |
| Target kernel reference | Linux 6.12 LTS |
| Target CPU architecture | ARM64 / AArch64 |
| User-space C | C11 with POSIX and identified Linux extensions |
| Virtual target | QEMU |
| Embedded image build | Buildroot |
| Bootloader | U-Boot |

Specific tool and 6.12.y patch versions will be pinned during later lab setup. The host kernel does not need to match the target kernel.

## 4. Engineering motivation and problem statement

Imagine a gateway originally designed to forward a few CAN signals. Requirements evolve: multiple Ethernet connections, diagnostic sessions, persistent logs, a remote update agent, configurable routing and service health monitoring. Implementing every protocol and resource-management mechanism in one firmware image increases integration and maintenance work.

A monolithic application also creates a shared failure domain. If a parser corrupts memory, unrelated functions may become unreliable. An RTOS can provide scheduling, synchronization, and, depending on configuration, memory protection and isolated components. But richer OS services, process-level isolation, mature network stacks and separately deployable programs may be more economical on a Linux-capable SoC.

The trade-off is that Linux requires more RAM/storage, has a larger attack surface, a more complex boot chain and timing behavior affected by many interacting subsystems. For a tightly bounded actuator control loop, these costs may be unjustified. The architecture should follow the requirements, not the popularity of an OS.

## 5. Theoretical fundamentals

### 5.1 Bare-metal execution

A typical bare-metal application initializes hardware and executes a superloop. Interrupt handlers react to events; software explicitly manages scheduling, buffers and resource ownership. A cyclic executive can offer predictable timing when its workload is bounded. Bare-metal does not automatically imply deterministic behavior: long interrupt handlers, bus contention and unbounded polling can still violate timing requirements.

```c
/* Illustrative pseudocode — hardware-specific functions are not provided. */
int main(void)
{
    board_init();
    for (;;) {
        poll_inputs();
        run_control_step_if_due();
        service_communications();
    }
}
```

If `service_communications()` blocks, the next control step can be delayed. An engineer must establish execution bounds or restructure the work. There is no general-purpose process manager in this example.

### 5.2 RTOS execution

An RTOS provides tasks, scheduling, delays, synchronization and often queues. A common MCU design has a high-priority control task and lower-priority communication task. The scheduler can preempt lower-priority work when the control task becomes runnable, subject to interrupt masking, scheduler configuration and shared-resource blocking.

Many MCU RTOS deployments share a single address space; an erroneous pointer can corrupt another task. This is a common configuration, not a definition of RTOS: MPU-enabled and MMU-based RTOS designs can provide stronger isolation. An RTOS also does not prove deadlines are met. Worst-case execution time, blocking and scheduling analysis remain necessary.

### 5.3 Linux execution

Linux normally runs multiple user-space processes. Each process has its own virtual address space, although mappings can be deliberately shared. Threads within one process normally share memory and other resources. The kernel schedules runnable threads and manages memory, files, devices, networking and permissions.

A program can ask the kernel to open a file, receive network data or create another execution context. A blocked thread can sleep while another runnable thread uses the CPU. Applications do not need to implement the entire resource manager themselves.

| Property | Bare metal | Typical MCU RTOS | ARM64 Linux |
|---|---|---|---|
| Scheduling | Application-defined | RTOS tasks | Kernel-scheduled threads |
| Memory protection | Hardware/design dependent | Optional MPU/MMU isolation | MMU-backed process spaces |
| Services | Application-specific | RTOS and middleware dependent | Broad kernel and user-space ecosystem |
| Resource footprint | Often small | Often small to moderate | Usually larger |
| Timing | Depends on design | Often designed for bounded latency | General-purpose; RT configurations possible |
| Application replacement | Often firmware rebuild/update | Architecture dependent | Separate executables/services possible |
| Failure containment | Design dependent | Configuration dependent | Process isolation, not complete system isolation |

### 5.4 Kernel versus distribution

The Linux kernel alone does not provide a shell, package manager, diagnostic application or complete vehicle software platform. A **distribution** assembles the kernel with user-space software, libraries, configuration and a lifecycle/build strategy. Ubuntu is a general-purpose distribution. An embedded product may instead use a custom image generated by Buildroot, with only the required components.

Buildroot is a host-side build system that can produce the cross-toolchain, kernel, bootloader and root filesystem. It is not the target kernel and is not ordinarily a runtime service. Yocto/OpenEmbedded is a separate production-oriented distribution engineering approach covered in the automotive specialization, not a replacement for the core Buildroot baseline.

### 5.5 Platform components

| Component | Engineering responsibility | Example failure |
|---|---|---|
| SoC and board | CPU, memory, peripherals, power and physical interfaces | Incorrect hardware configuration or power sequencing |
| Bootloader | Prepare platform and load/hand off to OS | Wrong image or boot configuration |
| Linux kernel | Resource management and hardware abstraction | Driver probe failure |
| BSP | Board-specific integration of boot, kernel configuration, device description and related artifacts | Incorrect board revision configuration |
| Root filesystem (rootfs) | Executables, libraries, configuration and directory hierarchy available to user space | Missing executable or interpreter |
| Init/service manager | Start and supervise user-space services | Service dependency failure |
| Middleware | Reusable domain services and communication abstractions | Protocol or configuration mismatch |
| Application | Product-specific behavior | Incorrect message routing or business logic |

The BSP is not a single binary or a strict runtime layer. Its scope varies by organization and vendor; it spans multiple platform components.

## 6. Internal working — the user/kernel boundary

On the baseline AArch64 system, normal applications execute at EL0 (unprivileged exception level). Linux typically executes at EL1, although virtualization configurations can change the kernel's exception-level arrangement. Higher exception levels are associated with virtualization and secure firmware depending on the platform. These levels are hardware privilege mechanisms, not process IDs or task priorities.

A user process cannot simply execute privileged instructions or access arbitrary physical memory. Its page-table mappings and hardware permissions constrain access. Kernel code can manage mappings and interact with hardware through drivers. Some permitted device mappings can expose hardware to user space, but they must be deliberately established; ordinary application pointers do not grant physical access.

A **system call** is a controlled request to the kernel. A C library function may wrap a system call, perform work entirely in user space, or combine several operations. For example, `getpid()` on contemporary glibc normally obtains a process identifier via a system call; not every library function requires a transition. Time-related APIs may use a vDSO (virtual dynamic shared object) fast path on supported systems.

### 6.1 Representative AArch64 system call

For a normal native AArch64 Linux system call, the syscall number is placed in register x8 and arguments in x0–x5. The `svc #0` instruction causes a synchronous exception. The kernel's entry code saves necessary state, identifies the request, performs dispatch and eventually returns to user space. The raw return value is in x0; libc typically translates negative kernel error codes into the documented API return and `errno` convention.

For Linux 6.12 source navigation, the relevant starting points include `arch/arm64/kernel/entry.S`, `arch/arm64/kernel/entry-common.c`, `arch/arm64/kernel/syscall.c` and `kernel/sched/core.c`. These are orientation pointers, not a complete call graph. Detailed syscall handling and scheduling are covered later.

### 6.2 Mode switch is not necessarily context switch

A syscall changes the privilege/execution context from user to kernel and back. The same thread may remain running throughout. A scheduling context switch occurs when the scheduler changes the running thread. A blocking syscall may lead to a context switch, but the two events are not equivalent.

### 6.3 Isolation and failure propagation

If one process dereferences an invalid virtual address, the CPU can raise a fault. The kernel may resolve a legitimate page fault, or deliver a signal such as SIGSEGV for an invalid access. Default termination generally affects the offending process, not every process. However, shared files, IPC, shared memory, resource exhaustion, defective drivers and kernel bugs can still propagate failure. Process isolation is a useful containment boundary, not a functional-safety guarantee.

## 7. Architecture and execution flow

### 7.1 Software stack

```mermaid
flowchart TD
    A[Gateway application] --> M[Middleware and user-space libraries]
    M --> S[System call interface]
    S --> K[Linux kernel]
    K --> D[Device drivers]
    K --> N[Networking and filesystems]
    D --> H[SoC and board hardware]
    N --> D
```

*Figure 1. Conceptual runtime stack; middleware may also be a separate process. The system call interface separates ordinary user-space execution from kernel services.*

### 7.2 Boot architecture overview

```mermaid
flowchart TD
    R[Boot ROM] --> F[Optional early firmware and loader stages]
    F --> U[U-Boot]
    U --> K[Linux kernel and hardware description]
    K --> I[Root filesystem and initial user-space process]
    I --> A[Product services and applications]
```

*Figure 2. Representative ARM64 embedded boot sequence. Exact firmware stages, root mounting and bootloader use depend on the platform. QEMU may bypass U-Boot in a direct-kernel boot.*

The processor starts in platform-defined firmware. Early firmware initializes the necessary hardware and selects the next image. U-Boot can load a kernel and device tree and pass boot parameters. The kernel initializes core subsystems and drivers, obtains a root filesystem (possibly using an initramfs), and starts the first user-space process. That process or service manager starts product services. Detailed boot stages are reserved for Part 3.

### 7.3 Representative network reception

```mermaid
sequenceDiagram
    participant H as Network controller
    participant K as Linux driver and network stack
    participant S as Scheduler
    participant A as Gateway thread
    A->>K: Request receive (blocking socket)
    K->>S: Thread sleeps if no data
    H->>K: Receive event (IRQ or polling path)
    K->>K: Process packet and queue data
    K->>S: Make waiting thread runnable
    S->>A: Schedule thread when eligible
    A->>K: Resume receive path
    K-->>A: Return available data or error
```

*Figure 3. Simplified conceptual receive path, not an exact driver trace. Packet reception may use DMA, interrupts and NAPI polling; scheduling and copy details depend on the interface and configuration.*

A receive request may also complete immediately when data is available. The important engineering insight is that waiting for input need not consume a CPU in a polling loop. The application owns protocol handling; kernel subsystems own low-level resource management and transport behavior.

## 8. Practical automotive use cases

### 8.1 Gateway architecture decision

Suppose an ECU must forward vehicle messages, maintain Ethernet sessions, record diagnostics and support updates. It also has an independently specified deadline-critical output. Separate these responsibilities by requirements, not simply by CPU availability.

| Requirement (illustrative, not OEM specification) | Candidate allocation | Rationale |
|---|---|---|
| Ethernet diagnostics and persistent log collection | Linux application/service | Rich networking and filesystem support |
| Deadline-critical output with independently justified timing | RTOS or dedicated MCU | Easier to analyze a bounded execution environment, subject to validation |
| Software update orchestration | Linux service with independent recovery design | Storage, communication and artifact management ecosystem |
| Safety-related supervision | Safety architecture defined by system safety analysis | Independence and fault containment cannot be assumed from OS selection |

A possible architecture places Linux on an application processor and real-time firmware on a separate MCU or suitable isolated core. Communication uses a defined interface with freshness, timeout and error semantics. The safety analysis must determine actual independence, including shared power, clocks, memory and buses.

### 8.2 Mixed-criticality boundary

Mixed criticality means functions with different assurance or timing requirements coexist in a system. A non-safety Linux diagnostic service must not be assumed capable of enforcing a safety deadline merely because it has high priority. A watchdog can detect some failures but cannot prove correctness. A partition or hypervisor can support isolation but must itself be evaluated for the required assurance.

For a gateway, define behavior when Linux stops responding: what continues independently, what communication is disabled, how stale commands are handled, and who authorizes recovery. Do not equate restarting Linux with achieving a safe state.

### 8.3 Other automotive product classes

Infotainment often values graphics, multimedia and connectivity. Telematics emphasizes modem integration, secure networking and power states. ADAS compute platforms may use Linux for high-throughput data processing and orchestration while independently engineered safety mechanisms handle safety-related obligations. These are architectural patterns, not claims about all OEM implementations.

## 9. Complete practical examples

### 9.1 Observe the running Linux system

Run these read-only commands as an ordinary user on the Ubuntu development host (or another Linux observation environment, recording the difference):

```sh
uname -srm
cat /etc/os-release
ps -p 1 -o pid,comm,args
ps -p $$ -o pid,ppid,comm
head -n 8 /proc/$$/maps
```

| Command | Meaning and expected observation |
|---|---|
| `uname -srm` | Running kernel name, release and machine architecture; not the distribution release |
| `cat /etc/os-release` | User-space OS identity; may describe a container rather than its host |
| `ps -p 1 -o pid,comm,args` | Inspect PID 1 visible in this PID namespace; often systemd on Ubuntu, but not always |
| `ps -p $$ -o pid,ppid,comm` | Inspect the current shell PID and parent; `$$` is shell expansion |
| `head -n 8 /proc/$$/maps` | Inspect the first eight mappings of the shell's virtual address space |

The `/proc` filesystem exposes kernel-generated process and system information; it is not ordinary persistent disk storage. The map addresses are virtual, not physical. Exact values, paths and process names vary. If a minimal target lacks `ps` options or `/proc` is not mounted, record that environment difference rather than assuming a kernel fault.

### 9.2 Observe process identity in C

Save the following as `process_identity.c`:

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

Build and run as an ordinary user:

```sh
gcc -std=c11 -Wall -Wextra -Wpedantic -Werror -O2 process_identity.c -o process_identity
./process_identity
./process_identity
```

Example output (illustrative values):

```text
PID=2401 PPID=2310 local=0x7ffd12345678 value=42
PID=2402 PPID=2310 local=0x7ffcfedcba98 value=42
```

The compiler generates a host-native executable. `-std=c11` selects the C language dialect, warning switches help detect questionable constructs, `-Werror` treats warnings as build errors, and `-O2` enables optimization. No special privileges are required. Delete the generated executable when no longer needed with `rm -- process_identity`.

This experiment demonstrates identities and virtual addresses, not proof of address-space isolation. PIDs may be reused, and address-space layout randomization (ASLR) may vary by configuration. Equal virtual addresses in distinct processes can refer to different physical memory. The parent can change if it terminates. Do not rely on particular output values.

## 10. Logical code explanation

`_POSIX_C_SOURCE` requests POSIX declarations where the C library uses feature-test macros. It must precede system headers. `unistd.h` declares `getpid()` and `getppid()`; `pid_t` is the POSIX process identifier type. These functions have no error return specified for normal use. `intmax_t` and `%jd` avoid assuming that `pid_t` has the same width as `int`.

`local_value` has automatic storage duration. Taking its address makes its location observable during its lifetime; `%p` expects a `void *`. The displayed value is a process virtual address. `printf` is a C library interface and may buffer output rather than immediately writing to the kernel. `fflush` makes buffered output errors observable before normal termination. Returning from `main` invokes normal C runtime termination; the kernel ultimately reclaims process resources. No dynamic allocation or explicitly opened file needs cleanup here.

This program does not implement process creation. The invoking shell arranges execution; the details of `fork`, `exec` and related paths are covered in Part 2.

## 11. Technical illustration

![Conceptual ARM64 gateway architecture showing separate Linux user-space processes, kernel, hardware and an independently engineered real-time domain.](../Images/Part_01/ch01_gateway_architecture.svg)

*Figure 4. Original conceptual system illustration. The communication path between domains is an engineered interface, not proof of safety independence. Physical hardware, isolation controls and failure behavior must be established for a real product.*

The Linux services use kernel-mediated resources. Their separate process spaces help contain application faults. The real-time domain is drawn separately to emphasize a possible independent allocation; its actual processor and isolation technology depend on the platform.

## 12. Debugging and failure analysis

### Scenario: gateway application is not responding

Do not immediately conclude that the kernel or hardware is defective. Establish which layer is failing.

| Observation | Candidate cause | Investigation |
|---|---|---|
| No boot output | Power, firmware, serial configuration | Verify board and console setup; examine earliest available logs |
| Kernel boots, service absent | Rootfs or startup configuration | Inspect PID 1 and service startup logs |
| Service exists, no output | Blocked I/O, dependency failure, application logic | Inspect process status, logs and later syscall traces |
| Multiple services degrade | CPU, memory, storage, driver or shared-resource failure | Collect system resource evidence before restarting |
| Real-time domain loses communication | Link failure, stale data, Linux crash | Check independent timeout and degraded-state behavior |

A first observation workflow on a system with the relevant tools:

```sh
ps -eo pid,ppid,stat,comm
cat /proc/uptime
head -n 5 /proc/meminfo
```

These commands are read-only. `ps` provides a snapshot of process state, uptime indicates time since boot (subject to environment), and meminfo provides system-wide memory statistics. They do not establish root cause by themselves. On a systemd host, `journalctl -b` may provide boot logs if permitted; `dmesg` access may be restricted. Do not elevate privileges simply to bypass a restriction without authorization.

Reproduce the symptom, record the image and configuration, identify the affected layer, collect logs and timestamps, form a hypothesis, change one variable, and retest. Preserve the original evidence before rebooting. This method will be repeated throughout the textbook with more sophisticated tools.

## 13. Performance and resource analysis

Linux introduces resource management overhead but can improve overall utilization by sleeping blocked threads and sharing CPU time. The relevant question is not whether an OS is universally faster, but whether the architecture satisfies the workload's latency, throughput, memory and power requirements.

For an illustrative gateway receiving 1,000 messages/s, average processing of 100 microseconds/message consumes approximately 0.1 CPU-second/s, or 10% of one CPU, excluding interrupt, scheduling, networking and other overhead. If a 100-message burst arrives faster than it can be processed, serial processing alone requires about 10 ms to clear that burst at the assumed service cost. Average utilization therefore does not prove bounded response time. These numbers are hypothetical, not measurements.

Linux latency can be influenced by scheduler decisions, page faults, lock contention, interrupt load, cache behavior, storage and thermal throttling. PREEMPT_RT is a later specialization topic; neither a kernel configuration nor a single benchmark guarantees hard real-time behavior. Use a bounded workload model and measure on representative hardware. QEMU observations are useful for functional learning, not physical interrupt-latency qualification.

## 14. Security, reliability and production considerations

Run applications with the least required privileges. Use process boundaries where they provide useful fault containment. Treat network data as untrusted, bound queue sizes and validate message lengths. Define startup dependencies, readiness, recovery policy and diagnostic evidence. An application process restart may recover a transient failure but can lose state or create restart loops; recovery needs explicit design.

The software lifecycle includes reproducible builds, image identity, update and rollback strategies, security maintenance and field diagnostics. A general-purpose Linux distribution is not automatically compliant with automotive safety or cybersecurity standards. ISO 26262 and ISO/SAE 21434 context belongs to the separate specialization; formal obligations depend on the product and development process.

## 15. Common mistakes and engineering best practices

| Mistake | Consequence and correction |
|---|---|
| Treating Linux as an RTOS with larger APIs | Missed timing and isolation assumptions; design around process, scheduling and kernel boundaries |
| Treating a distribution as the kernel | Incorrect version diagnosis; record kernel, rootfs and build configuration separately |
| Assuming a process address is a physical address | Incorrect hardware access reasoning; distinguish virtual mappings from physical resources |
| Confusing syscalls with context switches | Misleading performance diagnosis; observe privilege transitions and scheduling separately |
| Running every service as root | Expanded impact of defects; assign minimum permissions |
| Assuming successful QEMU boot proves board readiness | Missing physical validation; record emulation and target-hardware evidence separately |
| Assuming a watchdog proves safety | Unjustified assurance; establish failure coverage and independent safety requirements |

## 16. Hands-on exercises and labs

### Lab A — identify the environment

Run section 9.1 and record the kernel release, architecture, user-space OS identity and PID 1. Explain why these describe different components. Acceptance: identify each correctly and distinguish host observations from the ARM64 target baseline.

### Lab B — process identity

Build section 9.2, execute it twice, and record both outputs. Explain PID reuse, virtual addresses and why differing addresses are not a direct measurement of isolation. Acceptance: compile without warnings and explain every reported field. Hint: compare with the shell PID from Lab A.

### Lab C — mandatory curriculum design exercise

Draw a representative gateway software stack from hardware through boot components, kernel, user-space services and application. Justify Linux/RTOS allocation for three requirements: Ethernet diagnostics, a deadline-critical output and software update orchestration. Specify the timing assumptions, shared-resource risks, communication interface, behavior when Linux fails and verification evidence needed.

Acceptance criteria: identify kernel/user boundaries; distinguish BSP from a runtime process; justify all three allocations; identify at least two failure propagation paths; explain why QEMU cannot qualify physical timing; avoid claiming functional safety from an OS choice. The illustrative architecture in section 8 is a starting point, not the full exercise solution. Produce your own requirements and diagram.

## 17. Interview and design questions with answers

### Q1. Why use Linux rather than an RTOS for a feature-rich gateway?

Linux offers mature networking, filesystem, process and driver abstractions and supports separately deployed services. These can reduce integration burden for complex applications. The trade-off is footprint, complexity and timing variability. Deadline-critical functions may need a different execution environment.

### Q2. Is Linux a distribution?

Strictly, Linux is the kernel. A distribution includes the kernel and user-space components, configuration and a build or packaging strategy. A custom Buildroot image may contain only a small subset of the software provided by Ubuntu.

### Q3. What does an MMU contribute?

It translates virtual addresses and enforces access permissions. Distinct process mappings allow isolation and controlled sharing. The kernel manages these mappings. An MMU does not prevent all failures, including shared-resource exhaustion.

### Q4. Does every system call cause a context switch?

No. A syscall causes a controlled privilege transition; the same thread may continue executing in the kernel and return. A blocking request or scheduling decision can cause a switch to another thread.

### Q5. Why is a C library function not necessarily a syscall?

Library functions can perform computation in user space, buffer data or invoke multiple kernel operations. Some APIs can use a vDSO fast path. The public function interface and the kernel entry interface are different abstractions.

### Q6. How does Linux handle an invalid application pointer?

The CPU raises a fault if access violates mapping or permission rules. The kernel evaluates it and may resolve a legitimate fault or deliver a signal such as SIGSEGV for an invalid access. The default termination does not ordinarily terminate unrelated processes, but shared dependencies can still be affected.

### Q7. What is the difference between BSP and rootfs?

A BSP provides board-specific integration across boot firmware, kernel, device description and related configuration. The rootfs is the filesystem hierarchy providing user-space executables, libraries and configuration. They are related but not interchangeable.

### Q8. Why can't a QEMU boot establish physical board readiness?

Emulation models selected devices and behavior. Real hardware adds electrical characteristics, clocks, power domains, peripheral quirks, physical timing and board revisions. Those require target-specific validation.

### Q9. How would you partition a deadline-critical output and Ethernet diagnostics?

Start with deadlines, fault tolerance and assurance requirements. Linux is a plausible home for Ethernet diagnostics; an independently justified real-time domain may own the output. Define communication freshness, resource independence and safe behavior on faults. Verify the architecture rather than assuming the partition is sufficient.

### Q10. Why is average CPU utilization insufficient for real-time design?

Average utilization hides burstiness, blocking, interference and worst-case execution time. Deadline analysis needs bounded demand and service assumptions, plus measurements and verification appropriate to the platform.

## 18. Chapter summary and knowledge assessment

Linux is a privileged resource manager supporting isolated user processes and rich system services. It differs from bare-metal and typical MCU RTOS designs in its execution model, MMU-backed virtual memory, abstraction and lifecycle. A complete embedded Linux system combines boot firmware, kernel, rootfs and user-space software; BSP integration spans these boundaries. Automotive OS allocation must account for timing, resources, fault containment and assurance rather than assuming one OS fits every function.

Before moving on, answer these without referring to the chapter:

1. A process blocks on network input. Explain what can happen to CPU execution and why this is not necessarily polling.
2. Two processes print the same virtual address. Can you conclude they share physical memory? Explain.
3. A board boots the kernel but cannot start the application. Which layers would you investigate first, and what evidence would distinguish them?
4. A gateway meets its average throughput requirement but misses deadlines under bursts. Explain why and propose a measurement strategy.
5. Draw the gateway architecture required by Lab C and explain its failure boundaries.

Completion requires the mandatory design exercise and the ability to explain the chapter objective. Reading alone is not validation. Do not mark this chapter approved until the learner explicitly approves it.

## References and validation record

- Linux 6.12 documentation: https://docs.kernel.org/6.12/index.html
- Linux 6.12 user-space API: https://docs.kernel.org/6.12/userspace-api/index.html
- ARM64 boot documentation: https://docs.kernel.org/6.12/arch/arm64/booting.html
- Linux 6.12 source: https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git/tree/?h=v6.12
- Linux manual pages: https://man7.org/linux/man-pages/man2/getpid.2.html ; https://man7.org/linux/man-pages/man2/syscall.2.html ; https://man7.org/linux/man-pages/man5/proc_pid_maps.5.html
- Buildroot official manual: https://buildroot.org/downloads/manual/manual.html

The Linux 6.12 documentation index and Buildroot manual were consulted for this chapter. Source paths and additional reference links are supplied for further investigation; not every linked page was individually inspected. The architecture and numerical example are conceptual. The code and command validation status is recorded below; no ARM64/QEMU boot, kernel build, physical board or automotive safety validation is claimed.

**C example: Verified on the available native execution environment**, Debian GNU/Linux 13 (trixie), x86_64, kernel 6.18.64, gcc (Debian 14.2.0-19) 14.2.0. Compiled with the exact warning and dialect flags above; executed twice successfully. This is not validation on the specified Ubuntu/ARM64 target unless the environment matches. Actual observations:

```text
PID=449 PPID=434 local=0x7ffc53c5dccc value=42
PID=450 PPID=434 local=0x7ffd3c6def4c value=42
```

**Shell observation commands:** Reasoned, not executed as a complete Ubuntu lab. **Bare-metal pseudocode and diagrams:** Illustrative; Mermaid syntax reviewed manually, not rendered by a Mermaid engine. SVG is a local original asset.
