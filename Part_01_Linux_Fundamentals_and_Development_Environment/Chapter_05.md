# Chapter 05 — Linux Development Environment and Engineering Workflow

Curriculum V2.0 · Part 01 · 5 hours (4 non-project, 1 project) · Prerequisites: 02–04 · Mapping: P01, P02. Status: Ready for Review; approval pending.

## 1. Chapter introduction

A developer receives a gateway defect: the status utility reports readiness before its integration tests have completed. A colleague builds a correction successfully, but the integration server rejects it. Which compiler was used? Which revision? Which headers? What changed? Without evidence, reproducing the failure becomes guesswork. The purpose of this chapter is to establish a development environment that makes those questions answerable. An embedded engineer accustomed to a vendor IDE must now understand the independent tools the IDE normally coordinates. The objective is not to abandon graphical tools, but to make the build and review independent of their hidden configuration.

## 2. Learning objectives

Establish a reproducible host tool environment and source workflow. Install and identify Ubuntu development packages; distinguish host and target tools; inspect environment variables and tool resolution; maintain a dependency manifest; isolate workspaces; use Git commits, branches, diffs, rebase and patches; recreate a clean checkout and demonstrate equivalent functional output. The P01 evidence is a safe tool inventory and reviewed change; P02 uses the same discipline later when cross-building. Neither project is completed here.

## 3. Prerequisites and conceptual foundation

Chapters 02–04 supply shell quoting, paths, permissions, process environment and resource observation. Strong C knowledge is assumed. The host baseline is Ubuntu 24.04 LTS; the target is ARM64, Linux 6.12 LTS, with QEMU, Buildroot and U-Boot used later. The host kernel need not be 6.12. A native executable runs on the build machine; a cross-compiled executable is intended for another ABI (application binary interface). Architecture alone is insufficient: the loader, libraries and ABI must also match. Do not copy a host executable into a target root filesystem and expect it to run. Windows users may use a dedicated Ubuntu VM or WSL2 for initial user-space exercises; WSL's kernel and devices are not equivalent to the course target. A physical Linux host or VM may be needed for later hardware and kernel experiments.

## 4. Engineering motivation and problem statement

Consider three builds of the same C source. One picks a header from a developer's home directory, another uses a distribution package, and a third uses a vendor sysroot. A source comparison alone cannot explain their different behavior. A professional build must identify source revision, toolchain identity, dependency versions, configuration, target ABI and relevant environment. A version manifest records what existed; a lock or snapshot specifies what to recreate. Neither a list of package names nor a Git commit alone guarantees identical binaries. Reproducibility is distinct from repeatability: identical outputs under stated inputs require stronger controls than merely passing the same functional tests. In automotive integration the evidence matters for regressions, supplier handoffs and field investigations.

## 5. Theoretical fundamentals

### 5.1 Package management and host setup

Ubuntu uses dpkg for local package state and APT for repository metadata and dependency resolution. `apt update` refreshes indexes, not installed binaries; `apt install` selects packages and dependencies according to configured repositories and policy. `apt upgrade` changes installed versions and should be scheduled deliberately on managed build hosts. APT verifies authenticated repository metadata and package hashes; it does not establish that every package is appropriate for a product. Ubuntu 24.04 normally uses deb822 repository definitions such as `/etc/apt/sources.list.d/ubuntu.sources`. Do not replace them with unreviewed third-party repositories.

On a disposable Ubuntu 24.04 development host, review the proposed installation before accepting:

```bash
sudo apt update
apt-cache policy build-essential gcc binutils gdb git
apt-get -s install build-essential binutils gdb git cmake pkg-config strace file
sudo apt install build-essential binutils gdb git cmake pkg-config strace file
```

Only the update and actual install require elevated privileges. Simulation is not a guarantee against subsequent repository changes. `build-essential` pulls essential native build tools including GCC and Make; binutils provides binary inspection and linking tools. GDB debugs programs, CMake generates build systems, pkg-config queries library metadata, strace observes system calls, and file classifies file contents. Do not install all packages on the production ECU: host tooling and target runtime packages have different purposes. These Ubuntu installation commands are reasoned, not executed here.

```bash
cat /etc/os-release
uname -m
uname -r
command -v gcc
gcc --version
gcc -dumpmachine
ld --version
as --version
readelf --version
gdb --version
git --version
dpkg-query -W -f='${Package}\t${Version}\t${Architecture}\n' gcc binutils gdb git
```

