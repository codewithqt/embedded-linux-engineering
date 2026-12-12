# Professional Embedded Linux Engineering — Curriculum V2.0

**Status:** Newly designed proposal — awaiting explicit approval.

**Design date:** 10 December 2026.

This is a new author-designed curriculum, not a recovery of the unavailable original chapter titles or projects. The latest user instruction authorizes redesign; the four original part titles, numbering ranges, part hours and total project count are intentionally retained. All chapter titles, objectives, allocations, dependencies and nine core project definitions below are new proposed decisions. No chapter development is authorized by this document.

## 1. Structure and hour accounting

| Part | Title | Chapters | Non-project hours | Embedded project hours | Total hours |
|---|---|---|---:|---:|---:|
| 01 | Linux Fundamentals and Development Environment | 01–10 (10) | 43 | 7 | 50 |
| 02 | Linux System Programming Using C | 11–22 (12) | 86 | 14 | 100 |
| 03 | Embedded Linux Architecture and Boot Process | 23–32 (10) | 74 | 11 | 85 |
| 04 | Linux Kernel Fundamentals | 33–44 (12) | 94 | 11 | 105 |
| **Total** | **4 parts** | **44** | **297** | **43** | **340** |

Non-project hours include reading, source walkthroughs and chapter labs. Project hours are included inside the chapter totals and are time-boxed demonstrators building on those labs; additional repetitions, slow builds, hardware procurement and automotive specialization are outside the estimate. No promise of mastery in 340 hours.

## 2. Technical baseline

Use the technical baseline established by the approved curriculum.

| Area | Approved baseline |
|---|---|
| Host environment | Ubuntu 24.04 LTS |
| Linux kernel reference | Linux 6.12 LTS |
| Programming language | C11 |
| System programming interface | POSIX, with Linux-specific extensions clearly identified |
| Target architecture | ARM64 / AArch64 |
| Virtual platform | QEMU |
| Embedded build system | Buildroot |
| Bootloader | U-Boot |
| Kernel | Linux kernel |
| Development style | GCC-based cross-compilation and command-line tooling |

Pin Linux to a specific 6.12.y release and record matching kernel configuration and headers. Select and pin mutually compatible GCC, libc, Buildroot, U-Boot, QEMU and host tool versions at lab setup; they are not yet selected. Use QEMU ARM64 `virt` first and a documented physical ARM64 board for hardware-dependent validation. Ubuntu host kernel need not be the same as the target kernel. C11 is for user space; use Linux 6.12 kernel conventions for kernel code.

## 3. Audience, outcomes and learning contract

Assume 7+ years embedded software experience, strong C, microcontroller/RTOS experience, interrupts, DMA, buses, GCC, basic Linux shell and automotive CAN/UDS familiarity. Do not assume Linux system programming, MMU internals, kernel, drivers, Device Tree or distribution engineering expertise.

On completion, the learner should be able to build robust C services; reason about process, thread, memory and IPC mechanisms; cross-build and boot a custom Linux image; integrate and debug modules and basic drivers; explain IRQ/DMA and device model boundaries; collect reproducible failure and performance evidence; and identify security, lifecycle and physical validation gaps. Automotive production competence requires the separate specialization and hardware exposure.

Each chapter follows the master prompt’s teaching sequence: WHY, internals, execution flow, code, diagrams, debugging, performance, production practices, exercises, interview questions with answers, assessment and source references. Use complete C examples, explicit error paths, and verified/reasoned/illustrative status. A chapter is complete only when its learning outcomes and lab acceptance criteria are met; document any limitations.

Prerequisites below are direct dependencies; transitive dependencies also apply. Project mappings identify reinforcement chapters; only the allocated project hours count toward the embedded project budget.

## 4. Detailed chapter syllabus

### Part 01 — Linux Fundamentals and Development Environment

**Chapters 01–10 | 50 hours**

#### Chapter 01 — Linux in Embedded and Automotive Systems

- **Hours:** 4 (4 non-project + 0 project)
- **Prerequisites:** Entry profile
- **Learning objective:** Explain the Linux execution model and select suitable OS architectures.
- **Project mapping:** No direct project mapping

**Detailed topics**

- Linux vs bare metal and RTOS.
- kernel/user boundary.
- distributions vs kernel.
- processes and isolation.
- SoC, BSP, bootloader, rootfs and middleware.
- mixed-criticality boundaries.

**Practical exercise and completion evidence:** Draw a gateway software stack and justify Linux/RTOS allocation for three requirements.

#### Chapter 02 — Linux Shell, Filesystem Hierarchy and Everyday Development Commands

- **Hours:** 5 (5 non-project + 0 project)
- **Prerequisites:** 01
- **Learning objective:** Navigate and inspect a Linux development host safely and efficiently.
- **Project mapping:** P01

**Detailed topics**

- FHS.
- absolute and relative paths.
- inodes and links introduction.
- shell quoting, globbing and expansion.
- pipes and redirection.
- grep/find/sort/awk/sed.
- /proc, /sys, /dev.
- man pages.

**Practical exercise and completion evidence:** Find and summarize build logs, preserve filenames containing spaces, and explain each pipeline stage.

#### Chapter 03 — Users, Permissions, Storage and Linux Administration

- **Hours:** 5 (5 non-project + 0 project)
- **Prerequisites:** 02
- **Learning objective:** Diagnose access and storage issues without excessive privileges.
- **Project mapping:** P01

**Detailed topics**

- UID/GID.
- rwx and directory traversal.
- umask, ACLs, sudo and capabilities introduction.
- mounts, df/du, filesystem types.
- package management and repositories.
- services and logs.
- least privilege.

**Practical exercise and completion evidence:** Create a restricted lab directory, diagnose permission failures and inspect mounts without changing host partitions.

#### Chapter 04 — Processes, Jobs, Signals and Resource Observation

- **Hours:** 5 (5 non-project + 0 project)
- **Prerequisites:** 01–03
- **Learning objective:** Observe execution and diagnose common resource or service failures.
- **Project mapping:** P01

**Detailed topics**

- PID/PPID.
- process states.
- foreground/background jobs.
- ps, top, /proc.
- shell signals and exit status.
- open files, limits, CPU and memory metrics.
- zombies and orphan overview.

**Practical exercise and completion evidence:** Run controlled jobs, terminate gracefully, identify a zombie in an isolated demonstration and collect process evidence.

#### Chapter 05 — Linux Development Environment and Engineering Workflow

- **Hours:** 5 (4 non-project + 1 project)
- **Prerequisites:** 02–04
- **Learning objective:** Establish a reproducible host tool environment and source workflow.
- **Project mapping:** P01, P02

**Detailed topics**

- Ubuntu packages.
- GCC/binutils/GDB.
- editor and terminal.
- Git commits, branches, diff, rebase and patch review.
- dependency manifests.
- isolated lab directories.
- environment variables and PATH.

