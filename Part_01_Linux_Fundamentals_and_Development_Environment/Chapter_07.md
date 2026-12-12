# Chapter 07 — C Compilation, Linking, ELF and Binary Analysis

**Professional Embedded Linux Engineering — Curriculum V2.0**  
Part 01: Linux Fundamentals and Development Environment | 5 hours (5 non-project, 0 project) | Prerequisite: Chapter 05 | Mapping: P02 | Status: Ready for Review, not approved.

Baseline: Ubuntu 24.04 LTS, Linux 6.12 LTS, C11, ARM64/AArch64, GCC, QEMU. The native lab uses GNU/Linux; its observed host is documented in Section 18. No target build is claimed.

## 1. Chapter introduction

An ECU application can compile successfully and still be impossible to deploy. The compiler may accept every translation unit while the linker cannot resolve an external symbol. The linker may produce a valid ELF executable whose interpreter is absent from the target root filesystem. A binary may even start and then fail because the installed shared library has a different ABI. These are different failure boundaries, requiring different evidence.

In a microcontroller project you may already inspect a map file and flash an image. Linux retains the object-file and linker concepts but adds virtual address spaces, executable file metadata, shared objects and a user-space dynamic loader. A Linux application normally does not own a fixed physical flash address. Its virtual mappings are established at execution time. This chapter builds the mental model needed for the later cross-compilation, root filesystem and kernel-module chapters.

## 2. Learning objectives

The curriculum objective is to explain and diagnose the path from C source to a Linux executable. By the end, you should be able to:

- Isolate preprocessing, compilation, assembly and linking failures.
- Trace a symbol from a declaration to an undefined reference, definition and relocation.
- Build an archive and a shared library; distinguish archive linkage from a fully static executable.
- Interpret ELF headers, sections, program headers and dynamic dependencies.
- Explain the loader's role and diagnose missing libraries without changing global system configuration.
- Preserve debug information and interpret disassembly, warnings and sanitizer evidence.

## 3. Prerequisites and conceptual foundation

Chapter 05 supplies the controlled development workspace and toolchain workflow. Assume strong C knowledge, including storage duration, declarations and definitions. Refresh these distinctions:

| Concept | Meaning |
|---|---|
| Translation unit | Preprocessed C source compiled as a unit |
| Object file | Machine code and metadata, usually not independently executable |
| Symbol | Named entity represented in object metadata, e.g. a function or data object |
| Relocation | Instruction to adjust a location according to symbol/address resolution |
| ABI | Binary-level contract: calling convention, data representation, register usage, object format and related rules |
| API | Source-level contract exposed to callers |

A header containing `int diag_classify(unsigned int count);` tells the compiler how to call the function. It does not supply the function's implementation. An implementation in a separate source file becomes available at link time or through dynamic linking. A source-compatible API can still have an incompatible binary ABI, e.g. if the layout of a structure passed across a shared-library boundary changes.

## 4. Engineering motivation and problem statement

Suppose a gateway team owns a diagnostic classification library while a platform team builds and packages the application. They need to release independent source revisions and diagnose integration failures. A single large source file would eliminate some external references but make reuse and independent testing harder. Separate compilation allows modular builds, faster incremental compilation and clear interfaces. Libraries package implementations for reuse.

The cost is that source correctness, link correctness and runtime compatibility are separate obligations. The platform engineer needs to identify which object defines a function, whether that object participates in the link, which architecture the binary targets, and what shared objects must exist at deployment. Rebuilding blindly or copying random libraries from a workstation obscures evidence and can create incompatible or insecure systems.

## 5. Theoretical fundamentals

### 5.1 Four stages of the toolchain

GCC is a driver coordinating stages; it is not just the C compiler proper. The preprocessor expands macros, includes headers and selects conditional compilation branches. The compiler front end checks C semantics and lowers the program into internal representations; optimization and target code generation produce assembly. The assembler encodes instructions into an object file and records unresolved address relationships. The linker combines objects and selected archive members, resolves references, lays out output and produces executable or shared-object metadata.

