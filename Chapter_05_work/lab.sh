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