`uname` reports the running kernel and machine; GCC's target triplet reports compiler configuration. `dpkg-query` reports package state, not necessarily the executable selected through PATH. Missing packages may produce nonzero status. Record both kinds of evidence. Use `apt-cache policy gcc` to inspect candidate and installed versions. The precise Ubuntu tool versions vary with updates; do not assume the versions in the lab validation log are Ubuntu defaults.

### 5.2 Toolchain roles

GCC is a driver that coordinates preprocessing, compilation, assembly and linking. The preprocessor expands includes and macros; compiler transforms C into target instructions; assembler produces relocatable objects; linker resolves symbols and assembles executable sections and segments. `readelf` examines ELF structures, `nm` lists symbols, `objdump` can disassemble machine code. GDB consumes executable and debugging information and controls execution. Chapter 07 will develop ELF and linking in depth. Chapter 10 introduces cross-compilation; do not substitute host headers for target headers.

| Tool | Question answered |
|---|---|
| gcc -v | Which driver and subordinate stages are invoked? |
| gcc -dumpmachine | What target is configured? |
| readelf -h | What architecture and ELF class does the output advertise? |
| nm | Which symbols are defined or referenced? |
| gdb | Where does execution stop and what state is visible? |
| git | What source revision and changes produced the artifact? |

### 5.3 Terminal and editor workflow

Use an editor of choice (Vim, Nano, VS Code or another approved tool). Keep the authoritative build command in source-controlled documentation, not only in editor preferences. Open a terminal at the repository root and inspect `pwd`, `git status --short`, and `git rev-parse --show-toplevel` before editing. In Nano, Ctrl+O writes and Ctrl+X exits; in Vim, `i` enters insert mode, Escape returns to normal mode, `:wq` saves and exits. Editor extensions should come from trusted sources. Save C source as UTF-8 with LF line endings; a CRLF script shebang can fail on Linux. `.gitattributes` can enforce `*.sh text eol=lf`. Do not indiscriminately normalize a vendor tree during an unrelated patch.

### 5.4 Environment variables and tool selection

A shell variable is local unless exported. Child processes receive an environment at execution; changing a child environment does not change its parent. PATH is an ordered colon-separated list used by the shell to locate external commands. Builtins, aliases and functions can take precedence. `type -a gcc`, `command -v gcc` and `hash -r` help diagnose shadowing and cached command paths. Avoid empty PATH components and current-directory entries in trusted build environments.

```bash
printf '%s\n' "$PATH"
type -a gcc
command -v gcc
export LC_ALL=C
export TZ=UTC
CC=gcc
export CC
```

`LC_ALL=C` stabilizes many textual outputs; `TZ=UTC` stabilizes time interpretation, not timestamps themselves. `CC` and `CFLAGS` are build-system conventions, not automatically applied by direct GCC invocation. GCC honors variables such as CPATH and LIBRARY_PATH for search paths; the runtime dynamic loader uses different rules, including LD_LIBRARY_PATH where permitted. Mixing these mechanisms often produces a build that succeeds but fails at runtime. Never globally export a vendor SDK library path into every shell. Use a dedicated shell and documented environment script. Source scripts only after inspection because `source` executes in the current shell.

```bash
# Illustrative: inspect the effect of a scoped environment change.
env -u CPATH -u C_INCLUDE_PATH -u LIBRARY_PATH gcc -print-search-dirs
```

`env -u` removes named variables for the child. It does not make the entire build hermetic. A controlled build may also need an explicit PATH, fixed locale, pinned tools, sysroot and isolated filesystem. Avoid collecting a complete `env` dump for diagnostics: credentials or tokens may be present. Record an allowlist of nonsecret variables, and review even paths for confidential information.

### 5.5 Git data model

Git records snapshots of tracked files. A blob represents content; a tree represents names, modes and references to blobs or trees; a commit refers to a root tree and parent commits, with author, committer and message metadata. Branches are movable references to commits; HEAD typically identifies the current branch. The working tree holds editable files and the index stages the next snapshot. Untracked files do not become committed automatically. Git objects are content-addressed; matching tree IDs establish matching tracked snapshots within the same object format, not identical build environments. Commit IDs can differ even when trees match because parent or metadata differs.

```text
working tree --git add--> index --git commit--> commit/tree
     |                     |                      |
     +-- git diff ---------+                      |
                           +-- git diff --cached -+
```