**Practical exercise and completion evidence:** Record tool versions and recreate a clean source checkout with a reviewed change and reproducible setup instructions.

#### Chapter 06 — Shell Scripting, Automation and Diagnostic Data Collection

- **Hours:** 5 (3 non-project + 2 project)
- **Prerequisites:** 02–05
- **Learning objective:** Automate repeatable engineering tasks with safe error handling.
- **Project mapping:** P01

**Detailed topics**

- Shell variables, functions, arrays where applicable.
- conditions and loops.
- quoting.
- exit codes, traps, pipeline failure handling.
- temporary files.
- structured log collection.
- cron/systemd timer concepts.

**Practical exercise and completion evidence:** Build and test Project 1 collector with success, missing-tool and permission-denied cases.

#### Chapter 07 — C Compilation, Linking, ELF and Binary Analysis

- **Hours:** 5 (5 non-project + 0 project)
- **Prerequisites:** 05
- **Learning objective:** Explain and diagnose the path from C source to a Linux executable.
- **Project mapping:** P02

**Detailed topics**

- Preprocessing, compilation, assembly, linking.
- object files, symbols, relocations.
- static/shared libraries.
- ELF sections vs segments.
- dynamic loader.
- debug symbols.
- GCC warnings and sanitizers overview.

**Practical exercise and completion evidence:** Use gcc, nm, readelf and objdump to explain a linking failure and identify executable dependencies.

#### Chapter 08 — Build Engineering with Make and CMake

- **Hours:** 5 (4 non-project + 1 project)
- **Prerequisites:** 05,07
- **Learning objective:** Design a maintainable multi-file build and test workflow.
- **Project mapping:** P02

**Detailed topics**

- Make dependency graphs, incremental builds, automatic dependencies.
- CMake targets and usage requirements.
- Debug/Release.
- out-of-tree builds.
- compile_commands.json.
- unit-test targets.
- reproducibility.

**Practical exercise and completion evidence:** Build a multi-file tool and verify that only affected objects rebuild after a header change.

#### Chapter 09 — Debugging, Tracing and Linux Development Diagnostics

- **Hours:** 5 (5 non-project + 0 project)
- **Prerequisites:** 04,07–08
- **Learning objective:** Use evidence to isolate application defects.
- **Project mapping:** P02

**Detailed topics**

- GDB breakpoints, watchpoints, stack frames, core dumps.
- strace vs ltrace.
- errno.
- address-to-source mapping.
- ASan/UBSan where supported.
- log correlation.
- limitations and privacy.

**Practical exercise and completion evidence:** Reproduce an intentional crash and a failed open, locate each root cause and record regression checks.

#### Chapter 10 — CPU Architecture, ABI and Cross-Compilation Introduction

- **Hours:** 6 (3 non-project + 3 project)
- **Prerequisites:** 07–09
- **Learning objective:** Build and inspect a target executable and explain why host and target binaries differ.
- **Project mapping:** P02

**Detailed topics**

- ARM64 vs host ISA.
- endianness, data model and alignment.
- ABI, calling convention, ELF machine field.
- cross-GCC, sysroot overview.
- native vs cross build.
- QEMU user-mode limits.

**Practical exercise and completion evidence:** Complete Project 2: native and ARM64 builds, binary inspection and smoke-test evidence.


### Part 02 — Linux System Programming Using C

**Chapters 11–22 | 100 hours**

#### Chapter 11 — Linux System Calls, File Descriptors and Error Handling

- **Hours:** 8 (8 non-project + 0 project)
- **Prerequisites:** 04,07,09
- **Learning objective:** Use descriptor APIs with explicit ownership and robust error paths.
- **Project mapping:** P03

**Detailed topics**

- libc wrappers vs system calls.
- syscall entry overview.
- descriptor table and open file descriptions.
- open/close/read/write.
- partial I/O, EINTR, errno, O_CLOEXEC.
- dup and offsets.
- POSIX vs Linux extensions.

**Practical exercise and completion evidence:** Write a binary-safe stream copier and test short I/O, invalid descriptors and cleanup.

#### Chapter 12 — Files, Filesystems, VFS and Persistent Data

- **Hours:** 8 (8 non-project + 0 project)
- **Prerequisites:** 11
- **Learning objective:** Implement safe persistent data handling and explain filesystem semantics.
- **Project mapping:** P03

**Detailed topics**

- VFS overview.
- stat and metadata.
- directories.
- lseek, pread/pwrite.
- buffering/page cache.
- fsync/fdatasync.
- rename and directory sync.
- sparse files.
- permissions, symlinks and TOCTOU.

**Practical exercise and completion evidence:** Implement atomic configuration replacement and test failed writes and simulated interrupted updates.

#### Chapter 13 — Process Creation, Execution and Lifecycle Management

- **Hours:** 8 (7 non-project + 1 project)
- **Prerequisites:** 11–12
- **Learning objective:** Design process launch and supervision with correct resource handling.
- **Project mapping:** P03

**Detailed topics**

- fork, execve, waitpid, posix_spawn concepts.
- copy-on-write introduction.
- environment, argv.
- descriptor inheritance.
- exit, zombies, orphan adoption.
- process groups and sessions.
- fork in multithreaded processes.

**Practical exercise and completion evidence:** Build a launcher that captures child exit status and verifies descriptor isolation and reaping.

#### Chapter 14 — Signals, Clocks, Timers and Process Supervision

- **Hours:** 8 (5 non-project + 3 project)
- **Prerequisites:** 13
- **Learning objective:** Implement bounded-time supervision and graceful shutdown.
- **Project mapping:** P03, P05

**Detailed topics**

- sigaction, masks, delivery and async-signal-safety.
- monotonic vs realtime clocks.
- nanosleep, POSIX timers.
- timerfd/signalfd as Linux extensions.
- timeout logic.
- child restart policy.

**Practical exercise and completion evidence:** Complete Project 3 with worker failures, restart backoff, timeout and clean shutdown tests.

#### Chapter 15 — POSIX Threads and Concurrent Application Architecture

- **Hours:** 8 (8 non-project + 0 project)
- **Prerequisites:** 13–14
- **Learning objective:** Design thread lifecycles and explain shared resources and scheduling effects.
- **Project mapping:** P04

**Detailed topics**

- pthread_create/join/detach.
- thread stacks, TLS, shared address space.
- attributes.
- cancellation caveats.
- scheduling policies overview.
- return-value conventions.
- thread ownership and shutdown.

**Practical exercise and completion evidence:** Create a worker pool that joins all workers and demonstrates thread-local versus shared data.

#### Chapter 16 — Thread Synchronization and Concurrent Data Structures

- **Hours:** 8 (8 non-project + 0 project)
- **Prerequisites:** 15
- **Learning objective:** Prevent races, deadlocks and missed wakeups in C applications.
- **Project mapping:** P04

**Detailed topics**

