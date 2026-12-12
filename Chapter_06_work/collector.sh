#!/bin/bash
# Bash + GNU coreutils host collector. Run with a trusted PATH.
set -u -o pipefail
umask 077
export LC_ALL=C
if (( $# != 1 )); then printf 'usage: %s OUTPUT_PARENT\n' "$0" >&2; exit 64; fi
parent=$1
[[ -d $parent && -w $parent ]] || { echo 'Output parent unavailable' >&2; exit 73; }
# Parent must be trusted, owned by the caller, not writable by others.
[[ -O $parent && ! -L $parent ]] || { echo 'Untrusted parent' >&2; exit 73; }
mode=$(stat -c %a -- "$parent") || exit 73
(( (8#$mode & 0022) == 0 )) || { echo 'Parent is group/world writable' >&2; exit 73; }
for tool in mktemp date timeout stat; do command -v "$tool" >/dev/null || exit 69; done
stamp=$(date -u +%Y%m%dT%H%M%SZ) || exit 74
report=$(mktemp -d -- "$parent/report-$stamp.XXXXXXXX") || exit 73
# INCOMPLETE marker remains if interrupted; never delete diagnostic evidence.
: > "$report/INCOMPLETE" || exit 74
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'rc=$?; if (( rc != 0 )); then printf "collector exit=%d report=%s\n" "$rc" "$report" >&2; fi' EXIT
printf 'check\tstate\texit\n' > "$report/status.tsv" || exit 74
failures=0
record() { printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$report/status.tsv" || exit 74; }
collect() {
    local label=$1 rc=0
    shift
    if ! command -v "$1" >/dev/null 2>&1; then
        record "$label" MISSING 127
        failures=$((failures+1)); return 0
    fi
    # Bound each command's file output (Bash ulimit -f in 1024-byte units).
    # Explicit return status; no eval or shell-string interpolation.
    if (ulimit -f 1024 || exit 125; exec timeout -k 2s 5s "$@") > "$report/$label.txt" 2> "$report/$label.err"; then
        record "$label" OK 0
    else
        rc=$?
        record "$label" FAILED "$rc"
        failures=$((failures+1))
    fi
}
printf 'timestamp_utc=%s\n' "$stamp" > "$report/metadata.txt" || exit 74
collect kernel uname -srmo
collect memory cat /proc/meminfo
collect cpu cat /proc/stat
collect processes ps -e -o pid,ppid,stat,pcpu,rss
collect filesystem df -P -k -- "$parent"
collect compiler gcc --version
collect build_tool make --version
collect git git --version
printf 'failed_checks=%s\n' "$failures" >> "$report/metadata.txt" || exit 74
rm -- "$report/INCOMPLETE" || exit 74
printf '%s\n' "$report"
if (( failures > 0 )); then exit 2; fi
exit 0
