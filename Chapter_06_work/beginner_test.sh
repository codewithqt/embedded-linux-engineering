#!/usr/bin/env bash
# Supplemental reproduction; only synthetic data and ordinary user credentials.
set -euo pipefail
export LC_ALL=C
umask 077
if (( EUID == 0 )); then echo 'Run as ordinary non-root user' >&2; exit 2; fi
src=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
root=$(mktemp -d)
trap 'chmod u+rwx -- "$root/unwritable" 2>/dev/null || :; rm -rf -- "$root"' EXIT
mkdir "$root/output with spaces" "$root/bin" "$root/unwritable"
parent="$root/output with spaces"
for tool in mktemp date timeout stat rm uname cat ps df gcc make git sleep; do
    target=$(type -P "$tool") || { echo "Missing test prerequisite: $tool" >&2; exit 1; }
    ln -s -- "$target" "$root/bin/$tool"
done
run() {
    local expected=$1 rc=0
    if report=$(PATH="$root/bin" /bin/bash "$src/collector.sh" "$parent"); then :; else rc=$?; fi
    [[ $rc == "$expected" && -d $report && ! -e $report/INCOMPLETE ]]
    [[ $(stat -c %a "$report") == 700 ]]
}
run 0
[[ $(awk -F '\t' '$2=="OK"{n++} END{print n+0}' "$report/status.tsv") == 8 ]]
echo 'PASS: full report'
mv "$root/bin/git" "$root/git.saved"
run 2
grep -Fx $'git\tMISSING\t127' "$report/status.tsv"
mv "$root/git.saved" "$root/bin/git"
echo 'PASS: missing tool'
printf 'private\n' > "$root/denied"
chmod 000 "$root/denied"
mv "$root/bin/gcc" "$root/gcc.saved"
printf '#!/bin/bash\nexec cat -- %q\n' "$root/denied" > "$root/bin/gcc"
chmod 700 "$root/bin/gcc"
run 2
grep -E '^compiler[[:space:]]FAILED[[:space:]][1-9][0-9]*$' "$report/status.tsv"
grep -F 'Permission denied' "$report/compiler.err"
rm -- "$root/bin/gcc"
mv "$root/gcc.saved" "$root/bin/gcc"
echo 'PASS: permission denial'
chmod 500 "$root/unwritable"
rc=0
PATH="$root/bin" /bin/bash "$src/collector.sh" "$root/unwritable" || rc=$?
[[ $rc == 73 ]]
echo 'PASS: unwritable destination'
mv "$root/bin/git" "$root/git.saved"
printf '#!/bin/bash\nexec sleep 20\n' > "$root/bin/git"
chmod 700 "$root/bin/git"
run 2
grep -Fx $'git\tFAILED\t124' "$report/status.tsv"
echo 'PASS: timeout'
echo 'PASS: supplemental P01 test suite'