- Mutexes, condition variables and predicates.
- semaphores.
- rwlocks.
- C11 atomics and memory ordering.
- happens-before.
- priority inversion and inheritance.
- bounded queues.
- lock ordering.
- TSan availability.

**Practical exercise and completion evidence:** Implement a bounded producer-consumer queue and verify behavior under stress and orderly shutdown.

#### Chapter 17 — Virtual Memory and User-Space Memory Management

- **Hours:** 8 (8 non-project + 0 project)
- **Prerequisites:** 11,15–16
- **Learning objective:** Explain process memory and diagnose memory pressure and faults.
- **Project mapping:** P04

**Detailed topics**

- Address-space layout.
- MMU, page tables, TLB, faults.
- mmap/munmap/mprotect.
- anonymous vs file mappings.
- malloc/free and allocator overview.
- COW.
- RSS/PSS.
- overcommit, OOM.
- mlock limitations.

**Practical exercise and completion evidence:** Measure mappings, RSS and page faults; compare touched vs reserved pages and find a deliberate leak.

#### Chapter 18 — Pipes, FIFOs and UNIX Domain Sockets

- **Hours:** 8 (6 non-project + 2 project)
- **Prerequisites:** 11,13–16
- **Learning objective:** Select and implement local IPC with correct framing and peer lifecycle.
- **Project mapping:** P04, P05

**Detailed topics**

- Anonymous pipes and FIFOs.
- PIPE_BUF and partial I/O.
- blocking/nonblocking behavior.
- UNIX stream/datagram sockets.
- socketpair.
- peer credentials and descriptor passing concepts.
- IPC permissions.
- backpressure.

**Practical exercise and completion evidence:** Build a framed local client/server and test disconnects, partial messages and slow peers.

#### Chapter 19 — Shared Memory, Message Queues and IPC Design Trade-offs

- **Hours:** 8 (5 non-project + 3 project)
- **Prerequisites:** 16–18
- **Learning objective:** Design shared data exchange with explicit synchronization and failure handling.
- **Project mapping:** P04, P05

**Detailed topics**

- POSIX shm_open/mmap and mq interfaces.
- lifetime/unlink.
- process-shared synchronization.
- robust mutex recovery concepts.
- shared ring buffers.
- serialization, versioning and bounds.
- IPC selection and crash recovery.

**Practical exercise and completion evidence:** Complete Project 4: bounded telemetry channel with sequence checks, crash detection and cleanup.

#### Chapter 20 — Linux Network Programming with TCP, UDP and Sockets

- **Hours:** 9 (9 non-project + 0 project)
- **Prerequisites:** 11,18
- **Learning objective:** Develop network services with robust connection and message handling.
- **Project mapping:** P05

**Detailed topics**

- Socket lifecycle.
- IPv4/IPv6 and byte order.
- bind/listen/accept/connect.
- TCP streams, UDP datagrams.
- getaddrinfo.
- timeouts, socket options.
- interface/routing basics.
- packet capture and trust boundaries.

**Practical exercise and completion evidence:** Implement TCP and UDP endpoints; validate framing, disconnects and malformed input using loopback and tcpdump.

#### Chapter 21 — Nonblocking I/O, Multiplexing and Event-Driven Programming

- **Hours:** 9 (7 non-project + 2 project)
- **Prerequisites:** 14,18,20
- **Learning objective:** Build responsive event loops with bounded resources.
- **Project mapping:** P05

**Detailed topics**

- select/poll/epoll.
- level vs edge trigger.
- EAGAIN and drain loops.
- eventfd, timerfd.
- wakeup and fd lifetime.
- connection state machines.
- buffering, fairness and backpressure.
- latency measurement.

**Practical exercise and completion evidence:** Implement an epoll reactor; test bursts, slow readers, descriptor reuse and bounded queue limits.

#### Chapter 22 — Production-Oriented Linux Services and System Programming Integration

- **Hours:** 10 (7 non-project + 3 project)
- **Prerequisites:** 11–21
- **Learning objective:** Integrate, package and diagnose a reliable C service.
- **Project mapping:** P05

**Detailed topics**

- Daemon vs supervised foreground service.
- configuration, logging and exit codes.
- systemd units and watchdog concepts.
- privilege separation.
- signals, timers and restart.
- resource budgets.
- fault injection, tests and profiling.

**Practical exercise and completion evidence:** Complete Project 5 service with local IPC, network I/O, shutdown and failure/latency evidence.


### Part 03 — Embedded Linux Architecture and Boot Process

**Chapters 23–32 | 85 hours**

#### Chapter 23 — Embedded Linux System Architecture and ARM64 Boot Chain

- **Hours:** 7 (7 non-project + 0 project)
- **Prerequisites:** 01,10,22
- **Learning objective:** Explain platform responsibilities and trace boot handoffs.
- **Project mapping:** P06, P07

**Detailed topics**

- SoC reset and boot ROM.
- SRAM/DRAM initialization.
- SPL and TF-A where applicable.
- ARM exception levels and secure/nonsecure world overview.
- bootloader, kernel, DTB, initramfs/rootfs and PID 1.
- BSP interfaces.
- physical vs virtual board.

**Practical exercise and completion evidence:** Create a boot handoff diagram and classify failure evidence by stage.

#### Chapter 24 — Cross-Toolchains, Sysroots and Target Application Integration

- **Hours:** 8 (8 non-project + 0 project)
- **Prerequisites:** 07–10,23
- **Learning objective:** Build target applications against a controlled target ABI and library set.
- **Project mapping:** P06, P07

**Detailed topics**

- GNU target triplets.
- compiler/binutils/libc roles.
- sysroot, headers, startup objects and loader.
- glibc/musl distinctions.
- static vs dynamic trade-offs.
- Make/CMake cross files.
- SDK use.
- architecture and ABI mismatch diagnosis.

**Practical exercise and completion evidence:** Cross-build a service and verify interpreter, library dependencies and target ABI; diagnose a deliberate sysroot mismatch.

#### Chapter 25 — U-Boot Architecture, Configuration and Boot Management

- **Hours:** 8 (8 non-project + 0 project)
- **Prerequisites:** 23–24
- **Learning objective:** Configure and investigate a bootloader without confusing emulation with hardware.
- **Project mapping:** P06, P07

**Detailed topics**

- U-Boot stages.
- board defconfig and Kconfig.
- environment, console and commands.
- bootstd/extlinux concepts.
- boot image formats and boot arguments.
- recovery, boot counters and verified boot concepts.
- ARM64 QEMU board support.

**Practical exercise and completion evidence:** Build a compatible U-Boot and demonstrate console access, inspect environment and document a failed boot selection.

#### Chapter 26 — Linux Kernel Configuration, Compilation and Boot Images

- **Hours:** 9 (7 non-project + 2 project)
- **Prerequisites:** 24–25
- **Learning objective:** Produce a reproducible ARM64 kernel and explain kernel boot inputs.
- **Project mapping:** P06, P07

