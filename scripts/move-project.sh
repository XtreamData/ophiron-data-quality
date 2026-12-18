#!/usr/bin/env bash
# Moves an installation from before the rename (Docker project "talaxia-dq": containers talaxia-dq-dq-server-1 and
# talaxia-dq-dq-web-1, volume talaxia-dq_dq-data) to the project "ophiron-dq". Run by scripts/update.sh, from the
# repository's folder, after the new images are built; does nothing when .env does not name the old project.
#
# Docker can't rename a volume, so the data is copied into a new one (ophiron-dq_dq-data) while the server is stopped,
# then checked. The old volume is kept: remove it once Data Quality runs well (docker volume rm talaxia-dq_dq-data).
# If anything fails, the old containers start again and .env is left as it was.
set -euo pipefail

old=talaxia-dq
new=ophiron-dq
data=/var/lib/ophiron-dq
grep -qs "^COMPOSE_PROJECT_NAME=$old\$" .env || exit 0

old_volume=${old}_dq-data
new_volume=${new}_dq-data
if ! docker volume inspect "$old_volume" > /dev/null 2>&1; then
  # nothing to move (the old installation never started): just drop the old project name
  grep -v "^COMPOSE_PROJECT_NAME=$old\$" .env > .env.tmp || true
  cat .env.tmp > .env && rm -f .env.tmp
  exit 0
fi

# the copy runs in the new server image (it has sh and cp), with the new volume at its data folder
in_new() { # command
  docker compose -p "$new" run --rm --no-deps -T --user 0 --entrypoint sh -v "$old_volume:/from:ro" dq-server -c "$1"
}

if docker volume inspect "$new_volume" > /dev/null 2>&1 && [ -n "$(in_new "ls -A $data")" ]; then
  echo "Both $old_volume and $new_volume hold data: nothing was moved." >&2
  echo "Keep the one in use and remove the other (docker volume rm ...), then run scripts/update.sh again." >&2
  exit 1
fi

echo "Moving Data Quality to the Docker project \"$new\" (containers ${new}-dq-server-1 and ${new}-dq-web-1)."

back() { # what failed
  echo "$1. Starting the old containers again; nothing was changed in $old_volume or .env." >&2
  # the new volume was empty before: what the failed copy left in it goes, so the next update can try again
  docker volume rm "$new_volume" > /dev/null 2>&1 || true
  docker compose -p "$old" up -d >&2 || true
  exit 1
}

echo "Stopping the old containers; their data volume ($old_volume) is kept."
docker compose -p "$old" down || back "Stopping the old containers failed"

echo "Copying the data into $new_volume..."
in_new "cp -a /from/. $data/" || back "The copy into $new_volume failed"
# the same files, the same sizes and owners, and the database byte for byte
check='cd /from && find . | sort > /tmp/a && cd '"$data"' && find . | sort > /tmp/b && cmp -s /tmp/a /tmp/b'
check="$check"' && [ "$(cd /from && find . -type f -exec stat -c "%n %s %u" {} + | sort)" = "$(cd '"$data"' && find . -type f -exec stat -c "%n %s %u" {} + | sort)" ]'
check="$check"' && { [ ! -f /from/dq.db ] || cmp -s /from/dq.db '"$data"'/dq.db; }'
in_new "$check" || back "The copy in $new_volume differs from $old_volume"

grep -v "^COMPOSE_PROJECT_NAME=$old\$" .env > .env.tmp || true
cat .env.tmp > .env && rm -f .env.tmp
echo "Moved. Once Data Quality runs well, remove the old volume: docker volume rm $old_volume"
