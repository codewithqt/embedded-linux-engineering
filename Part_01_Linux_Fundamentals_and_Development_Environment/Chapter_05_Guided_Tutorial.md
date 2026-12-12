# Chapter 05 — Linux Development Environment and Engineering Workflow
## Beginner-to-advanced guided tutorial

Read alongside the [professional chapter](Chapter_05.md). The original five hours (four non-project, one project), Chapters 02–04 prerequisites and P01/P02 mappings remain unchanged. This supplement adds optional practice, not a new core allocation. The host baseline is Ubuntu 24.04 LTS; ARM64 and Linux 6.12 LTS are target references. Use an ordinary user in a dedicated development workspace.

## 1. Why engineers need a reproducible workflow

Imagine two developers receive the same gateway defect. One builds a correction successfully; the other gets an undefined reference. The source looks identical. Perhaps one compiler used a vendor header or library from a different SDK. A build is a transformation of source AND tools, flags, dependencies and configuration. Record all of them. Think of a recipe: identical written instructions do not ensure identical results when ingredients and equipment differ.

![Figure 5.1 — Source and environment converge in a controlled build.](../Images/Part_01/ch05_beginner_workflow.svg)

*Figure 5.1 — Source and environment converge in a controlled build.*


Repeatability means the stated procedure produces equivalent behavior under stated conditions. Bit-for-bit reproducibility is stronger: output bytes must match under the specified inputs. A Git commit alone does not capture all build inputs.

## 2. Host, target, VM and toolchain

![Figure 5.2 — Native versus cross-compilation.](../Images/Part_01/ch05_beginner_host_target.svg)

*Figure 5.2 — Native versus cross-compilation.*


The host is the machine where tools execute. The target is where the resulting product executes. A native compiler produces code for its configured host-compatible target; a cross compiler runs on the host and produces code for a different target. CPU architecture, ABI, loader and libraries must match. QEMU virtual platforms are introduced later. WSL2 or Ubuntu VM can support initial user-space learning on Windows, but neither automatically represents the target board or kernel.

For an approved disposable Ubuntu host, review package plans before installing:

```bash
sudo apt update
apt-cache policy build-essential gcc binutils gdb git
apt-get -s install build-essential binutils gdb git cmake pkg-config strace file
sudo apt install build-essential binutils gdb git cmake pkg-config strace file
```

apt update refreshes repository metadata, not installed programs. apt-cache policy shows available/installed versions. apt-get -s simulates the installation. The final command changes packages and should only be used when authorized. Do not run these commands on a production ECU. No package installation is needed on a host that already has the required tools.

| Tool | Purpose |
|---|---|
| GCC | Compile and link C programs |
| Make | Execute dependency-based build rules |
| binutils | Link, assemble and inspect binaries |
| GDB | Stop and inspect programs |
| Git | Record and review source changes |
| CMake | Generate build systems |
| pkg-config | Query library metadata |
| strace | Observe system calls |
| file | Identify file format |

## 3. First workspace and tool inventory

![Figure 5.3 — Separate tracked inputs, build products, tests and logs.](../Images/Part_01/ch05_beginner_workspace.svg)

*Figure 5.3 — Separate tracked inputs, build products, tests and logs.*


Run in a new dedicated Bash terminal. Stop on failed navigation.
```bash
work=$(mktemp -d)
cd "$work" || exit 1
mkdir source build test logs
pwd
cat /etc/os-release
uname -m
uname -r
command -v gcc
gcc --version
gcc -dumpmachine
git --version
readelf --version
```

mkdir creates directories; pwd confirms location; uname reports machine and running kernel; gcc -dumpmachine identifies compiler target configuration, not the physical machine. Package state and selected executable may differ. Record only allowlisted nonsecret information. Do not export a complete environment dump.

## 4. PATH and environment — understand before changing

![Figure 5.4 — Command lookup and selected compiler.](../Images/Part_01/ch05_beginner_path.svg)

*Figure 5.4 — Command lookup and selected compiler.*


A shell variable is not automatically inherited by child programs; export makes it part of the environment. PATH is an ordered search list. Functions and aliases can affect resolution, and Bash may cache command paths.

```bash
type -a gcc
command -v gcc
printf '%s\n' "$PATH"
(
    export LC_ALL=C TZ=UTC
    export CC=gcc
    printf 'compiler convention: %s\n' "$CC"
)
```

The subshell confines the changes. LC_ALL=C stabilizes many textual outputs; TZ=UTC stabilizes timezone interpretation, not timestamps. CC is a build-system convention and does not automatically select the compiler when you directly invoke gcc. CPATH and LIBRARY_PATH can affect compiler searches; runtime dynamic loading uses separate rules. Inspect SDK scripts before sourcing them. Do not globally inject vendor library paths.