**Detailed topics**

- Kernel source tree, Kconfig, defconfig, menuconfig and fragments.
- ARCH/CROSS_COMPILE.
- built-in vs modules.
- Image, vmlinux, DTBs.
- initramfs.
- kernel command line.
- module compatibility and build artifacts.

**Practical exercise and completion evidence:** Build Linux 6.12 for QEMU virt; record config and artifacts; distinguish a config failure from a toolchain failure.

#### Chapter 27 — Device Tree and Hardware Description

- **Hours:** 8 (8 non-project + 0 project)
- **Prerequisites:** 23,26
- **Learning objective:** Interpret and modify hardware descriptions using documented bindings.
- **Project mapping:** P06, P07

**Detailed topics**

- DTS/DTSI/DTB.
- compatible, reg, ranges, #address-cells/#size-cells.
- interrupts and phandles.
- aliases/chosen.
- clocks, resets, regulators and pinctrl.
- binding schemas and dtc/dt-schema.
- overlays overview.
- QEMU-generated DT.

**Practical exercise and completion evidence:** Inspect generated virt DTB, compile a controlled teaching modification and validate syntax and binding assumptions.

#### Chapter 28 — QEMU ARM64 Virtual Platform and Boot Debugging

- **Hours:** 8 (5 non-project + 3 project)
- **Prerequisites:** 25–27
- **Learning objective:** Boot a reproducible virtual target and isolate boot failures.
- **Project mapping:** P06, P07

**Detailed topics**

- virt machine, CPU/memory settings, UART, virtio, GIC.
- direct kernel boot vs U-Boot-mediated boot.
- minimal initramfs.
- console, earlycon and root arguments.
- QEMU GDB stub.
- host/guest limits.

**Practical exercise and completion evidence:** Complete Project 6 with a direct boot, separate U-Boot path and reproducible failure diagnosis; do not imply real hardware boot validation.

#### Chapter 29 — Root Filesystems, Init Systems and Service Startup

- **Hours:** 9 (9 non-project + 0 project)
- **Prerequisites:** 12,22,28
- **Learning objective:** Construct a minimal root filesystem and reason about service dependencies.
- **Project mapping:** P07

**Detailed topics**

- BusyBox.
- libc and loader.
- /dev, procfs, sysfs, devtmpfs.
- initramfs vs persistent root.
- PID 1 responsibilities.
- init scripts vs systemd.
- udev/mdev concepts.
- permissions, logging and read-only root.

**Practical exercise and completion evidence:** Construct a minimal rootfs and diagnose missing init, loader or mount failures on a virtual target.

#### Chapter 30 — Embedded Storage, Filesystem Reliability and Recovery

- **Hours:** 9 (9 non-project + 0 project)
- **Prerequisites:** 12,29
- **Learning objective:** Design storage and recovery with explicit failure assumptions.
- **Project mapping:** P07

**Detailed topics**

- Block devices, partitions, MTD vs eMMC/SD.
- ext4, flash-aware filesystems and wear concepts.
- overlays/read-only root.
- persistent data separation.
- integrity, journaling and power loss.
- A/B and rollback concepts.
- safe image manipulation.

**Practical exercise and completion evidence:** Use disposable virtual disk images to test mount errors, recovery and configuration persistence; document power-loss limits.

#### Chapter 31 — Buildroot Architecture, Configuration and Package Integration

- **Hours:** 9 (7 non-project + 2 project)
- **Prerequisites:** 24,26,29–30
- **Learning objective:** Configure and maintain a repeatable custom Embedded Linux build.
- **Project mapping:** P07

**Detailed topics**

- Kconfig and defconfig.
- internal/external toolchain.
- package infrastructure.
- host/staging/target/images.
- dependency graph.
- BR2_EXTERNAL, overlays, post-build scripts.
- legal-info, hashes and clean rebuilds.
- Buildroot vs Yocto.

**Practical exercise and completion evidence:** Add a custom package and service; record versions, hashes, dependencies and output artifacts.

#### Chapter 32 — Complete Embedded Linux Image Integration and Validation

- **Hours:** 10 (6 non-project + 4 project)
- **Prerequisites:** 23–31
- **Learning objective:** Assemble a bootable system with application, boot artifacts and reproducible validation.
- **Project mapping:** P07

**Detailed topics**

- U-Boot/kernel/DT/rootfs artifact compatibility.
- image and boot selection.
- service startup.
- host/target debugging.
- boot logs and basic boot-time analysis.
- smoke tests.
- provenance and release manifest.
- recovery and known limitations.

**Practical exercise and completion evidence:** Complete Project 7: build, boot and test a custom ARM64 Buildroot image with Project 5 service.


### Part 04 — Linux Kernel Fundamentals

**Chapters 33–44 | 105 hours**

#### Chapter 33 — Linux Kernel Architecture, Source Navigation and Execution Contexts

- **Hours:** 8 (8 non-project + 0 project)
- **Prerequisites:** 11,17,26,32
- **Learning objective:** Navigate source and explain kernel/user execution paths.
- **Project mapping:** P08

**Detailed topics**

- Monolithic modular kernel.
- architecture-independent vs arm64 code.
- syscall path.
- exception levels and traps.
- task vs interrupt context.
- sleeping constraints.
- kernel APIs vs UAPI.
- configuration and source navigation.

**Practical exercise and completion evidence:** Trace a simple syscall from user space into version-tagged Linux source; identify context and resource ownership.

#### Chapter 34 — Kernel Modules, Kbuild and Kernel Debug Logging

- **Hours:** 8 (8 non-project + 0 project)
- **Prerequisites:** 26,32–33
- **Learning objective:** Build, load, inspect and safely unload a module on a matching kernel.
- **Project mapping:** P08

**Detailed topics**

- Module lifecycle.
- init/exit, symbol exports and licensing.
- Kbuild, MODPOST, vermagic and Module.symvers.
- module parameters.
- printk, pr_debug and dynamic debug.
- signing concepts.
- taint and cleanup.

**Practical exercise and completion evidence:** Build an out-of-tree module for the guest, test load/unload and diagnose a deliberate mismatch in an isolated VM.

#### Chapter 35 — Kernel Tasks, Scheduling and Time Management

- **Hours:** 8 (8 non-project + 0 project)
- **Prerequisites:** 14–17,33–34
- **Learning objective:** Explain task state changes and scheduling latency.
- **Project mapping:** P08

**Detailed topics**

- task_struct.
- runqueues.
- context switch.
- scheduler classes.
- fair scheduling and EEVDF in 6.12.
- RT policies and deadline overview.
- preemption, CPU affinity, timers and hrtimers.
- tick and NO_HZ concepts.
- priority inversion.

**Practical exercise and completion evidence:** Observe wakeups, context switches and latency under load; distinguish measured behavior from guarantees.

