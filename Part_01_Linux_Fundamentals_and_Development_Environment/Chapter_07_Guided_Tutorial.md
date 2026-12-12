# Chapter 07 — C Compilation, Linking, ELF and Binary Analysis
## Beginner-to-advanced guided tutorial

Read alongside the [professional chapter](Chapter_07.md). The five-hour allocation, Chapter 05 prerequisite and P02 mapping are unchanged. Additional practice is optional. Use an ordinary Linux account, Bash and GNU tools in a private workspace. Ubuntu 24.04, Linux 6.12, C11 and ARM64 remain the curriculum baselines. Native builds do not establish target compatibility.

## 1. Why learn the compilation pipeline?

A gateway application can compile but fail to link, or link but fail to start on the ECU. The first failure might be a missing header, the second a missing function definition, the third a missing runtime library. Each requires different evidence. A header is an interface declaration, not necessarily the implementation. Separate compilation allows teams to maintain independent modules.

## 2. Your first multi-file program

Download [diag.h](../Chapter_07_work/diag.h), [diag.c](../Chapter_07_work/diag.c) and [main.c](../Chapter_07_work/main.c) into the same new directory. The original synthetic diagnostic threshold is three events; it is not an OEM DTC definition.

```c
/* diag.h */
#ifndef DIAG_H
#define DIAG_H
int diag_classify(unsigned int count);
#endif
```

The guard prevents repeated header processing in a translation unit. The prototype declares the function's argument and return types.

```c
/* diag.c */
#include "diag.h"
static const unsigned int threshold = 3U;
int diag_classify(unsigned int count)
{
    return count >= threshold ? 1 : 0;
}
```

Including the module's own header checks signature consistency. File-scope static gives threshold internal linkage; const prevents modification through that object. 3U is unsigned. The conditional operator returns 1 when the comparison is true, otherwise 0.

