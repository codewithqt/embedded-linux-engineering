#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
if (( EUID == 0 )); then
    printf '%s\n' 'Run as an ordinary non-root user' >&2
    exit 2
fi
work=$(mktemp -d)
cleanup() {
    chmod u+rwx -- "$work/spool" 2>/dev/null || :
    rm -rf -- "$work"
}
trap cleanup EXIT
cd "$work"
printf '%s\n' 'DTC=P1234' > report.txt
chmod 640 report.txt
[[ $(stat -c %a report.txt) == 640 ]]
mkdir spool
printf '%s\n' 'fault=timeout' > spool/fault.txt
chmod 644 spool/fault.txt
chmod 600 spool
if cat spool/fault.txt > denied.out 2> denied.err; then
    printf '%s\n' 'Expected directory traversal denial did not occur' >&2
    exit 1
fi
chmod 700 spool
[[ $(cat spool/fault.txt) == fault=timeout ]]
(
    umask 027
    touch newfile
    mkdir newdir
    [[ $(stat -c %a newfile) == 640 ]]
    [[ $(stat -c %a newdir) == 750 ]]
)
truncate -s 1048576 sparse.bin
[[ $(stat -c %s sparse.bin) == 1048576 ]]
stat -c 'logical=%s allocated_blocks=%b block_unit=%B' sparse.bin
du -h sparse.bin
du --apparent-size -h sparse.bin
df -h "$work"
df -i "$work"
if command -v findmnt >/dev/null 2>&1; then findmnt -T "$work"; fi
printf '%s\n' 'PASS: mode, traversal, umask and storage observations'