| Stop point | Command | Output | Typical failure |
|---|---|---|---|
| Preprocessing | `gcc -E main.c -o main.i` | Preprocessed C | Missing header |
| Compilation | `gcc -S main.i -o main.s` | Assembly | Type or syntax error |
| Assembly | `gcc -c main.s -o main.o` | Relocatable ELF | Invalid instruction |
| Linking | `gcc main.o diag.o -o app` | Executable ELF | Undefined reference |

`gcc -c main.c` normally performs the first three stages without linking. `gcc -### main.c diag.c -o app` prints the driver commands without executing them; `-v` prints information while executing. Exact internal programs and flags depend on GCC configuration. `-I` adds header search paths; `-L` adds link-time library search paths; `-lfoo` requests a library named foo according to linker search policy. None of these options installs a runtime dependency.

### 5.2 Symbols and linkage

External linkage allows declarations in distinct translation units to refer to the same entity. Internal linkage (e.g. file-scope `static`) restricts a name to its translation unit. This is unrelated to static library linking and only partly related to storage duration. A local automatic variable typically lives in a register or stack slot, possibly optimized away, not necessarily in the ELF symbol table.

`nm` uses codes including `T` for a global text symbol, `t` for local text, `U` for undefined, `D/d` for initialized writable data, `B/b` for zero-initialized storage and `R/r` for read-only data. Weak symbols may appear as `W` or `V` and related lowercase codes. These letters are a convenient summary, not the complete ELF binding/type/visibility model. Inspect `readelf -sW` for binding, type, visibility and section index. Optimizations, stripping and LTO can change what appears.

An undefined symbol in a relocatable object is normal. An unresolved required symbol in a final executable link is usually an error. Undefined dynamic symbols in a successfully linked executable can be normal if the runtime dependency supplies them. Two incompatible strong definitions of the same external name generally cause a multiple-definition error. Do not fix this by putting non-inline external function definitions into headers or enabling permissive linker switches. Declare in a header; define once in a source file. GCC 10 and later default to `-fno-common` for C, exposing accidental multiple tentative definitions across translation units.

### 5.3 Relocations

When compiling `main.c`, the compiler knows the function signature but not its final address. An instruction referring to `diag_classify` is emitted along with relocation metadata. The linker determines where the target resides and applies an architecture-specific relocation or produces a reference through a linkage mechanism. For position-independent code, some address resolution is intentionally left to runtime.

A useful conceptual formula for a PC-relative relocation is `S + A - P`: symbol address plus addend minus relocation place. Exact encoding, scaling and range depend on relocation type and architecture. x86-64 and AArch64 use different instruction encodings and relocation types; do not interpret an x86 disassembly as an ARM instruction trace. On AArch64 a direct branch may use `R_AARCH64_CALL26`; the linker may need a veneer if a target cannot be reached directly. The actual output depends on toolchain options and symbol binding.

### 5.4 Archives, shared libraries and static executables

An archive (`.a`) is a collection of objects with a symbol index, produced here by `ar rcs`. GNU ld normally extracts members to satisfy unresolved references when it encounters the archive. Thus consumer objects generally precede provider archives. Circular dependencies can require restructuring or GNU ld group options (`--start-group`, `--end-group`), which may increase link work. A shared library (`.so`) is an ELF object designed for runtime mapping; typically built using `-fPIC` and `-shared`.

| Property | Archive linkage | Shared linkage |
|---|---|---|
| Provider implementation | Selected members linked into consumer | Separate mapped ELF object |
| Updating provider | Rebuild/relink consumer | Compatible shared object may be replaced as part of controlled update |
| Runtime dependency on provider file | No | Yes |
| Resource trade-off | Code may be duplicated across distinct binaries | Read-only pages can be shared between processes |
| ABI management | Still matters at build integration | Also matters at runtime |

Linking `libdiag.a` does **not** imply all libraries are static; libc may still be dynamic. `gcc -static` requests static linkage of all ordinary link dependencies where available. A static PIE is another possible model. Static linking does not remove dependencies on kernel features, device files, configuration, or all potential runtime module loading. Static glibc programs can have feature-dependent NSS or dynamic-module caveats.

### 5.5 ELF structure

ELF (Executable and Linkable Format) describes objects, executables, shared objects and core files. The header identifies class (32/64 bit), endianness, machine, type, entry address and table locations. `ET_REL` is relocatable, `ET_EXEC` is a conventional executable, `ET_DYN` is used by shared objects and PIE executables. `ET_DYN` alone does not prove that a file is a library.