Use `git status`, `git diff`, `git diff --cached` before commit. A commit should describe one coherent change and explain why. `git log --oneline --graph --all` displays history. `git show HEAD` displays a commit's metadata and patch. `git switch -c feature/status` creates a branch from the current commit. `git switch main` changes the checked-out branch if compatible with local changes. Branch names are conventions; inspect the actual upstream branch before assuming main exists.

### 5.6 Rebase, merge and patch review

A merge integrates histories; a non-fast-forward merge records both parents. Rebase replays changes onto a different base and normally creates new commit IDs. Prefer rebase on private topic branches when the team's policy permits. Do not rewrite a shared release branch. In a conflict, inspect `git status`, edit the affected files, stage the resolutions and run `git rebase --continue`; use `git rebase --abort` to restore the pre-rebase state. Re-run tests because resolving a conflict can introduce semantic defects even when the text merges cleanly.

```text
Before: A---B---C  main
         \
          D---E    feature
After:  A---B---C  main
                 \
                  D'--E' feature
```

`git diff main...HEAD` compares the merge base to HEAD, useful for topic review. `git diff --check` detects certain whitespace errors, not behavioral correctness. `git format-patch main..HEAD` emits mail-style patches including commit metadata; `git am` applies those as commits. `git apply --check` checks applicability without altering files; `git apply` normally changes files without creating a commit. Review the base, scope, error handling, resource ownership, tests, security effects and compatibility. An applicable patch is not necessarily a correct patch. Use a clean checkout for acceptance testing. Avoid `git reset --hard` and `git clean -fdx` on valuable work; both can destroy local data. Use disposable checkouts instead.

### 5.7 Dependency manifests and workspace isolation

A useful manifest records OS release, architecture, package versions, compiler identity and target triplet, source commit, dirty state, build flags, build command and dependency provenance. For a product build also pin source archives, vendor SDK versions, container image digest or repository snapshot, and configuration. Use checksums to identify artifacts; a checksum alone does not authenticate origin. A package inventory is not a portable installation lock because old versions can disappear from repositories. Maintain security updates through deliberate rebuild and regression testing.

```text
workspace/
  source/       # tracked files and source history
  build/        # generated objects and executables
  test/         # fixtures and expected outcomes
  artifacts/    # approved outputs and metadata
  logs/         # access-controlled diagnostic records
```

Keep build products outside tracked source or in an ignored directory. `.gitignore` does not untrack already committed files. Use separate debug and release outputs and different target configurations. Never use root for ordinary builds. A fresh clone removes untracked state but not host dependencies; a container reduces environmental variation but shares the host kernel. A VM has its own kernel. Neither replaces real hardware qualification.

## 6. Internal working

### 6.1 From shell to executable

For an external command, the shell resolves a pathname, arranges descriptors and environment, and commonly creates a child before executing the program. Linux execve replaces the calling process image; it does not create a new PID. The kernel checks the executable and permission rules, selects a binary-format handler and prepares memory mappings. For ELF binaries with an interpreter, the loader initializes dynamic dependencies before control reaches application startup code. A shell may optimize away a separate child in some cases. This is why a bad PATH or missing interpreter can prevent the compiler from starting at all, even when the source is correct. Linux 6.12 reference paths include `fs/exec.c`, `fs/binfmt_elf.c`, and `kernel/fork.c`; this chapter is conceptual and does not audit individual function implementations.

### 6.2 Debugger interaction

GDB on Linux commonly uses ptrace facilities to observe and control a tracee. Breakpoints may replace instructions with architecture-dependent trap instructions; hardware breakpoints use processor facilities where available. Debug symbols relate addresses to source and variable information. The kernel mediates stop and resume events, permissions and process state. Optimized code may reorder statements or eliminate variables; `-g` does not disable optimization. A debugger can change timing, so a passing debug run does not prove absence of a race. Attaching to another process may be restricted by credentials, security policies or namespaces. Do not disable those protections globally to make a lab work.

## 7. Architecture and execution flow

```mermaid
flowchart TD
    A[Reviewed source commit] --> B[Clean checkout]
    C[Tool and dependency manifest] --> D[Controlled build environment]
    B --> D
    D --> E[GCC compilation and linking]
    E --> F[Executable and debug symbols]
    F --> G[Functional tests]
    F --> H[ELF and symbol inspection]
    G --> I[Review evidence and artifact record]
    H --> I
```

