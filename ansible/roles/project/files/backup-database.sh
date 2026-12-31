#!/usr/bin/env bash
# Backs up one project's database and keeps the newest 7. From carl-castillo-infra.
# Run every night by the project's own timer, as its own account. By hand, for example:
#   sudo systemctl start dividend-tracker-backup
set -euo pipefail

database=$1
table=$2 # its rows are counted for the log
dir=$3
keep=7
stamp=$(date -u +%Y-%m-%dT%H%M%SZ)

# Under another name first, so an unfinished file never counts as a backup. pg_restore then
# reads all of it back, without a database, to prove it's complete, and the rows are counted
# in what it read.
pg_dump --host=/run/postgresql --format=custom --file="$dir/unfinished.dump" "$database"
pg_restore --file=/dev/null "$dir/unfinished.dump"
rows=$(pg_restore --data-only --table="$table" --file=- "$dir/unfinished.dump" |
  awk '/^COPY /{on = 1; next} $0 == "\\."{on = 0} on{n++} END{print n + 0}')
mv "$dir/unfinished.dump" "$dir/$database-$stamp.dump"

# The names sort by date. :? stops the script if a name is ever empty.
find "$dir" -maxdepth 1 -name "$database-*.dump" -printf '%f\n' | sort -r | tail -n +$((keep + 1)) |
  while read -r old; do rm -f "${dir:?}/${old:?}"; done
kept=$(find "$dir" -maxdepth 1 -name "$database-*.dump" | wc -l)
echo "backup: $database-$stamp.dump ($rows $table); $kept kept"
