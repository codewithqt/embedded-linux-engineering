#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
mkdir logs
printf '%s\n' 'INFO boot' 'ERROR timeout' > 'logs/board A.log'
printf '%s\n' 'ERROR timeout' 'ERROR checksum' > 'logs/board B.log'
printf '%s\n' 'INFO ready' > $'logs/board\nC.log'
find logs -type f -name '*.log' -print0 > inventory
count=0
: > matches
while IFS= read -r -d '' file; do
    count=$((count + 1))
    if grep -h '^ERROR ' -- "$file" >> matches; then
        :
    else
        rc=$?
        if (( rc != 1 )); then exit "$rc"; fi
    fi
done < inventory
[[ $count -eq 3 ]]
sort matches | uniq -c | awk '{print $1, $2, $3}' > actual
printf '%s\n' '1 ERROR checksum' '2 ERROR timeout' > expected
diff -u expected actual
printf '%s\n' 42 > original
ln original hard
ln -s original soft
[[ original -ef hard && -L soft ]]
rm -- original
[[ $(cat hard) == 42 && -L soft && ! -e soft ]]
if false | true; then
    printf '%s\n' 'unexpected pipeline success' >&2
    exit 1
fi
printf '%s\n' 'PASS: 3 filenames, error counts, links and pipeline status'