The checkout fixes tracked source inputs; environment setup identifies tools and dependencies; compiler emits a binary; inspection verifies format and expected symbols; tests verify stated behavior. Archive evidence with the exact revision and configuration. A failing step stops acceptance, rather than publishing a stale binary from an earlier build.

## 8. Practical embedded Linux use cases

**Supplier BSP patch:** A supplier proposes changing a board-specific configuration. Identify the vendor baseline, inspect the patch and its dependencies, replay onto a private integration branch, build with the pinned SDK and test on the correct board revision. A native build is insufficient evidence for hardware changes.

**Gateway diagnostic utility:** A status message is consumed by a health monitor. Changing text can break a parser; review interface compatibility and update tests. The lab uses a synthetic string and does not claim to implement a vehicle health protocol.

**Field failure reproduction:** Record deployed artifact identity, source revision, tool manifest and target configuration. Recreate the release in an isolated workspace. Do not expose vehicle data, keys or customer identifiers in Git or shared logs. Compare the failing version to a candidate correction using the same test fixture.

## 9. Complete command and code examples

### 9.1 Minimal native build

Create `status.c` in a new empty directory:

```c
#include <stdio.h>
int main(void)
{
    return puts("gateway: operational") == EOF ? 1 : 0;
}
```

```bash
mkdir -p build
gcc -std=c11 -Wall -Wextra -Wpedantic -Werror -O0 -g3 status.c -o build/status
./build/status
readelf -h build/status
nm build/status
```

Expected text: `gateway: operational`. `-std=c11` selects language mode, warning flags diagnose common problems, `-Werror` treats warnings as errors, `-O0` minimizes optimization and `-g3` requests extensive debug information. `-o` names the output. The native version is tested as part of the integrated lab below, using additional UBSan flags. It is not an ARM64 target build.

### 9.2 GDB guided exercise (reasoned, not executed)

```bash
gdb -q ./build/status
```

At the GDB prompt:

```text
break main
run
list
next
backtrace
continue
quit
```

`break main` requests a breakpoint at the function; `run` starts the inferior; `list` shows source where available; `next` steps over calls at source level; `backtrace` shows frames if the process remains stopped; `continue` resumes. With this tiny program `next` may reach the function epilogue or process exit depending on compiler and debugger behavior. If already exited, run again and inspect backtrace at the breakpoint instead. Expected: a breakpoint at main, visible source, and normal output and exit. Addresses vary due to executable layout and ASLR. GDB is absent in the validation environment; no transcript is fabricated.

### 9.3 Integrated source-review and clean-build lab

Run `bash ../Chapter_05_work/lab.sh` from the chapter directory after extracting the bundle, or `bash Chapter_05_work/lab.sh` from the bundle root. The script creates a temporary workspace, does not access a remote service or require root, and removes its temporary files on exit. Use an ordinary account and trusted PATH. It isolates common Git configuration sources but is not a hardened sandbox; run in a clean shell without custom Git environment overrides. The complete executable source follows.