## 5. First C build, step by step

![Figure 5.5 — Preprocess, compile, assemble and link.](../Images/Part_01/ch05_beginner_toolchain.svg)

*Figure 5.5 — Preprocess, compile, assemble and link.*


Save source/status.c using your preferred editor:
```c
#include <stdio.h>

int main(void)
{
    return puts("gateway: operational") == EOF ? 1 : 0;
}
```

#include requests declarations from stdio.h; main is the hosted C entry point; puts writes a string and newline; the conditional expression returns 1 on a reported puts failure, otherwise 0. Buffered output may fail later; robust stream handling is covered in later chapters.

From the workspace root:
```bash
gcc -E source/status.c -o build/status.i
gcc -std=c11 -O0 -g3 -S source/status.c -o build/status.s
gcc -std=c11 -Wall -Wextra -Wpedantic -Werror -O0 -g3 -c source/status.c -o build/status.o
gcc build/status.o -o build/status
./build/status
readelf -h build/status
nm build/status
```

| Argument | Meaning |
|---|---|
| -E | Stop after preprocessing |
| -S | Emit assembly |
| -c | Produce object without linking |
| -std=c11 | Select C11 dialect |
| -Wall -Wextra -Wpedantic | Enable diagnostic classes |
| -Werror | Treat warnings as errors |
| -O0 | Minimize optimization |
| -g3 | Request extensive debugging information |
| -o | Name the output |
| readelf -h | Inspect ELF header |
| nm | Inspect symbols |

Expected program output: gateway: operational. The intermediate file content, addresses and architecture depend on the actual compiler. Never execute an old binary after a failed build.

## 6. Debugging without guessing

![Figure 5.6 — Guided breakpoint and execution inspection.](../Images/Part_01/ch05_beginner_debug.svg)

*Figure 5.6 — Guided breakpoint and execution inspection.*


Compile with debug information as above; if GDB is available:
```bash
gdb -q ./build/status
```
At the GDB prompt:
```text
break main
run
list
backtrace
next
```
If still stopped, continue; if already exited, do not assume another continue is valid. Quit with quit. A breakpoint requests a stop at main, run starts the inferior, list displays source, backtrace shows frames, next steps over source-level calls. Exact stepping depends on compiler and symbols. Debugging changes timing. Never disable ptrace protections globally or attach to a safety-critical ECU without approval.

## 7. Git fundamentals using a real change

![Figure 5.7 — Working tree, staging index and commit.](../Images/Part_01/ch05_beginner_git_stages.svg)

*Figure 5.7 — Working tree, staging index and commit.*


The working tree contains editable files; the index selects the next snapshot; commits retain snapshots and history. Branches are movable references, not separate copies of every file. GitHub is a hosting service; a local commit does not publish it.

In a new disposable repository:
```bash
cd "$work/source" || exit 1
git init -b main
git config user.name 'Lab Engineer'
git config user.email 'lab@example.invalid'
git add status.c
git diff --cached
git commit -m "Add gateway status utility"
git switch -c feature/status
sed -i 's/gateway: operational/gateway: ready/' status.c
git status --short
git diff
git add status.c
git diff --cached
git commit -m "Adjust synthetic status text"
git log --oneline --graph --all
```

Use the synthetic identity only for this disposable lab. git diff normally compares working tree to index; git diff --cached compares index to HEAD. The change is a teaching fixture, not a recommended production protocol modification. A real text interface may have downstream consumers. Inspect every staged change and keep secrets and binaries out of Git.

## 8. Branch integration, rebase and conflict recovery

![Figure 5.8 — Private feature commits replayed onto a new base.](../Images/Part_01/ch05_beginner_rebase.svg)

*Figure 5.8 — Private feature commits replayed onto a new base.*


A merge combines histories; a rebase replays changes on another base, normally producing new commit identities. Example in the disposable repo:
```bash
git switch main
printf '# Gateway utility\n' > README.md
git add README.md
git commit -m "Document utility"
git switch feature/status
git rebase main
git log --oneline --graph --all
git diff main...HEAD
```

Here the changes affect different files and should normally rebase without conflicts. For a conflict, inspect git status, review conflict markers, edit to the intended behavior, stage and git rebase --continue; or git rebase --abort to restore the pre-rebase state. Re-run tests. Never rebase a shared release branch without coordination or use destructive reset/clean as a beginner shortcut.

## 9. Patch review and reproducible build evidence