Sections group information for linking and inspection; segments describe runtime mapping. A segment can encompass multiple sections. The section header table is not generally needed to load an executable; program headers carry the information needed for mapping.

| Section | Typical contents |
|---|---|
| `.text` | Machine instructions |
| `.rodata` | Read-only constants |
| `.data` | Initialized writable static storage |
| `.bss` | Zero-initialized static storage, usually SHT_NOBITS |
| `.symtab`, `.strtab` | Full symbols and their names, when retained |
| `.dynsym`, `.dynstr` | Dynamic symbols and strings |
| `.rela.*` / `.rel.*` | Relocation records |
| `.debug_*` | DWARF debug information, normally not mapped for execution |

| Program header | Purpose |
|---|---|
| `PT_LOAD` | Map file bytes and zero-fill any remaining memory described by p_memsz |
| `PT_INTERP` | Path of program interpreter for dynamically loaded execution |
| `PT_DYNAMIC` | Dynamic-link metadata |
| `PT_GNU_STACK` | GNU stack permission declaration |
| `PT_GNU_RELRO` | Region intended to become read-only after relocations |

`p_filesz` and `p_memsz` can differ: zero-initialized storage occupies memory without requiring corresponding bytes in the file. Mapping is page-granular, with alignment constraints. Section flags are not a substitute for inspecting actual segment permissions.

### 5.6 Debug symbols and optimization

`-g` requests debug information, commonly DWARF. It can coexist with optimization; stepping through optimized code may appear nonlinear and variables may be unavailable. Use `-Og -g` as one debugging-oriented profile, and validate the actual release profile separately. `strip --strip-debug` removes debug information without necessarily removing all symbols; `--strip-all` is more aggressive. Runtime dynamic symbols required for linking must remain usable. Separate debug files, build IDs and matching source revisions allow field analysis without shipping large debug sections on the ECU.

### 5.7 Warnings and sanitizers

`-Wall -Wextra -Wpedantic` enable useful diagnostic sets, not all possible warnings. `-Werror` makes enabled warnings fatal; use it deliberately for owned code and record exceptions. `-Wconversion`, `-Wshadow` and `-Wstrict-prototypes` cover additional risks. UBSan instruments selected undefined-behavior checks; ASan detects classes of invalid memory access; TSan detects classes of data races. They require appropriate compiler/runtime support and typically increase resource consumption. TSan and ASan are generally separate builds. Passing a sanitizer run proves only that exercised paths did not trigger enabled checks; it is not a proof of absence of bugs.

## 6. Internal working

### 6.1 From link to process image

The Linux kernel handles executable loading, not the C compilation pipeline. For Linux 6.12, the ELF binary handler is in `fs/binfmt_elf.c` (`load_elf_binary`); the generic exec machinery is in `fs/exec.c`. The execution request replaces the calling process image on success, rather than creating a new PID. The kernel validates ELF metadata, arranges loadable mappings, sets up the new stack with arguments/environment and auxiliary vector, and chooses the initial instruction address. For an executable with `PT_INTERP`, control initially goes to the interpreter, not directly to `main`.

The dynamic loader (e.g. glibc ld-linux) maps required shared objects, performs relocations, resolves symbols according to its rules, applies protection changes and transfers control through application startup. C runtime startup code establishes the environment needed by C and calls `main`. The exact implementation is libc-dependent; musl-based Buildroot images are not interchangeable with glibc images.

The initial program counter for a statically linked executable goes to the ELF entry point, normally startup code rather than `main`. Executable mappings refer to virtual addresses. Demand paging can defer actual physical-page allocation or reads until needed; scheduler execution and page faults occur during startup and later operation. Read-only code pages may be shared, writable private mappings may diverge via copy-on-write.

### 6.2 Dynamic symbol resolution

The Global Offset Table (GOT) holds address-related entries used by position-independent code. The Procedure Linkage Table (PLT), where generated, provides call stubs for external functions. Some toolchain options bypass PLT stubs or resolve references differently. Lazy binding may defer some function resolution to first call; eager binding (`-Wl,-z,now` or supported loader settings) resolves those references at startup. This shifts latency and failure detection. RELRO and eager binding can reduce writable relocation-related attack surfaces. Neither is a replacement for memory-safe design.