```bash
#!/usr/bin/env bash
# Run in a disposable directory; no network or privileged operations.
set -euo pipefail
export LC_ALL=C TZ=UTC
umask 077
for tool in git gcc readelf nm sha256sum cmp diff mktemp; do
    command -v "$tool" >/dev/null || { printf 'Missing %s\n' "$tool" >&2; exit 1; }
done
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
# Isolate Git settings from the developer's machine.
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME='Lab Engineer' GIT_AUTHOR_EMAIL='lab@example.invalid'
export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME" GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"
unset CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH LIBRARY_PATH GCC_EXEC_PREFIX COMPILER_PATH
printf 'Host: '; uname -rm
printf 'Compiler: '; gcc --version | head -n 1
printf 'Git: '; git --version
printf 'Linker: '; ld --version | head -n 1
printf 'GDB: '; if command -v gdb >/dev/null; then gdb --version | head -n 1; else echo unavailable; fi
mkdir "$root/source"
cd "$root/source"
git init -q -b main
git config commit.gpgsign false
cat > status.c <<'C'
#include <stdio.h>
int main(void)
{
    return puts("gateway: ready") == EOF ? 1 : 0;
}
C
printf 'build/\n' > .gitignore
printf 'gcc\nbinutils\ngit\ngdb\n' > dependencies.txt
git add status.c .gitignore dependencies.txt
git commit -qm 'Initial gateway status utility'
git switch -qc feature/status
sed -i 's/gateway: ready/gateway: operational/' status.c
git diff --check
git diff -- status.c
git add status.c
git diff --cached --check
git commit -qm 'Clarify gateway operational status'
git switch -q main
printf '# Gateway status utility\n' > README.md
git add README.md
git commit -qm 'Document gateway utility'
git switch -q feature/status
git rebase main
git diff --check main...HEAD
git format-patch --stdout main..HEAD > "$root/review.patch"
git clone -q --branch main --single-branch "$root/source" "$root/review"
cd "$root/review"
git config commit.gpgsign false
git apply --check "$root/review.patch"
git am "$root/review.patch"
# The reviewed tree must equal the feature tree, even if commit IDs differ.
test "$(git rev-parse HEAD^{tree})" = "$(git -C "$root/source" rev-parse feature/status^{tree})"
printf 'PASS: rebased patch reproduces feature tree\n'
git clone -q "$root/review" "$root/clean"
flags=(-std=c11 -Wall -Wextra -Wpedantic -Werror -O0 -g3 -fsanitize=undefined -fno-sanitize-recover=all)
for repo in review clean; do
    cd "$root/$repo"
    mkdir build
    gcc "${flags[@]}" status.c -o build/status
    ./build/status > build/result.txt
    printf 'gateway: operational\n' > build/expected.txt
    cmp build/result.txt build/expected.txt
    readelf -h build/status > build/elf.txt
    nm build/status > build/symbols.txt
    grep -Eq '[[:space:]]T main$' build/symbols.txt
    test -z "$(git status --porcelain)"
    printf 'PASS: %s checkout build, output, symbols and clean status\n' "$repo"
done
cmp "$root/review/build/result.txt" "$root/clean/build/result.txt"
printf 'Binary hashes (debug paths may differ):\n'
sha256sum "$root/review/build/status" "$root/clean/build/status"
printf 'PASS: Chapter 05 workflow laboratory\n'
```

## 10. Logical code explanation

`set -euo pipefail` makes many command errors, unset variables and pipeline failures visible; it is not a substitute for explicit error handling in conditional contexts. `mktemp -d` creates a unique directory; the EXIT trap removes only that directory. `umask 077` restricts newly created files. Git author and committer variables create a synthetic identity; global and system Git configs are excluded to reduce workstation dependencies. The selected GCC search-path overrides are removed. The manifest prints actual tool versions, marking GDB unavailable instead of failing the core exercise. The initial commit contains C source, dependency names and ignore rules. A feature branch changes the output; main independently adds documentation. Rebase replays the feature on the new base. The patch is exported, checked and applied in a fresh main checkout. Comparing tree IDs tests tracked content equivalence. A second clone verifies that the result is not dependent on ignored files from the review workspace. Each build uses strict warnings and undefined-behavior sanitizer; output is checked byte-for-byte and `nm` confirms the main symbol. A clean Git status confirms generated artifacts are ignored, not that every possible dependency is isolated. Binary hashes are displayed, not asserted equal: absolute debug paths may differ. A production build can investigate `-ffile-prefix-map` and other deterministic inputs in later chapters. The script removes temporary artifacts, retaining only the captured transcript in this bundle.

## 11. Technical illustrations

![Development workflow: source revision and manifest feed a controlled build, followed by inspection and tests](../Images/Part_01/ch05_workflow.svg)

Figure 5.1 — Source and environment are independent inputs to a reproducible engineering workflow. The figure is conceptual, not a physical ECU schematic. The Git history illustration in Section 5.6 shows why rebased commits can change identity without changing the intended patch.

## 12. Debugging and failure analysis

| Symptom | Investigation | Corrective action and verification |
|---|---|---|
| gcc: command not found | `command -v gcc`, `type -a gcc`, package status | Install approved package or correct PATH; record actual compiler version. |
| Header not found | Examine compiler command, `gcc -E -v status.c` (verbose preprocessing), package ownership | Install correct development package or correct include paths; rebuild clean. |
| Undefined reference | Inspect link command and `nm` output | Provide correct object/library and ordering; retest executable. |
| Exec format error | `file`, `readelf -h`, `uname -m` | Use compatible target or emulator; verify ABI and runtime. |
| File exists but cannot execute | Check interpreter with `readelf -l`, permissions and mount policy | Supply appropriate loader or correct permission; do not chmod indiscriminately. |
| Patch conflict | `git status`, review base and conflict markers | Resolve with semantic review or abort; run tests. |
| Works only on one developer host | Compare manifests, PATH, source tree and flags | Eliminate undeclared inputs, recreate clean checkout. |