![Figure 5.9 — Export, check, apply and test a reviewed patch.](../Images/Part_01/ch05_beginner_patch.svg)

*Figure 5.9 — Export, check, apply and test a reviewed patch.*


git format-patch exports commits in mail-style form; git apply --check tests patch applicability; git am applies mail-style patches as commits. git diff --check catches certain whitespace errors, not correctness. In the original integrated lab a new main checkout receives the rebased feature patch, then its tree ID is compared to the feature tree ID. A second checkout independently builds and compares expected stdout. Identical tree IDs identify the same tracked snapshot within the object format; commit IDs may differ due to history or metadata. Binary hashes can differ because of debug paths or other build inputs.

Download [lab.sh](../Chapter_05_work/lab.sh), inspect it, then run bash lab.sh in a trusted environment. It creates and removes its own temporary workspace, makes local Git commits with a synthetic identity, rebases, checks and applies a patch, compiles two native C11 builds with strict diagnostics and UBSan, compares expected output and inspects symbols. No remote push or root access is required. The original chapter reports successful execution; the script has not been rerun for this enhancement.

## 10. Engineering manifest and troubleshooting

![Figure 5.10 — Evidence-first build failure investigation.](../Images/Part_01/ch05_beginner_triage.svg)

*Figure 5.10 — Evidence-first build failure investigation.*


| Symptom | Inspect | Next step |
|---|---|---|
| gcc missing | command -v, type -a | Approved package or PATH correction |
| Header missing | Exact flags and include paths | Correct dependency/sysroot |
| Undefined reference | Link command and nm | Correct object/library and order |
| Exec format error | file, readelf -h, uname -m | Check target architecture and execution support |
| File exists but fails to start | readelf -l, permissions | Check interpreter, ABI and mount policy |
| Patch conflict | git status and base history | Resolve semantically or abort |
| Works only on one host | Compare tool manifests | Identify undeclared inputs |

Record source commit, dirty state, OS, architecture, compiler path/version/target, relevant package versions, build command and flags, dependency provenance, artifact hashes and test results. A manifest records what was used; a lock or repository snapshot helps recreate dependencies. A checksum identifies content, not trustworthy origin. A clean checkout removes untracked inputs but does not isolate all host dependencies.

## 11. Automotive engineering scenario and P01/P02 checkpoint

A supplier delivers a BSP patch. First identify the vendor base and board revision; review patch scope and dependencies; replay on a private integration branch; use the pinned target SDK; inspect build output; test on the correct board and retain evidence. A host build is not hardware acceptance. For a field defect, preserve deployed revision and artifact identity before changing anything. Redact vehicle identifiers, keys and customer data.

P01: prepare an allowlisted tool inventory and reviewed change for the diagnostic collector. P02: carry forward the clean-build discipline into later ARM64 cross-build chapters; do not claim project completion here.

## 12. Exercises with explained answers

1. Does apt update install a new GCC? No; it refreshes indexes.
2. Why inspect gcc -dumpmachine? It identifies the compiler's configured target.
3. What does -c produce? A relocatable object without final linking.
4. What is the difference between -g and -O0? Debug information and optimization are separate settings.
5. Why is a staged diff needed? Unstaged and staged changes may differ.
6. Why avoid rebasing shared commits? Rewritten identities can disrupt downstream history.
7. Does a clean clone guarantee identical binaries? No; tools, paths, dependencies and configuration can vary.
8. Why inspect readelf before executing foreign binaries? It provides format and architecture evidence without execution.
9. Does patch applicability prove correctness? No; functional and integration testing remain necessary.
10. What belongs in a release manifest? Revision, build inputs, tool provenance, artifact hashes, tests and limitations.

## 13. Glossary and completion gate

| Term | Meaning |
|---|---|
| Host | Machine executing development tools |
| Target | Intended execution environment |
| ABI | Binary interface contract |
| Sysroot | Target-oriented header/library root |
| ELF | Executable and Linkable Format |
| Symbol | Named code/data reference |
| PATH | Ordered command search list |
| Index | Staging snapshot |
| Commit | Source snapshot plus history metadata |
| Rebase | Replay commits on another base |
| Manifest | Recorded build inputs and evidence |
| Reproducibility | Identical specified outputs under specified inputs |

Before Chapter 06, demonstrate a tool inventory, compile and inspect a native executable, explain the Git stages, reproduce a reviewed patch in a clean checkout and distinguish functional equality from byte equality. Keep actual results and limitations. See the original chapter's references and 18 sections for advanced coverage. No new runtime or hardware validation is implied.