#### Chapter 36 — Kernel Memory Management and Allocation

- **Hours:** 9 (9 non-project + 0 project)
- **Prerequisites:** 17,33–35
- **Learning objective:** Choose allocation APIs based on lifetime, context and contiguity.
- **Project mapping:** P08

**Detailed topics**

- Physical pages, zones, buddy allocator, slab/SLUB.
- kmalloc/kzalloc, vmalloc, page allocation.
- GFP flags, reclaim and allocation failure.
- mapping and usercopy boundaries.
- per-CPU memory.
- leaks and fragmentation.

**Practical exercise and completion evidence:** Instrument allocations in a module; handle failure and verify cleanup; compare virtual vs physical contiguity conceptually.

#### Chapter 37 — Kernel Synchronization, Lifetime and Concurrency

- **Hours:** 9 (7 non-project + 2 project)
- **Prerequisites:** 16,35–36
- **Learning objective:** Select context-appropriate synchronization and prevent lifetime bugs.
- **Project mapping:** P08

**Detailed topics**

- Mutexes, spinlocks, rwlocks, atomic/refcount_t, completions, wait queues.
- memory barriers.
- SMP and IRQ-safe locking.
- RCU overview.
- lock ordering, lockdep and lifetime teardown.
- PREEMPT_RT caveats.

**Practical exercise and completion evidence:** Stress a shared kernel data structure from concurrent callers; explain locking and lifetime invariants.

#### Chapter 38 — Character Device Drivers and User–Kernel Interfaces

- **Hours:** 9 (6 non-project + 3 project)
- **Prerequisites:** 11–12,34,36–37
- **Learning objective:** Implement a bounded character driver and a documented user ABI.
- **Project mapping:** P08

**Detailed topics**

- dev_t, cdev, miscdevice, file_operations.
- open/read/write/release.
- copy_to_user/copy_from_user.
- ioctl UAPI design.
- blocking/nonblocking I/O, poll and wait queues.
- device nodes, permissions and cleanup.

**Practical exercise and completion evidence:** Complete Project 8: concurrent character-device queue and client with bounds, invalid-pointer and unload tests.

#### Chapter 39 — Linux Device Model, Platform Drivers and Device Tree Binding

- **Hours:** 9 (9 non-project + 0 project)
- **Prerequisites:** 27,34,37–38
- **Learning objective:** Explain and demonstrate device/driver matching and probe lifecycle.
- **Project mapping:** P09

**Detailed topics**

- struct device, device_driver and bus_type.
- kobject/sysfs.
- platform device/driver.
- OF matching.
- probe/remove.
- devm resources and deferred probe.
- supplier dependencies.
- device links.
- binding validation.

**Practical exercise and completion evidence:** Bind a lab platform driver to a documented synthetic device in QEMU; inspect sysfs and test unbind/rebind; no invented registers.

#### Chapter 40 — Interrupt Handling and Hardware Interaction

- **Hours:** 9 (9 non-project + 0 project)
- **Prerequisites:** 35–37,39
- **Learning objective:** Explain IRQ delivery and design safe interrupt-context work.
- **Project mapping:** P09

**Detailed topics**

- ARM64 GIC overview.
- Linux IRQ domain and IRQ numbers.
- request_irq/threaded IRQ.
- shared IRQ.
- hardirq context, acknowledge/mask.
- MMIO, ioremap and readl/writel.
- ordering.
- interrupt teardown.
- /proc/interrupts.

**Practical exercise and completion evidence:** Observe supported guest IRQ sources; use a supported simulated IRQ or documented board device for handler work; measure and explain latency limits.

#### Chapter 41 — Deferred Work, Kernel Timers and Asynchronous Processing

- **Hours:** 9 (9 non-project + 0 project)
- **Prerequisites:** 35,37,40
- **Learning objective:** Choose and synchronize asynchronous mechanisms including teardown.
- **Project mapping:** P09

**Detailed topics**

- Workqueues, delayed work, threaded IRQs.
- softirqs and tasklet legacy context.
- timers/hrtimers.
- completion and wait queues.
- scheduling vs IRQ constraints.
- cancellation and flush ordering.
- workqueue concurrency.

**Practical exercise and completion evidence:** Implement periodic work and cancellation; exercise removal during queued activity and show no post-teardown callback.

#### Chapter 42 — DMA, Cache Coherency and IOMMU Fundamentals

- **Hours:** 9 (9 non-project + 0 project)
- **Prerequisites:** 36–41
- **Learning objective:** Explain device-visible memory and select safe DMA ownership patterns.
- **Project mapping:** P09

**Detailed topics**

- CPU virtual/physical/DMA addresses.
- DMA masks.
- coherent vs streaming mappings.
- sync and ownership.
- scatter-gather.
- DMAengine overview.
- IOMMU/SMMU.
- barriers, descriptor rings and failure cleanup.

**Practical exercise and completion evidence:** Analyze a DMA-capable existing driver and map/unmap lifetimes; run only a supported DMA lab where available; otherwise produce a reviewed design with explicit untested hardware claims.

#### Chapter 43 — Bus Drivers, Peripheral Subsystems and Power Management

- **Hours:** 9 (7 non-project + 2 project)
- **Prerequisites:** 27,39–42
- **Learning objective:** Integrate peripheral resources using Linux subsystem APIs rather than ad hoc interfaces.
- **Project mapping:** P09

**Detailed topics**

- I2C/SPI device and controller roles.
- regmap.
- GPIO descriptors, pinctrl, clocks, regulators and resets.
- standard subsystem selection (IIO/hwmon/input).
- runtime PM and system sleep.
- wakeup.
- error and remove paths.

**Practical exercise and completion evidence:** Review an upstream driver and demonstrate supported emulated or physical peripheral integration; record resource and power dependencies.

#### Chapter 44 — Kernel Debugging, Performance, Reliability and Driver Integration

- **Hours:** 9 (5 non-project + 4 project)
- **Prerequisites:** 33–43
- **Learning objective:** Integrate a maintainable driver and validate it with reproducible evidence.
- **Project mapping:** P09

**Detailed topics**

- ftrace, trace-cmd, perf, dynamic debug.
- oops and stack decoding.
- lockdep, KASAN and KCSAN where supported.
- KUnit/kselftest.
- fault injection.
- profiling and latency.
- PREEMPT_RT overview.
- upstream patch review, stable ABI and security.

**Practical exercise and completion evidence:** Complete Project 9 with binding, asynchronous work, stress/teardown, trace evidence and a hardware-validation gap register.

## 5. Nine proposed core projects

All projects are newly designed and included in the 340-hour total. Start only after the prerequisite teaching has been completed; mapped earlier chapters prepare reusable components. Project dependency identifiers refer to completed projects, not merely reading. The final chapter for each project reserves the integration/acceptance work.

### P01 — Linux Diagnostic Collection and Automation Toolkit