```c
/* main.c */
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

main tests both sides of the boundary; || short-circuits if its left operand is true. Failed checks return failure. puts writes a line and checks its immediate result; buffered output can still fail later. Expected trace: classify(2)=0, classify(3)=1, print PASS and return success.

## 3. Four stages: observe each intermediate artifact

![Figure 7.1 — C compilation and linking stages.](../Images/Part_01/ch07_beginner_stages.svg)

*Figure 7.1 — C compilation and linking stages.*


```bash
gcc -std=c11 -E main.c -o main.i
gcc -std=c11 -Wall -Wextra -Wpedantic -Werror -O0 -g -S main.i -o main.s
gcc -c main.s -o main.o
gcc -std=c11 -Wall -Wextra -Wpedantic -Werror -O0 -g -c diag.c -o diag.o
gcc main.o diag.o -o app
./app
```

Stop on unexpected failure. -E preprocesses includes and macros; -S emits assembly; -c produces an object without linking; -o names the output. GCC is the driver coordinating these stages. -Wall, -Wextra and -Wpedantic enable diagnostic classes, not every possible warning; -Werror makes enabled warnings fatal. -O0 minimizes optimization; -g requests debugging information. Expected output: diagnostic threshold: PASS. Inspect main.i and main.s as text; use file and readelf for binary objects. A translation unit is preprocessed C source.

## 4. Symbols and the deliberate linker failure

![Figure 7.2 — Declaration, undefined reference and provider definition.](../Images/Part_01/ch07_beginner_symbols.svg)

*Figure 7.2 — Declaration, undefined reference and provider definition.*


```bash
nm main.o diag.o
readelf -sW diag.o
gcc main.o -o broken
```

The last command is intentionally expected to fail; run separately without errexit. main.o normally contains U diag_classify; diag.o contains T diag_classify. U denotes undefined in that object, T global text, t local text, D initialized writable data, B zero-initialized storage, R read-only data. Optimization and stripping change symbol visibility. Undefined references in relocatable objects are normal; a missing required definition at final link usually fails.

Correct with gcc main.o diag.o -o app. Declare in headers and define once in a source file. API is a source-level contract; ABI includes calling convention, layout, representation and symbol compatibility.

## 5. Relocation and address resolution

![Figure 7.3 — Relocation connects a reference to its resolved target.](../Images/Part_01/ch07_beginner_relocation.svg)

*Figure 7.3 — Relocation connects a reference to its resolved target.*


```bash
readelf -rW main.o
objdump -dr main.o
```

The caller knows the signature but not the final address. Relocation metadata describes how the linker adjusts a location. A conceptual PC-relative formula is S+A-P, symbol address plus addend minus relocation place. Example: 0x1100 + 0 - 0x1000 = 0x100. Exact encoding, scaling, addend and range depend on relocation type. AArch64 may use R_AARCH64_CALL26 for a direct call; native x86-64 output differs. Do not confuse an object offset with a physical address.

## 6. Static archives and shared libraries

![Figure 7.4 — Archive member extraction and consumer-before-provider order.](../Images/Part_01/ch07_beginner_archive.svg)

*Figure 7.4 — Archive member extraction and consumer-before-provider order.*


```bash
ar rcs libdiag.a diag.o
gcc main.o ./libdiag.a -Wl,-Map,archive.map -o app_archive
./app_archive
```

ar r inserts/replaces members, c creates quietly, s writes the symbol index. -Wl forwards arguments to the linker. The map provides layout and symbol evidence. Ordinary GNU ld typically searches an archive at its command-line position. Try gcc ./libdiag.a main.o -o wrong_order separately; the original lab observed failure. Other linker policies can differ. Archive linkage of diag does not mean libc is also static.

![Figure 7.5 — Shared dependency and runtime resolution.](../Images/Part_01/ch07_beginner_shared.svg)

*Figure 7.5 — Shared dependency and runtime resolution.*


```bash
gcc -std=c11 -Wall -Wextra -Wpedantic -Werror -g -O0 -fPIC -c diag.c -o diag.pic.o
gcc -shared -Wl,-soname,libdiag.so.1 -Wl,-z,defs diag.pic.o -o libdiag.so.1
ln -s libdiag.so.1 libdiag.so
gcc main.o -L. -ldiag -Wl,-rpath,'$ORIGIN' -o app_shared
./app_shared
readelf -dW app_shared
```

-fPIC generates position-independent code. -shared creates a shared object; SONAME names the runtime dependency; -z defs rejects unresolved required references when creating this provider. The unversioned symlink supports link-time discovery. -L adds link search paths, -l selects a library. Quote $ORIGIN so the loader, not Bash, expands it. Inspect actual dynamic tags rather than assuming RUNPATH. Temporarily hiding the private libdiag.so.1 demonstrates a runtime failure; restore it immediately. Never alter system libraries. The supplemental harness isolates this experiment.

## 7. ELF header, sections and segments

![Figure 7.6 — Illustrative ELF sections and runtime mapping.](../Images/Part_01/ch07_beginner_elf.svg)

*Figure 7.6 — Illustrative ELF sections and runtime mapping.*


```bash
readelf -hW app_shared
readelf -SW app_shared
readelf -lW app_shared
readelf -dW app_shared
```

-h shows header, -S sections, -l program headers, -d dynamic metadata, -W wide columns. ELF identifies class, endianness, machine, type and entry. ET_REL denotes relocatable; ET_EXEC conventional executable; ET_DYN shared objects or PIE executables. ET_DYN alone does not identify a library.

| Section | Typical contents |
|---|---|
| .text | Instructions |
| .rodata | Read-only constants |
| .data | Initialized writable static storage |
| .bss | Zero-initialized static storage |
| .symtab / .strtab | Symbols and strings |
| .dynsym / .dynstr | Dynamic symbols and names |
| .rel.* / .rela.* | Relocations |
| .debug_* | Debug information |

Sections serve linking and inspection; program headers describe runtime mapping. PT_LOAD maps bytes; PT_INTERP names an interpreter; PT_DYNAMIC describes dynamic metadata. PT_GNU_STACK and PT_GNU_RELRO convey protection-related information. Inspect actual segment flags, not just section names.

![Figure 7.7 — File-backed bytes and zero-filled mapped extent.](../Images/Part_01/ch07_beginner_bss.svg)

*Figure 7.7 — File-backed bytes and zero-filled mapped extent.*


A simplified writable segment containing 4 KiB initialized data and 12 KiB zero-fill has p_filesz=4 KiB and p_memsz=16 KiB. Real alignment and sections vary. This is not a prediction of RSS or physical allocation; demand paging can defer residency.

## 8. Executable loading and dynamic linking

![Figure 7.8 — From execution request to main.](../Images/Part_01/ch07_beginner_loader.svg)

*Figure 7.8 — From execution request to main.*


The shell normally creates a child and requests exec. Successful exec replaces a process image without itself creating a PID. The kernel validates ELF, maps loadable segments and prepares arguments, environment and auxiliary vector. With PT_INTERP, initial control goes to the interpreter. The loader maps dependencies and performs relocations, then transfers through C startup to main. Without an interpreter, the kernel enters the executable entry point. That point is normally startup code, not main. Linux 6.12 source navigation: fs/binfmt_elf.c and fs/exec.c.

![Figure 7.9 — Conceptual PLT/GOT dynamic-call mechanism.](../Images/Part_01/ch07_beginner_got_plt.svg)

*Figure 7.9 — Conceptual PLT/GOT dynamic-call mechanism.*


GOT holds address-related entries; PLT, where generated, supplies call stubs. Lazy binding can resolve some functions at first call; eager binding shifts work to startup. Compiler/linker options can alter the path. RELRO and eager binding can reduce writable relocation-related attack surface, not guarantee security.

## 9. Diagnose runtime library search failures

![Figure 7.10 — Simplified glibc dependency search.](../Images/Part_01/ch07_beginner_search.svg)

*Figure 7.10 — Simplified glibc dependency search.*


For names without slash, glibc generally checks RPATH if RUNPATH is absent, permitted LD_LIBRARY_PATH, RUNPATH, cache and defaults, subject to flags and platform/security rules. RUNPATH applies to direct dependencies of the owning object, not automatically all descendants. Dependencies containing slash are pathnames. $ORIGIN expands to the relevant object's directory. musl and other loaders differ.

Inspect readelf -hW for machine, -lW for interpreter, -dW for NEEDED/RUNPATH, -VW for symbol version information. An existing executable can return ENOENT if its interpreter is absent. Never symlink an unrelated library to conceal ABI mismatch. Use readelf for unknown executables, not ldd; direct NEEDED tags do not establish the complete resolved dependency graph.

## 10. Debug information, disassembly and sanitizers

![Figure 7.11 — Separate debug artifacts from deployment copies.](../Images/Part_01/ch07_beginner_debug.svg)

*Figure 7.11 — Separate debug artifacts from deployment copies.*


```bash
objcopy --only-keep-debug app_archive app_archive.debug
cp app_archive app_stripped
strip --strip-debug app_stripped
objcopy --add-gnu-debuglink=app_archive.debug app_stripped
./app_stripped
readelf -SW app_stripped
```

Work on private copies and archive matching artifacts. Debug sections normally are not mapped, so stripping does not reduce RAM by the same amount as file size. -g can coexist with optimization; optimized variables may be unavailable. UBSan detects selected undefined behavior, ASan classes of memory errors and TSan data races. ASan and TSan generally require separate builds. Passing exercised tests does not prove absence of defects.

## 11. Integrated laboratory and automotive troubleshooting

![Figure 7.12 — Distinguish failure boundaries before choosing a fix.](../Images/Part_01/ch07_beginner_triage.svg)

*Figure 7.12 — Distinguish failure boundaries before choosing a fix.*


Download [beginner_lab.sh](../Chapter_07_work/beginner_lab.sh) alongside all three source files. Run bash beginner_lab.sh in a trusted GNU/Linux environment. This supplemental harness tests missing provider and wrong archive order, archive/shared execution, private library disappearance and recovery, debug-file separation, UBSan and optional full static linking. It is newly authored, not the original harness. Expected final line: PASS: Chapter 07 supplemental laboratory. No new execution result is claimed.

| Symptom | Evidence | Next step |
|---|---|---|
| Header missing | gcc -E, include flags | Correct dependency |
| Invalid C | Compiler diagnostics | Correct code |
| Undefined reference | nm, map, link line | Supply provider/order |
| Wrong architecture | readelf -hW | Correct target tools |
| File exists but cannot execute | readelf -lW | Inspect interpreter |
| Shared library missing | readelf -dW | Fix package/search |
| Symbol version mismatch | readelf -VW, provider exports | Align ABI/image |
| Crash after update | Exact binaries, debug artifacts | Regression and compatibility |

Automotive exercise: a gateway application was built against a newer diagnostic library than the ECU rootfs contains. Preserve source revision, SDK identity, link command, executable hash and library version. Rebuild a compatible pair and test rollback on the appropriate target. Host execution does not establish hardware timing or safety. Retain binary metadata for P02; no project hours are assigned here.

## 12. Exercises with explained answers

1. Why can a C file compile but fail at link? Declarations allow calls before required definitions are resolved.
2. What is U in nm main.o? Undefined symbol in that object.
3. What does relocation do? Adjusts a location using architecture-specific symbol/address rules.
4. Why put consumer before archive? Ordinary GNU ld extracts members for unresolved references known at that point.
5. Is app_archive fully static? Not necessarily; inspect interpreter and dynamic entries.
6. Why can ET_DYN be an executable? PIE commonly uses ET_DYN.
7. Sections versus segments? Linking organization versus runtime mapping.
8. Why can existing file return ENOENT? Its interpreter may be missing.
9. Does stripping debug info proportionally reduce RSS? No; debug sections normally are not mapped.
10. Does UBSan success prove safety? No; it covers selected checks on exercised paths.

## 13. Glossary and completion gate

Translation unit: preprocessed source; relocation: address-related adjustment; ABI: binary interface contract; archive: indexed object collection; SONAME: shared-object runtime name; ELF: Executable and Linkable Format; PIE: position-independent executable; GOT: Global Offset Table; PLT: Procedure Linkage Table; DWARF: debug format; RUNPATH: dynamic search tag; UBSan: undefined-behavior sanitizer.

Reproduce the original six labs, explain both link failures and missing-library recovery, inspect ELF metadata and preserve matching debug files. Record actual outputs, target gaps and tool versions. The original 18 sections and references remain the advanced source. See [validation record](../Chapter_07_work/BEGINNER_VALIDATION.md). Independent learner assessment remains pending.