### 6.3 glibc loader search

For a dependency name without a slash, glibc generally considers DT_RPATH if DT_RUNPATH is absent, then LD_LIBRARY_PATH (except secure-execution restrictions), then DT_RUNPATH, then the cache and default directories, subject to options and platform-specific paths. RUNPATH applies to direct dependencies of the object that owns it, not automatically to all descendants. A dependency containing a slash is interpreted as a pathname. `$ORIGIN` expands to the directory of the relevant object. Quote it in shell commands to prevent premature shell expansion.

`-L.` only tells the build linker where to find libraries. The lab uses a private directory and `$ORIGIN` RUNPATH to avoid installing files globally. On an ECU, choose a controlled, non-user-writable deployment location and validate actual rootfs packaging. Do not globally export LD_LIBRARY_PATH as a permanent fix.

## 7. Architecture and execution flow

```mermaid
flowchart TD
    A[C source and headers] --> B[Preprocessor]
    B --> C[Preprocessed translation unit]
    C --> D[Compiler]
    D --> E[Assembly]
    E --> F[Assembler]
    F --> G[Relocatable ELF object]
    G --> H[Linker]
    I[Objects and libraries] --> H
    H --> J[Executable ELF]
    J --> K[Kernel exec handler]
    K --> L[Dynamic loader if required]
    L --> M[C runtime startup]
    K --> M
    M --> N[main]
```

Figure 7.1 — Simplified build and execution path. The direct K-to-M edge represents execution without an interpreter; the ELF entry point is not necessarily `main`.

Follow one call to `diag_classify`: the header supplies the signature; the caller object has a reference; the provider object defines the symbol; the archive link resolves it into the executable, or the shared link records a runtime dependency; the loader resolves dynamic references if needed; the CPU executes the call using the target ABI. At no step should the application assume the host and target instruction sets or libc ABI are identical.

## 8. Practical embedded Linux use cases

**Gateway release integration.** An application built against a newer diagnostic `.so` is copied onto an older rootfs. Check `readelf -dW` for NEEDED and `readelf -VW` for symbol versions; compare provider exports using `nm -D`. Fix the image manifest and rebuild/test the compatible pair, not a symlink that merely hides an ABI mismatch.

**Telematics field crash.** The target stores a core dump and build identifier but not debug sections. Retrieve the exact executable, matching debug file and shared libraries from artifact storage. Use GDB offline; for PIE/shared objects, account for runtime load addresses rather than passing raw runtime addresses directly to `addr2line`. Preserve user privacy and access controls for dumps.

**BSP architecture mismatch.** A developer deploys a native x86-64 binary to AArch64. `readelf -hW` identifies the mismatch without running the file. Rebuild with the approved target toolchain and sysroot. An existing file returning ENOENT at execution can instead mean its ELF interpreter is missing; inspect `readelf -lW` and the target rootfs.

## 9. Complete code and command examples

The synthetic diagnostic threshold is intentionally simple so that build and binary evidence, not application complexity, is the focus. Source files are included under `Chapter_07_work/` in the ZIP. No actual vehicle DTC semantics are implied.

### `diag.h`

```c
#ifndef DIAG_H
#define DIAG_H
int diag_classify(unsigned int count);
#endif
```

### `diag.c`

```c
#include "diag.h"
/* Synthetic threshold, not an OEM diagnostic definition. */
static const unsigned int threshold = 3U;
int diag_classify(unsigned int count)
{
    return count >= threshold ? 1 : 0;
}
```

### `main.c`

```c
#include <stdio.h>
#include <stdlib.h>
#include "diag.h"
int main(void)
{
    if (diag_classify(2U) != 0 || diag_classify(3U) != 1) {
        return EXIT_FAILURE;
    }
    if (puts("diagnostic threshold: PASS") == EOF) {
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
}
```

### 9.1 Build and run manually

On the Ubuntu development host, install `build-essential` and `binutils` using the package-management workflow in Chapter 03 if they are absent. Installation changes host packages and requires appropriate authorization. The following build commands need no elevated privileges. Work in a fresh private directory containing the three source files.