A field investigation should retain the original failing revision and logs before changes. First reproduce, then vary one factor at a time. Distinguish build-time errors from loader-time failures and runtime application defects. For a compiler selected through the wrong SDK, compare `gcc -dumpmachine` and `gcc -v`; a package install alone cannot correct an incorrectly ordered PATH. When tracing is appropriate, `strace -f -e trace=execve -o build/exec.log gcc ...` can show subordinate programs; replace the ellipsis with actual arguments. This illustrative command may expose argument strings, so do not trace secrets. Tool availability and ptrace policy may limit it.

## 13. Performance and resource analysis

Build speed depends on dependency graph, CPU, memory, storage and caching. Parallel jobs can improve throughput but also cause memory pressure; choose concurrency from measured peak memory rather than blindly using every core. Use `/usr/bin/time -v` if installed to record wall time and peak resident memory for a controlled build; shell `time` has different output. A clean build is a different workload from incremental compilation. Compare like-for-like inputs and report cache state. Debug symbols increase artifact size and may affect storage budgets; preserve separate symbol files for field diagnosis in production workflows. Do not strip the only symbol-bearing artifact. This chapter has not benchmarked build performance; the native lab validates behavior, not timing or target resource budgets.

## 14. Security, reliability and production considerations

Use trusted repositories, least privilege and reviewed dependency updates. Do not execute unreviewed SDK scripts, Git hooks or build recipes with access to secrets. Isolate untrusted source builds, restrict network and credentials, and preserve provenance. Git commit IDs identify objects but do not alone authenticate a supplier; signed commits/tags require a trusted key policy. Avoid recording full environments or private remote URLs in shared manifests. Use synthetic fixtures for automotive diagnostics. Reproducibility helps investigation but does not certify safety, cybersecurity or ASPICE compliance. Formal product acceptance requires requirements traceability, target-specific tests, security review and release authority.

## 15. Common mistakes and engineering best practices

| Mistake | Consequence | Prevention |
|---|---|---|
| Building as root | Root-owned artifacts and larger impact of scripts | Ordinary account, separate installation step |
| Relying on editor configuration | Hidden flags and include paths | Document exact CLI build |
| Confusing installed and selected GCC | Unexpected ABI or headers | Verify executable and target triplet |
| Committing generated binaries or secrets | Repository bloat or exposure | Ignore outputs and review staged content |
| Rebasing shared history without coordination | Broken downstream references | Private topic branches and team policy |
| Treating clean checkout as hermetic build | Host dependency variation remains | Pin dependencies and isolate environment |
| Treating identical stdout as identical binary | Unmeasured provenance and layout differences | Inspect hashes, flags and build inputs |

## 16. Hands-on exercises and labs

Suggested allocation: 4 hours for reading and exercises below plus 1 hour for P01 evidence. Do not begin P02 implementation before its curriculum checkpoint.

1. **Inventory (20 min):** On Ubuntu, record OS, architecture, GCC target, actual executable path, Git and binutils versions. Acceptance: another engineer can identify the selected tools without a full environment dump. Hint: compare `dpkg-query` and `command -v`.
2. **Workspace (20 min):** Create source and build directories in a disposable checkout, ignore build outputs and confirm `git status`. Acceptance: source is tracked, generated output is not. Hint: `.gitignore` does not affect existing tracked files.
3. **Environment diagnosis (30 min):** In a subshell, create a temporary directory containing a harmless executable named `demo-tool`, prepend that directory to PATH, locate and execute it, then leave the subshell. Acceptance: the parent PATH is unchanged. Do not shadow system tools globally.
4. **Debugging (30 min):** Compile the example with symbols, stop at main in GDB and inspect the stack; repeat with optimization and explain differences. Acceptance: record observed behavior or tool/policy limitation. Do not assume identical stepping.
5. **Review and rebase (45 min):** Execute the integrated lab, then recreate its Git sequence manually and deliberately cause a conflict in a disposable branch. Resolve or abort, explain tree versus commit identity, and retest. Acceptance: show review diff and functional result.
6. **P01 evidence (60 min):** Prepare an allowlisted tool manifest and reproducible setup instructions for the diagnostic collector. Record a reviewed change and clean-checkout evidence, including unavailable commands. Acceptance: no secrets, no elevated privilege for basic collection, clear failure status. P01 final acceptance occurs after Chapter 06; the rest of the four theory hours is reserved for reading and review.