- **Mapped chapters:** 02, 03, 04, 05, 06
- **Project dependencies:** None
- **Prerequisite checkpoint:** Complete relevant topics in Chapter 05 before its project work; complete all mapped chapters by final acceptance.
- **Embedded project hours:** 3 (Ch 05: 1h, Ch 06: 2h)
- **Scope:** Build a shell-based host diagnostic collector with timestamped resource, process, filesystem and build metadata; restrict access to outputs and avoid secrets.
- **Deliverables:** Script, README, test inputs, example report and failure matrix.
- **Acceptance criteria:** Runs without root for basic checks; handles spaces and unavailable commands, records errors and exits predictably.

### P02 — Portable C Utility and ARM64 Cross-Build Pipeline

- **Mapped chapters:** 05, 07, 08, 09, 10
- **Project dependencies:** P01
- **Prerequisite checkpoint:** Complete relevant topics in Chapter 08 before its project work; complete all mapped chapters by final acceptance.
- **Embedded project hours:** 4 (Ch 08: 1h, Ch 10: 3h)
- **Scope:** Build a modular C utility with Make or CMake, unit tests, native debug build and ARM64 cross-build; inspect ELF and dependencies.
- **Deliverables:** Source, build files, tool manifest, ELF reports and test logs.
- **Acceptance criteria:** Native tests pass; ARM64 ELF and target ABI verified; run using a compatible QEMU user-mode setup, or document why execution is deferred.

### P03 — Process Supervisor and Fault Recovery Service

- **Mapped chapters:** 11, 12, 13, 14
- **Project dependencies:** P02
- **Prerequisite checkpoint:** Complete relevant topics in Chapter 13 before its project work; complete all mapped chapters by final acceptance.
- **Embedded project hours:** 4 (Ch 13: 1h, Ch 14: 3h)
- **Scope:** Supervise child processes with bounded restarts, monotonic timeouts, log capture and clean signal-driven shutdown.
- **Deliverables:** Supervisor and worker source, lifecycle diagram, test harness and restart logs.
- **Acceptance criteria:** No zombies or leaked descriptors in tested cases; worker failure and timeout produce bounded restart behavior; shutdown reaps children.

### P04 — Concurrent Local Telemetry and IPC Framework

- **Mapped chapters:** 15, 16, 17, 18, 19
- **Project dependencies:** P02, P03
- **Prerequisite checkpoint:** Complete relevant topics in Chapter 18 before its project work; complete all mapped chapters by final acceptance.
- **Embedded project hours:** 5 (Ch 18: 2h, Ch 19: 3h)
- **Scope:** Build a bounded producer-consumer telemetry channel with shared memory or message queues, plus a UNIX-domain control endpoint; define ownership, versioning and recovery.
- **Deliverables:** C source, IPC layout, test harness, stress results and cleanup procedure.
- **Acceptance criteria:** Sequence and bounds checks pass; slow consumer, peer termination and restart are handled or safely rejected; IPC resources cleaned up.

### P05 — Event-Driven Automotive Gateway Service Demonstrator

- **Mapped chapters:** 14, 18, 19, 20, 21, 22
- **Project dependencies:** P03, P04
- **Prerequisite checkpoint:** Complete relevant topics in Chapter 21 before its project work; complete all mapped chapters by final acceptance.
- **Embedded project hours:** 5 (Ch 21: 2h, Ch 22: 3h)
- **Scope:** Create a foreground C service exchanging lab-defined telemetry over UNIX and TCP/UDP endpoints, with epoll, bounded queues, configuration, logging and supervision. No proprietary or safety-critical vehicle protocol claims.
- **Deliverables:** Service, client, service-unit example, protocol description, test and latency logs.
- **Acceptance criteria:** Handles partial frames, malformed inputs, reconnects, slow peers and graceful shutdown; records latency under a stated load.

### P06 — ARM64 U-Boot and Linux Boot Laboratory

- **Mapped chapters:** 23, 24, 25, 26, 27, 28
- **Project dependencies:** P02
- **Prerequisite checkpoint:** Complete relevant topics in Chapter 26 before its project work; complete all mapped chapters by final acceptance.
- **Embedded project hours:** 5 (Ch 26: 2h, Ch 28: 3h)
- **Scope:** Build compatible U-Boot and Linux 6.12 for QEMU virt, create a minimal initramfs, demonstrate direct and bootloader-mediated boot where configured, inspect DT and boot logs.
- **Deliverables:** Pinned source/configuration, commands, boot logs, DT inspection and troubleshooting record.
- **Acceptance criteria:** Boot to a shell through both documented paths; diagnose a controlled boot failure; explicitly state QEMU limitations.

### P07 — Custom Buildroot Automotive Linux Image

- **Mapped chapters:** 23, 24, 25, 26, 27, 28, 29, 30, 31, 32
- **Project dependencies:** P05, P06
- **Prerequisite checkpoint:** Complete relevant topics in Chapter 31 before its project work; complete all mapped chapters by final acceptance.
- **Embedded project hours:** 6 (Ch 31: 2h, Ch 32: 4h)
- **Scope:** Create a BR2_EXTERNAL tree and package Project 5 service; assemble a QEMU ARM64 image with rootfs, selected boot flow, kernel, DT and startup configuration.
- **Deliverables:** Defconfig, package, overlay, artifacts manifest, boot/smoke-test scripts, legal-info notes.
- **Acceptance criteria:** Clean build instructions and boot evidence; service starts and passes smoke tests; documented recovery path and version provenance.

### P08 — Linux Character Device and User-Space Diagnostics

- **Mapped chapters:** 33, 34, 35, 36, 37, 38
- **Project dependencies:** P07
- **Prerequisite checkpoint:** Complete relevant topics in Chapter 37 before its project work; complete all mapped chapters by final acceptance.
- **Embedded project hours:** 5 (Ch 37: 2h, Ch 38: 3h)
- **Scope:** Implement a software-only bounded character-device queue with blocking/nonblocking read, write, poll, synchronization and a diagnostic client.
- **Deliverables:** Kernel module, UAPI description, client, build and tests, lock/lifetime analysis.
- **Acceptance criteria:** Concurrent and invalid-input tests pass; handles interrupted waits and nonblocking behavior; unload only after safe resource release.

### P09 — Platform Driver Integration and Kernel Reliability Assessment

- **Mapped chapters:** 39, 40, 41, 42, 43, 44
- **Project dependencies:** P07, P08
- **Prerequisite checkpoint:** Complete relevant topics in Chapter 43 before its project work; complete all mapped chapters by final acceptance.
- **Embedded project hours:** 6 (Ch 43: 2h, Ch 44: 4h)
- **Scope:** Integrate a documented synthetic platform device in QEMU, bind a driver, implement bounded asynchronous work and validate probe/remove and recovery. Study IRQ/DMA and peripheral integration using supported models or physical hardware only.
- **Deliverables:** Driver, DT fragment, patch series, trace logs, stress results, review and hardware-gap matrix.
- **Acceptance criteria:** Binding, error paths, work cancellation and repeated unbind/rebind tested; no unsupported physical IRQ/DMA or safety claims.