```bash
flags=(-std=c11 -Wall -Wextra -Wpedantic -Werror -Wconversion -Wshadow -Wstrict-prototypes -g -O0)
gcc "${flags[@]}" -E main.c -o main.i
gcc "${flags[@]}" -S main.i -o main.s
gcc -c main.s -o main.o
gcc "${flags[@]}" -c diag.c -o diag.o
nm main.o diag.o
readelf -rW main.o
objdump -dr main.o
```

Expected: main.o has `U diag_classify` and diag.o has `T diag_classify`; the relocation table and disassembly identify unresolved calls. Addresses and relocation kinds vary. Now intentionally omit the provider:

```bash
gcc main.o -o broken
```

This command is expected to fail (run separately if using `set -e`). The actual native diagnostic included `undefined reference to 'diag_classify'` (quotation style varies). Fix it by supplying the provider:

```bash
ar rcs libdiag.a diag.o
gcc main.o ./libdiag.a -Wl,-Map,archive.map -o app_archive
./app_archive
```

`r` inserts/replaces archive members, `c` creates the archive without the usual creation diagnostic, and `s` writes an index. `-Wl,` forwards comma-separated arguments to the linker. The map is a build artifact showing placement and symbol resolution. The expected application output is `diagnostic threshold: PASS`. Try `gcc libdiag.a main.o -o wrong_order` separately: GNU ld in the tested environment fails because the archive was searched before the consumer reference was known.

### 9.2 Shared library and runtime failure

```bash
gcc "${flags[@]}" -fPIC -c diag.c -o diag.pic.o
gcc -shared -Wl,-soname,libdiag.so.1 -Wl,-z,defs diag.pic.o -o libdiag.so.1
ln -s libdiag.so.1 libdiag.so
gcc main.o -L. -ldiag -Wl,-rpath,'$ORIGIN' -Wl,-Map,shared.map -o app_shared
./app_shared
readelf -dW app_shared
readelf -lW app_shared
```

`-fPIC` generates position-independent code; SONAME identifies the runtime library interface; `-z defs` rejects unresolved required references when creating this shared object. The unversioned symlink is for link-time discovery; the runtime dependency is the SONAME. In a real package one may use a full versioned file and separate SONAME symlink. Here the actual file is the SONAME. `-rpath` produced RUNPATH on the tested GNU linker; inspect the tag rather than assuming all linkers behave the same.

In this private lab only, temporarily rename `libdiag.so.1` to `libdiag.hidden`, run `./app_shared` (expected failure), and restore it immediately. Do not rename system libraries. The test harness automates restoration and removes its private workspace on exit.

### 9.3 Inspect binaries

```bash
readelf -hW app_shared
readelf -SW app_shared
readelf -lW app_shared
readelf -dW app_shared
readelf -sW diag.o
nm -D libdiag.so.1
objdump -dr main.o
objdump -d app_shared
size app_archive app_shared
```

`-W` avoids abbreviated columns; `-h` shows ELF header, `-S` sections, `-l` segments, `-d` dynamic entries, `-s` symbols, `-r` relocations. `objdump -dr` combines disassembly and relocations. `nm -D` shows dynamic symbols. `size` summarizes selected section sizes, not actual resident memory. `ldd` may be convenient for trusted local binaries, but do not use it on untrusted executables; `readelf -dW` inspects direct dependencies without executing the file and does not establish the full transitive resolved dependency graph.

### 9.4 Separate debug artifacts and fully static linkage

```bash
objcopy --only-keep-debug app_archive app_archive.debug
cp app_archive app_stripped
strip --strip-debug app_stripped
objcopy --add-gnu-debuglink=app_archive.debug app_stripped
readelf -SW app_stripped
./app_stripped
gcc -static main.o ./libdiag.a -o app_full_static
readelf -lW app_full_static
```

These operations modify only private copies. Static archives for the C runtime must be available for the final command. The fully static build was successful in the tested environment; absence of PT_INTERP was checked. Debugger retrieval of the separate debug file was not tested because GDB is unavailable.

### 9.5 Automated validation

From the extracted package root:

```bash
bash Chapter_07_work/lab.sh
```

The harness creates a private temporary directory, copies sources, validates both intentional link failures, tests archive and shared builds, verifies NEEDED and missing-library recovery, checks debug-section removal, runs UBSan and attempts a full static build. It prints actual tool versions and ELF evidence. A missing optional static runtime is reported as SKIP. All other required checks must pass. Expected final line: `PASS: Chapter 07 compilation, linking and ELF laboratory`.