## 17. Interview and design questions

### 1. What does a Git commit identify, and what does it not identify?
It identifies a source snapshot and history metadata. It does not uniquely identify installed dependencies, untracked files, runtime configuration or the resulting binary. Record those separately.

### 2. Why can two executables from the same revision differ?
Compiler versions, flags, paths, timestamps, dependencies, linker behavior and generated inputs can differ. Debug paths alone may change hashes without affecting observable application output.

### 3. What distinguishes apt update from apt install?
Update refreshes metadata; install selects and installs packages and dependencies. Neither command should be run indiscriminately on a controlled build host without reviewing policy.

### 4. Why might GCC resolve to a different compiler than expected?
PATH order, functions, aliases and shell caches affect resolution. Inspect `type -a`, `command -v`, and the compiler target and version. A package inventory cannot prove which executable ran.

### 5. Why use readelf instead of trying to execute a target binary?
ELF metadata can be inspected on the host without executing foreign instructions. It establishes format and architecture evidence, not successful runtime compatibility.

### 6. What is the difference between git diff and git diff --cached?
The first normally compares working tree against index; the second compares index against HEAD. Both are useful because unstaged and staged changes can coexist.

### 7. When is rebase inappropriate?
When rewriting shared commits would disrupt other engineers or violate release policy. Rebase is useful for private patch preparation; merge or coordinated integration may be preferable for shared history.

### 8. Why might an applied patch still fail integration?
Textual applicability cannot establish semantic correctness, interface compatibility or resource safety. Rebuild with the correct configuration and run relevant tests.

### 9. Why can a GDB session hide an intermittent problem?
Stopping processes and changing scheduling alters timing. Optimization and instrumentation also alter behavior. Use tracing and controlled experiments when debugger interference matters.

### 10. What evidence should accompany an automotive release artifact?
Source identity, dependency and toolchain provenance, configuration, build commands, artifact hashes, test results and known limitations. Hardware qualification and formal safety/security acceptance require additional evidence.

## 18. Chapter summary and knowledge assessment

The environment is an engineering input, not background infrastructure. A reviewed source commit, controlled dependencies, explicit build commands and test evidence form a repeatable workflow. Git tracks source history; the toolchain creates artifacts; the operating system executes and debugs them. None alone establishes product reliability. Before progressing, explain why PATH and ABI matter, demonstrate a reviewed patch in a clean checkout, and distinguish equivalent functional output from bit-for-bit reproducibility. Self-assessment: identify three undeclared build inputs, explain how to recover from a private rebase conflict, and propose a manifest that excludes confidential data.

### Validation evidence and limitations

The integrated Bash script was syntax-checked and executed on Debian 13 x86-64, Linux 6.18.64, GCC 14.2.0, Git 2.47.3 and binutils 2.44. Both native builds passed strict warnings and UBSan, output comparison and symbol checks. The patch applied and tree IDs matched. Binary hashes differed, so bit-identical reproducibility is not claimed. Actual transcript: `../Chapter_05_work/validation.log`. Ubuntu package installation, GDB exercises, ARM64/QEMU, Linux 6.12 runtime and physical hardware were not executed. Mermaid reviewed manually; parser validation not performed. Source-path discussion is conceptual, not a source-level audit. The curriculum baseline is unchanged. Prior chapters are not marked approved without explicit approval.

### References

- Ubuntu package management: https://ubuntu.com/server/docs/how-to/software/package-management/
- Ubuntu GCC setup: https://ubuntu.com/developers/docs/howto/gcc-setup/
- Ubuntu 24.04 release notes: https://documentation.ubuntu.com/release-notes/24.04/
- GCC environment variables: https://gcc.gnu.org/onlinedocs/gcc/Environment-Variables.html
- Git user manual: https://git-scm.com/docs/user-manual
- Git diff: https://git-scm.com/docs/git-diff
- Git rebase: https://git-scm.com/docs/git-rebase
- Git format-patch: https://git-scm.com/docs/git-format-patch
- Git am: https://git-scm.com/docs/git-am
- Linux 6.12 reference documentation (further reading): https://docs.kernel.org/6.12/
- GDB manual (further reading): https://sourceware.org/gdb/current/onlinedocs/gdb.html/