## 6. Review milestones and progression

| Milestone | Evidence |
|---|---|
| After 10 | Native and cross builds, diagnosis and reproducible developer workflow (P01–P02). |
| After 22 | Robust concurrent service, IPC and network failure handling (P03–P05). |
| After 32 | Boot logs, custom image, service integration and recovery notes (P06–P07). |
| After 44 | Kernel module and driver evidence, trace and teardown tests, explicit hardware gaps (P08–P09). |

Do not mark a lab or project validated unless actual evidence is available. Use disposable VM disk images for destructive tests. Never connect experimental diagnostics or control software to a real vehicle without authorization and a controlled test setup. No demonstration establishes functional-safety or cybersecurity compliance.

## 7. Supplementary automotive specialization (outside core)

The following roadmap and eight supplementary projects are carried over from sections 22–23 of the master prompt, not counted as core projects or hours. Stage prerequisites are newly proposed below. Study after relevant core concepts; no extra project is mandatory for the core count. Exact specialization hours are not estimated.

| Stage | Core readiness |
|---|---|
| A | 01–10, 23–28 |
| B | 23–32 and P07 |
| C | 23–44 and P09; physical hardware where needed |
| D | 11–22 and P05; basic CAN/UDS |
| E | 23–32 and P07; threat modeling prerequisites |
| F | 15–17, 33–44 and P09 |
| G | 23–32 and P07; Git/build automation |
| H | Core complete; evidence from applicable A–G stages |


### Specialization stages A–H

#### Stage A — Automotive Linux Platform Architecture

**Focus:** Understand the architecture of an automotive Linux ECU and the responsibilities of the BSP/platform team.

Topics:
- Automotive ECU classes and software partitioning.
- SoC, board, boot chain, kernel, rootfs, services, middleware, and application boundaries.
- Boot-time, memory, power, thermal, storage, and availability budgets.
- Hardware/software interface documents and board bring-up plans.
- Functional-safety and cybersecurity boundaries.

Evidence:
- Produce a system context diagram, software architecture diagram, boot sequence, interface inventory, and engineering trade-off record for a representative automotive ECU.

#### Stage B — Yocto-Based Automotive Distribution Engineering

**Focus:** Build and maintain a customized Linux distribution.

Topics:
- BitBake, layers, recipes, append files, classes, machine/distro/image configuration.
- Kernel and Device Tree integration.
- systemd services and application packaging.
- Reproducibility, caching, SDK, licensing, CVE checks, SBOM, and release migration.

Evidence:
- Build a repeatable custom image for a supported ARM64/QEMU or physical target, add a custom service and package, generate an SDK, and document a clean rebuild.

#### Stage C — BSP, Kernel, and Peripheral Integration

**Focus:** Move from a working kernel to a maintainable platform.

Topics:
- U-Boot and kernel integration.
- Device Tree and driver binding.
- Peripheral bring-up and driver debugging.
- Kernel configuration and patch management.
- Power management, thermal controls, watchdog, storage, and network interfaces.

Evidence:
- Integrate and validate selected peripherals on QEMU or physical hardware, explain the driver/device-tree path, and maintain a reviewable patch series. Clearly label any hardware-dependent portions that cannot be validated in QEMU.

#### Stage D — Vehicle Networking and Diagnostics

**Focus:** Build a Linux vehicle gateway or connectivity service.

Topics:
- SocketCAN/CAN FD, Ethernet, TCP/UDP, DoIP, UDS, SOME/IP concepts.
- Routing, VLANs, firewalling, service discovery, packet capture, diagnostics.
- Gateway fault handling and network recovery.

Evidence:
- Demonstrate bidirectional communication between simulated CAN and Ethernet endpoints, diagnostic request handling, filtering, logging, and fault recovery. Use only documented or self-defined lab message formats.

#### Stage E — Secure Boot and OTA Lifecycle

**Focus:** Design a robust update and recovery path.

Topics:
- Chain of trust, signed artifacts, key management concepts, secure storage.
- A/B updates, update state machine, anti-rollback, interrupted update handling.
- OTA client/service integration, validation, recovery, audit logs, and security review.

Evidence:
- Implement a demonstrator update flow with signed artifacts, A/B or equivalent rollback-safe strategy, power-loss/fault injection, and a documented threat model. Clearly state what is simulated and what requires hardware security support.

#### Stage F — Performance, Real-Time, and Reliability

**Focus:** Measure and improve system behavior under realistic loads.

Topics:
- Boot-time analysis, scheduling, interrupt latency, PREEMPT_RT, CPU affinity.
- CPU/memory/I/O/network profiling.
- Watchdogs, stress tests, soak tests, and fault recovery.
- Thermal and power considerations.

Evidence:
- Establish baseline measurements, define measurable targets, apply a controlled optimization, and present before/after results with repeatable test conditions.

#### Stage G — Virtualization and Automated Platform Validation

**Focus:** Use virtual platforms to accelerate development and regression.

Topics:
- QEMU and KVM, virtual ECU concepts, containers, CI runners.
- Automated image builds, boot tests, smoke tests, update tests, and regression.
- Limits of simulation and the transition to HIL/physical target testing.

Evidence:
- Create a CI pipeline that builds an image, boots it in a virtual platform, runs automated tests, archives logs and artifacts, and reports failures.

#### Stage H — Production Readiness and Technical Leadership

**Focus:** Integrate platform engineering into a maintainable automotive product lifecycle.

Topics:
- Architecture/design reviews, technical risk analysis, requirements traceability.
- ASPICE awareness, ISO 26262 and ISO/SAE 21434 engineering context.
- UNECE R155/R156 context, vulnerability and SBOM management.
- Upstream strategy, vendor integration, release branches, long-term support, field diagnostics.
- Cross-functional collaboration with hardware, systems, cybersecurity, safety, validation, and application teams.

Evidence:
- Produce a production-readiness dossier containing architecture, build provenance, test evidence, security/update design, known limitations, maintenance plan, and unresolved risks.


### Supplementary projects A–H

#### Specialization Project A — Custom Yocto Automotive Linux Distribution

Build a custom ARM64 distribution with:
- A maintained Yocto release and compatible BSP or QEMU machine.
- A custom layer, application recipe, systemd service, and image configuration.
- Kernel configuration and Device Tree integration where supported.
- SDK generation and application cross-build.
- Reproducible build notes, license manifest, SBOM/CVE workflow, and build artifact archive.

Acceptance evidence:
- Clean rebuild instructions, successful image boot, service operation, package integration, build logs, and a documented layer/recipe design.

#### Specialization Project B — Automotive BSP and Board Bring-Up Package