## 10. Logical code explanation

The include guard in diag.h prevents duplicate processing in one translation unit. The function declaration is the public interface. diag.c includes its own header so mismatched signatures are diagnosed at compile time. `static const` makes the threshold a read-only C object with internal linkage; its physical placement or existence as a distinct symbol is an implementation detail. The comparison operates entirely on unsigned values and returns an int representing false/true. main.c tests both sides of the threshold and checks the result of `puts`; it returns a standard success/failure status. The code has no heap allocations or explicit file descriptors to release.

The harness uses a Bash array to preserve compiler argument boundaries, `set -euo pipefail` to catch unexpected failures, and explicit `if` branches for expected failures. `mktemp -d` isolates generated artifacts and an EXIT trap cleans up. The test removes loader override variables to reduce dependence on workstation state. It assumes a trusted GNU/Linux host and trusted PATH, not an adversarial execution environment. It uses output assertions rather than assuming successful compilation implies correct behavior. For further analysis, perform manual builds in a retained workspace or redirect the harness output to a log; its temporary map files are intentionally deleted.

## 11. Technical diagrams and illustrations

![Conceptual ELF sections and segments](../Images/Part_01/ch07_elf.svg)

Figure 7.2 — Illustrative mapping of sections into runtime segments, not an exact output from a particular linker. Debug sections are normally not mapped. The writable segment includes initialized bytes and zero-filled storage. Page alignment and RELRO can create additional mapping boundaries. Use `readelf -lW` to inspect the actual section-to-segment mapping rather than inferring it from this figure.

## 12. Debugging and failure analysis

| Symptom | Evidence to collect | Likely cause | Correction and regression |
|---|---|---|---|
| Header not found | `gcc -E`, include flags | Incorrect include path or missing dependency | Fix build inputs; clean build |
| Undefined reference | `nm` consumer/provider, link command, map | Missing object, wrong archive order, hidden or misspelled symbol | Correct linkage; test final executable |
| Multiple definition | `nm` on all candidate objects | Header definition or duplicated object | Single definition; rebuild all consumers |
| Wrong ELF class / architecture | `readelf -hW` | Mixed toolchains | Rebuild using correct sysroot and compiler |
| Existing app cannot execute | `readelf -lW`, inspect target interpreter | Missing interpreter or invalid executable | Package matching loader or rebuild |
| Shared library not found | `readelf -dW`, trusted loader diagnostics | Missing SONAME file or wrong path | Fix package and runtime search policy |
| Symbol version not found | `readelf -VW`, provider exports | Runtime ABI mismatch | Align SDK/sysroot and target image |
| Crash after library update | Exact binaries, core, ABI diff | Layout/calling convention or semantic incompatibility | Restore compatible pair; add ABI and functional regression tests |

For trusted test binaries, `LD_DEBUG=libs,reloc ./app_shared` requests glibc loader diagnostic output; it can be verbose and expose paths. `strace -e trace=execve,openat,mmap,mprotect ./app_shared` can reveal file lookup and mapping operations if strace is installed and tracing permitted. Neither command was executed in the automated lab. If debugging a PIE address, obtain its load bias from a debugger or mapping evidence; then use the corresponding object-relative address for offline symbolization. Preserve exact toolchain version, link command, executable hashes, shared-object versions and error logs before making changes.

## 13. Performance and resource analysis

File size, virtual size, resident size and proportional set size answer different questions. Debug sections increase artifact/storage size but normally not executable mappings. A large BSS may barely affect file size but consume memory when written. Shared library text can be physically shared across processes; writable data is typically private per process. Separate static executables may duplicate library text, although multiple instances of the same executable can share its read-only pages.

Dynamic relocations and dependency discovery contribute to startup work. Lazy binding can move some cost to the first call, undesirable in latency-sensitive paths. Eager binding trades initial latency for earlier resolution. Optimization changes instruction count, code size, cache behavior and debugging fidelity; `-Os` and `-O2` should be evaluated with representative workloads rather than assumed superior. Compare `size`, `stat`, `/proc/PID/smaps_rollup`, and repeated startup measurements on a representative target. The lab contains no latency benchmark; its small process exits too quickly for reliable interactive RSS inspection. Use a controlled long-running workload for memory experiments, record cold/warm cache conditions, and report distributions rather than one timing observation.

