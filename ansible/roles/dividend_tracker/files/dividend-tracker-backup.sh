#!/usr/bin/env bash
# Nightly backup of Dividend Tracker's database, newest 7 kept. From carl-castillo-infra.
# Runs as dividends-backup, from dividend-tracker-backup.timer.
# By hand: sudo systemctl start dividend-tracker-backup
set -euo pipefail

dir=/var/lib/dividend-tracker/backups
keep=7
stamp=$(date -u +%Y-%m-%dT%H%M%SZ)

# Under another name first, so an unfinished file never counts as a backup. pg_restore then
# reads all of it back, without a database, to prove it's complete, and the holdings are
# counted in what it read.
pg_dump --host=/run/postgresql --format=custom --file="$dir/unfinished.dump" dividends
pg_restore --file=/dev/null "$dir/unfinished.dump"
holdings=$(pg_restore --data-only --table=holdings --file=- "$dir/unfinished.dump" |
  awk '/^COPY public.holdings /{on = 1; next} $0 == "\\."{on = 0} on{n++} END{print n + 0}')
mv "$dir/unfinished.dump" "$dir/dividends-$stamp.dump"

# The names sort by date. :? stops the script if a name is ever empty.
find "$dir" -maxdepth 1 -name 'dividends-*.dump' -printf '%f\n' | sort -r | tail -n +$((keep + 1)) |
  while read -r old; do rm -f "${dir:?}/${old:?}"; done
kept=$(find "$dir" -maxdepth 1 -name 'dividends-*.dump' | wc -l)
echo "backup: dividends-$stamp.dump ($holdings holdings); $kept kept"