Develop a BSP integration package for a selected supported target:
- Bootloader configuration and boot flow.
- Kernel configuration, Device Tree, and peripheral enablement.
- Storage, Ethernet, CAN (where supported), serial console, GPIO, and selected bus devices.
- Watchdog, power management, and recovery path.
- Hardware revision and manufacturing considerations.

Acceptance evidence:
- Boot logs, hardware/software interface matrix, configuration/patch set, test results, and a bring-up troubleshooting guide. Do not claim physical validation when only QEMU was used.

#### Specialization Project C — Linux Driver Integration and Diagnostics Suite

Implement or integrate a small set of appropriate drivers or kernel interfaces:
- Device Tree matching and driver binding.
- A platform or bus-attached device where suitable hardware exists.
- Interrupt/deferred work or DMA only where the hardware and use case justify it.
- User-space diagnostic utility and structured error reporting.
- Unit, integration, and fault-injection tests where feasible.

Acceptance evidence:
- Source and build files, design notes, locking/context analysis, test evidence, and debugging procedure. Do not invent hardware registers.

#### Specialization Project D — CAN/CAN FD to Automotive Ethernet Gateway

Develop a gateway service that:
- Uses SocketCAN for CAN/CAN FD input/output.
- Exchanges data with an Ethernet-side service using a documented lab protocol.
- Applies message filtering, routing, rate limiting, and error handling.
- Captures diagnostic data and supports controlled bus-off/recovery testing.
- Includes logging, configuration, service supervision, and automated tests.

Optional extensions:
- DoIP or UDS diagnostic routing.
- SOME/IP concepts or a standards-based implementation when a suitable stack is available.
- VLAN and firewall configuration.

Acceptance evidence:
- Architecture and data-flow diagrams, reproducible test setup, packet captures, fault tests, throughput/latency measurements, and security review.

#### Specialization Project E — Secure A/B OTA Update Demonstrator

Develop a robust update state machine with:
- Signed update artifacts and signature verification.
- A/B or equivalent rollback-safe update strategy.
- Update authorization and anti-rollback design.
- Interrupted-update and power-loss fault injection.
- Boot success confirmation, fallback, recovery, and audit logging.
- Threat model and security assumptions.

Acceptance evidence:
- State-machine diagram, test matrix, fault-injection results, recovery evidence, and explicit statement of simulated versus hardware-backed trust.

#### Specialization Project F — Automotive Linux Performance and Real-Time Assessment

Create a measurement-focused platform study:
- Baseline boot time, CPU, memory, storage, and network metrics.
- Scheduling and interrupt-latency experiments.
- PREEMPT_RT evaluation where supported.
- CPU affinity and isolation experiments.
- Stress, soak, and recovery tests.

Acceptance evidence:
- Repeatable test scripts, raw measurements, before/after analysis, and a report explaining trade-offs. Never claim hard real-time compliance from a limited lab.

#### Specialization Project G — QEMU/KVM Virtual ECU and CI Validation

Create a virtual platform workflow:
- QEMU-based ARM64 boot environment.
- Automated image build and deployment.
- Boot, service, networking, diagnostics, and update smoke tests.
- CI pipeline with archived logs and artifacts.
- Containerized build/test tooling where useful.

Acceptance evidence:
- Pipeline configuration, test reports, failure reproduction, artifact provenance, and a clear list of virtualized versus hardware-only tests.

#### Specialization Project H — Automotive Platform Security and Production Readiness Review

Perform an engineering review of a representative automotive Linux platform:
- Attack-surface inventory and trust boundaries.
- Secure boot and key lifecycle assumptions.
- Service permissions, capabilities, SELinux/AppArmor policy concepts.
- Update and rollback analysis.
- SBOM, CVE triage, logging/privacy, and recovery.
- Safety/security responsibility boundaries and unresolved risks.

Acceptance evidence:
- Threat model, architecture review, prioritized findings, remediation plan, traceable test evidence, and a production-readiness checklist.

### Role-dependent extensions (not core or additional counted projects)

- BSP/platform: physical board bring-up, vendor BSP maintenance, clock/power/reset dependencies, upstream patching.
- Gateway/telematics: SocketCAN/CAN FD, ISO-TP/UDS, DoIP, SOME/IP, Ethernet/VLANs, PTP/TSN concepts, connectivity recovery.
- Cockpit/infotainment: DRM/KMS, Wayland, ALSA, V4L2, GStreamer and AGL/Android Automotive architecture as relevant.
- ADAS/compute: camera/sensor data pipelines, DMA-BUF, accelerators, isolation, thermal and safety boundaries.
- Adaptive AUTOSAR: service-oriented architecture, execution management, communication, diagnostics and persistency integration; consult applicable specification versions.

Prioritize BSP, Yocto, drivers and gateway networking for an embedded C/RTOS/diagnostics engineer. Do not confuse broad familiarity with production experience.

## 8. Reference anchors and verification policy

These official reference anchors were used to check curriculum scope; this is not verification of every future command or code example. Verify version-sensitive APIs against exact selected releases when developing each chapter.

- [Linux 6.12 driver API](https://docs.kernel.org/6.12/driver-api/index.html)
- [Linux 6.12 core API](https://docs.kernel.org/6.12/core-api/index.html)
- [Linux 6.12 DMA mapping guide](https://docs.kernel.org/6.12/core-api/dma-api-howto.html)
- [Buildroot manual](https://buildroot.org/downloads/manual/manual.html) — moving reference; use selected release documentation.
- [QEMU ARM virt machine](https://www.qemu.org/docs/master/system/arm/virt.html) — moving reference; use selected release documentation.
- [U-Boot ARM QEMU board documentation](https://docs.u-boot.org/en/v2025.07/board/emulation/qemu-arm.html) — example version-specific reference, not a selected release.

Use the Linux man-pages project, POSIX specifications, GCC/binutils documentation, ARM documentation and selected hardware reference manuals during detailed chapter development.

## 9. Validation and approval

| Check | Result |
|---|---|
| Four original part titles and ranges | PASS — retained |
| Chapter count and consecutive numbering | PASS — 44, 01–44 |
| Unique chapter titles | PASS — 44 newly designed titles |
| Part-wise allocations | PASS — 50, 100, 85, 105 hours |
| Total hours | PASS — 340 hours (297 non-project + 43 project) |
| Core project count | PASS — exactly 9, P01–P09 |
| Prerequisites and project hour mapping | PASS — backward chapter references, valid project chapter mappings and earlier dependency completion |
| Automotive stages and projects | PASS — 8 + 8, outside core |
| Recovered original exact content | NOT CLAIMED — unavailable; newly designed replacement proposal |
| Execution of labs and builds | NOT PERFORMED — syllabus design only |
| User approval of V2.0 | PENDING |

**Approval gate:** Review and approve V2.0 before treating the new chapter and project definitions as frozen. Do not initialize a repository or develop any tutorial chapter or project without the appropriate explicit request.