## 14. Security, reliability and production considerations

Use toolchain hardening appropriate to the target: PIE, stack protection, RELRO, non-executable stack and libc fortification where supported. Inspect actual ELF properties and configuration; no single flag guarantees security. Example profile for an optimized glibc host build (review target support first): `-O2 -fstack-protector-strong -D_FORTIFY_SOURCE=2 -fPIE` with link options `-pie -Wl,-z,relro,-z,now`. This profile is illustrative, not part of the executed tests. Avoid writable runtime search directories and privileged execution of lab binaries. Do not indiscriminately strip debug artifacts; archive them securely by build identity. Treat symbol versions and SONAME changes as interface management. Keep the SDK and image release aligned, track third-party libraries and licenses, and test rollback of compatible application/library sets. A successful host build does not establish functional safety or production qualification.

## 15. Common mistakes and engineering best practices

- Confusing include and link errors: headers declare interfaces, objects implement them. Inspect each stage separately.
- Using `ld` directly for ordinary C applications without accounting for CRT and libc: prefer the GCC driver unless deliberately building a custom environment.
- Assuming `-L` fixes runtime lookup: inspect NEEDED and RUNPATH instead.
- Treating `ET_DYN` as always a library: inspect entry, interpreter and dynamic flags together.
- Treating `nm` output as a complete ABI report: examine types, layout contracts, visibility, versions and calling convention.
- Silencing warnings or undefined references to force a build: diagnose root cause and retain regression tests.
- Deploying a host binary to a target or mixing libc versions: inspect machine and interpreter before deployment.
- Assuming all sanitizers or all static libraries are available on every target: record toolchain capabilities and use separate validated profiles.

## 16. Hands-on exercises and labs

1. **Stage isolation:** add a deliberately missing include to a private source copy, then a syntax error. Identify the first failing stage. Acceptance: show command, nonzero status and correction for each.
2. **Symbol tracing:** use `nm`, `readelf -sW` and `objdump -dr` to locate consumer and provider. Acceptance: explain one relocation without confusing its offset with final address.
3. **Archive order:** reproduce the two orderings in Section 9 and inspect the successful map. Acceptance: explain why the order changes GNU ld behavior.
4. **Runtime dependencies:** reproduce the missing-library failure and restore the private library. Acceptance: identify SONAME, RUNPATH and interpreter from ELF metadata, and show successful recovery without global installation.
5. **Debug artifacts:** create a separate debug file and compare section tables and executable behavior. Acceptance: identify debug sections removed from the executable, preserve matching debug file, and explain why an optimized build complicates debugging.
6. **Design challenge:** propose an ARM64 diagnostic service deployment with SDK, libc, SONAME, release/debug artifacts, memory and update constraints. Acceptance: a build/deployment checklist that distinguishes host observations from target verification. Do not assume an ARM64 toolchain is installed; Chapter 10 covers cross-compilation in depth.

P02 preparation: retain the source revision, compiler flags, executable architecture, direct dependencies and validation log. The curriculum allocates no P02 project hours to Chapter 07; the complete project is not started here.

## 17. Interview and design questions

### Q1. Why can every C file compile while the final build fails?
Each translation unit is checked independently. External declarations permit calls without definitions in that unit. The link must resolve required symbols from objects or libraries; an omitted provider causes failure despite valid C syntax.

### Q2. How does an archive differ from a shared object?
An archive contains object members selected during linking. A shared object is separately mapped at runtime and normally appears through a dynamic dependency. Archive linkage of one provider does not imply a fully static executable.

### Q3. Why does archive order matter?
GNU ld ordinarily scans archives at their command-line position, extracting members for unresolved references known then. A later consumer may introduce references after the provider has been scanned. Place consumer before provider or handle cycles deliberately.

### Q4. What does a relocation record describe?
It specifies how to adjust a location using symbol/address information and an architecture-specific operation. Relocation may happen during static linking or runtime loading. It is not simply a list of physical addresses.

### Q5. Why are sections and segments different?
Sections organize object contents for linking and inspection. Program headers describe mappings and other execution information. Several sections can occupy one load segment; nonloaded debug sections can be absent from runtime memory.

### Q6. Why can a file exist but execution report not found?
For a dynamically linked ELF, the kernel must also open its specified interpreter. If that path is absent, exec can report ENOENT. Check PT_INTERP and rootfs contents. Scripts with missing interpreters exhibit a similar class of symptom.

### Q7. Is a shared library ABI stable if the header still compiles?
Not necessarily. Changes to structure layout, calling convention, symbol versions, ownership or behavior can break binaries. Coordinate versioning and test old/new combinations as supported by the release contract.

### Q8. Why not use the same binary on x86-64 and ARM64?
Instructions, ELF machine identifiers, relocations and ABI details differ. Source portability is not binary portability. Compile using the correct target toolchain and compatible sysroot.

### Q9. Does stripping improve runtime memory consumption?
Removing nonloaded debug sections principally reduces artifact size, not mapped runtime memory. It can affect storage and transfer costs. Preserve separate debug files and measure actual mappings.

### Q10. Does a successful UBSan run prove code is safe?
No. It detects selected categories on executed paths. Unexecuted branches, unsupported checks, data races and system integration faults may remain. Combine warnings, static analysis, appropriate sanitizers, tests and review.

## 18. Chapter summary and knowledge assessment

The key distinction is the boundary at which evidence is generated: C diagnostics at compilation, unresolved references and layout at linking, interpreter and dependency resolution at execution. ELF allows these boundaries to be inspected without running an unknown binary. Archive and shared linkage solve different deployment problems. Debug artifacts and test evidence are release assets rather than optional development leftovers.

Knowledge assessment: given a binary and a rootfs, identify its architecture, interpreter, direct dependency names, likely search policy and available debug information. Given a failed link, identify the missing provider and explain one relocation. Given a proposed library update, describe compatibility, rollback and verification evidence. Complete the six exercises before claiming practical competency.

### Validation report

| Item | Result |
|---|---|
| Curriculum title, prerequisite, hours, mapping and topics | Checked against supplied V2.0 file |
| Bash syntax and native C11 strict warnings | Passed |
| Missing symbol and wrong archive order | Expected failures observed |
| Archive and shared executions | Passed |
| Dynamic dependency and missing library recovery | Passed |
| ELF header, program header, relocation, symbol, disassembly inspection | Executed; output in validation.log |
| Separate debug file and stripped execution | Passed |
| UBSan | Passed for exercised paths |
| Fully static link and absence of PT_INTERP | Passed |
| GDB, strace, LD_DEBUG and hardening profile | Not executed |
| Ubuntu 24.04 / Linux 6.12 / ARM64 / QEMU | Not executed |
| Physical ECU and performance qualification | Not performed |
| Mermaid | Manually reviewed, parser unavailable |

Actual environment: Debian 13 (trixie), x86-64, Linux 6.18.64, GCC 14.2.0, GNU binutils 2.44. The supplied validation log records actual outputs, including two ET_DYN PIE executables, archive application's libc.so.6 dependency, shared application's libdiag.so.1 and libc.so.6 dependencies, and `$ORIGIN` RUNPATH. Native results are not target verification. No curriculum or earlier approval status has been changed.

### References

- GCC, [Overall options](https://gcc.gnu.org/onlinedocs/gcc/Overall-Options.html), [Link options](https://gcc.gnu.org/onlinedocs/gcc/Link-Options.html) — online manuals consulted; toolchain-specific output verified with GCC 14.2.0.
- GNU binutils, [Binary utilities](https://www.sourceware.org/binutils/docs/binutils.html) — readelf, nm, objdump, ar, objcopy, strip.
- Linux man-pages, [ld.so(8)](https://www.man7.org/linux/man-pages/man8/ld.so.8.html) — glibc loader semantics.
- Linux 6.12 source, `fs/binfmt_elf.c` and `fs/exec.c` — source navigation pointers; individual functions not audited in this chapter.
- [GCC instrumentation options](https://gcc.gnu.org/onlinedocs/gcc/Instrumentation-Options.html) — supplementary reading for sanitizers and hardening.

**End of Chapter 07. Ready for review; Chapter 08 not started.**
