#!/usr/bin/env bash
# Installs or updates Ophiron Data Quality on this server and restarts it.
#
#   scripts/update.sh            the latest version (the main branch)
#   scripts/update.sh 0.1.0      a released version (its Git tag v0.1.0), for example to go back to it
#
# Data Quality fetches its JDBC drivers from the studio (Ophiron Web Studio 0.65.0 or later), so the studio must be
# installed and running. Its folder is found at ~/ophiron-web-studio (or ~/talaxia-web-studio, its folder before it was
# renamed), or set OPHIRON_STUDIO_DIR in .env (next to this repository's docker-compose.yml). The first time, this
# script makes the token both use (OPHIRON_DQ_TOKEN), writes it into both .env files and restarts the studio's server so
# it takes it.
#
# Ophiron was called Talaxia before 0.8.0. The first update to 0.8.0 needs this command twice: the first run (by the
# script from before) stops with "run scripts/update.sh (again)"; the second renames the settings and starts the server.
set -euo pipefail
cd "$(dirname "$0")/.."

# Refuse to run anywhere but a checkout of Data Quality: run in another repository (the studio, say), "docker compose up"
# would start that repository's stack a second time under this folder's name.
is_dq() { # folder
  grep -qsE '^name: (ophiron|talaxia)-dq$' "$1/docker-compose.yml" && grep -qs '^  dq-server:' "$1/docker-compose.yml"
}
origin=$(git remote get-url origin 2>/dev/null || true)
if ! is_dq . || [ -z "$origin" ] || ! printf '%s' "$origin" | grep -qiE '(ophiron|talaxia)-data-quality(\.git)?/?$'; then
  echo "$(pwd) is not a checkout of Ophiron Data Quality (its Git origin: ${origin:-none})." >&2
  echo "Nothing was changed. Clone it into its own folder and run the script from there:" >&2
  echo "  git clone https://github.com/XtreamData/ophiron-data-quality ~/ophiron-data-quality" >&2
  echo "  ~/ophiron-data-quality/scripts/update.sh" >&2
  exit 1
fi

getenv() { grep -s "^$2=" "$1" | tail -1 | cut -d= -f2- || true; }

studio=$(getenv .env OPHIRON_STUDIO_DIR)
studio=${studio:-$(getenv .env TALAXIA_STUDIO_DIR)}
if [ -z "$studio" ]; then
  studio=$HOME/ophiron-web-studio
  if [ ! -f "$studio/docker-compose.yml" ] && [ -f "$HOME/talaxia-web-studio/docker-compose.yml" ]; then
    studio=$HOME/talaxia-web-studio
  fi
fi
if [ ! -f "$studio/docker-compose.yml" ]; then
  echo "The studio is not at $studio. Put its folder in .env, for example:" >&2
  echo "  echo OPHIRON_STUDIO_DIR=/home/me/ophiron-web-studio >> .env" >&2
  exit 1
fi
if [ "$(cd "$studio" && pwd -P)" = "$(pwd -P)" ] || is_dq "$studio" || ! grep -qsE '^[[:space:]]{2,4}server:[[:space:]]*$' "$studio/docker-compose.yml"; then
  echo "$studio does not hold the studio (Ophiron Web Studio): its docker-compose.yml has no \"server\" service," >&2
  echo "or it is Data Quality itself. Nothing was changed. Set the studio's folder in .env (OPHIRON_STUDIO_DIR)." >&2
  exit 1
fi

if [ "${1:-}" != "--checked-out" ]; then
  # The repository was called talaxia-data-quality before 0.8.0: GitHub forwards the old address; once the new one
  # answers, the checkout uses it
  if printf '%s' "$origin" | grep -qi 'talaxia-data-quality'; then
    renamed=$(printf '%s' "$origin" | sed 's/talaxia-data-quality/ophiron-data-quality/I')
    if git ls-remote --quiet "$renamed" HEAD > /dev/null 2>&1; then
      git remote set-url origin "$renamed"
      echo "The repository is now $renamed."
    fi
  fi
  git fetch --quiet --tags origin
  if [ $# -gt 0 ]; then
    tag="v${1#v}"
    if ! git rev-parse --quiet --verify "refs/tags/$tag" > /dev/null; then
      echo "There is no Data Quality version $tag. Released versions:" >&2
      git tag --list 'v*' --sort=-v:refname | head -10 >&2
      exit 1
    fi
    git checkout --quiet "$tag"
  else
    git checkout --quiet main
    git pull --quiet --ff-only origin main
  fi
  # go on with the update script of the version just checked out: its steps are the ones that version needs
  exec bash scripts/update.sh --checked-out
fi

# the studio must be 0.65.0 or later (Ophiron); settings left in its .env under their old names (TALAXIA_...) are fine:
# the studio reads them too, and so does this script
studio_version=$(tr -d '[:space:]' < "$studio/VERSION" 2>/dev/null || true)
if [ -z "$studio_version" ] || [ "$(printf '%s\n%s\n' 0.65.0 "$studio_version" | sort -V | head -1)" != 0.65.0 ]; then
  echo "The studio at $studio is version ${studio_version:-unknown}; Data Quality needs 0.65.0 or later. Update the studio first:" >&2
  echo "  cd $studio && scripts/update.sh" >&2
  exit 1
fi
# a studio setting by its new name, else by its old one
studioenv() { local v; v=$(getenv "$studio/.env" "OPHIRON_$1"); [ -n "$v" ] || v=$(getenv "$studio/.env" "TALAXIA_$1"); printf '%s' "$v"; }

touch .env
chmod 600 .env
setenv() { # file key value
  grep -v "^$2=" "$1" > "$1.tmp" 2>/dev/null || true
  echo "$2=$3" >> "$1.tmp"
  mv "$1.tmp" "$1"
  chmod 600 "$1"
}

# Talaxia is Ophiron since 0.8.0: the settings in .env get their new names (a copy of the file is kept), and an
# installation from before is marked as the Docker project talaxia-dq, which it leaves below (scripts/move-project.sh)
if grep -qs '^TALAXIA_' .env || docker ps -a -q --filter label=com.docker.compose.project=talaxia-dq 2>/dev/null | grep -q .; then
  had_old=$(grep -c '^TALAXIA_' .env || true)
  [ -f .env.before-ophiron ] || cp -p .env .env.before-ophiron
  # an old name becomes the new one; dropped when the new one is there already
  awk 'NR == FNR { if ($0 ~ /^OPHIRON_[A-Z0-9_]*=/) have[substr($0, 1, index($0, "=") - 1)] = 1; next }
         /^TALAXIA_[A-Z0-9_]*=/ { k = "OPHIRON_" substr($0, 9, index($0, "=") - 9); if (k in have) next; sub(/^TALAXIA_/, "OPHIRON_") }
         { print }' .env .env > .env.renamed
  cat .env.renamed > .env && rm -f .env.renamed
  grep -qs '^COMPOSE_PROJECT_NAME=' .env || echo "COMPOSE_PROJECT_NAME=talaxia-dq" >> .env
  [ "${had_old:-0}" = 0 ] || echo "Talaxia is now Ophiron: the settings in .env have their new names (OPHIRON_...); the old file is .env.before-ophiron."
fi

# the time zone and the network are the studio's (a studio installed before 0.65.0 keeps its network "talaxia")
value=$(getenv "$studio/.env" TZ)
[ -n "$value" ] && setenv .env TZ "$value"
value=$(studioenv NETWORK)
[ -n "$value" ] && setenv .env OPHIRON_NETWORK "$value"

# Data Quality wrote the drivers token into the studio's .env as TALAXIA_DQ_TOKEN before 0.8.0: it gets its new name there
# too (same value, so the studio, which reads both names, needs no restart)
if grep -qs '^TALAXIA_DQ_TOKEN=' "$studio/.env"; then
  if grep -qs '^OPHIRON_DQ_TOKEN=.' "$studio/.env"; then
    grep -v '^TALAXIA_DQ_TOKEN=' "$studio/.env" > "$studio/.env.tmp" || true
  else
    sed 's/^TALAXIA_DQ_TOKEN=/OPHIRON_DQ_TOKEN=/' "$studio/.env" > "$studio/.env.tmp"
  fi
  cat "$studio/.env.tmp" > "$studio/.env" && rm -f "$studio/.env.tmp"
  echo "The drivers token in the studio's .env has its new name (OPHIRON_DQ_TOKEN)."
fi

# the drivers token: the studio's if it has one, else a new one for both
mine=$(getenv .env OPHIRON_DQ_TOKEN)
theirs=$(studioenv DQ_TOKEN)
if [ -n "$theirs" ]; then
  [ "$mine" = "$theirs" ] || setenv .env OPHIRON_DQ_TOKEN "$theirs"
else
  token=${mine:-$(head -c 32 /dev/urandom | base64 | tr -d '/+=\n' | head -c 40)}
  setenv .env OPHIRON_DQ_TOKEN "$token"
  touch "$studio/.env"
  setenv "$studio/.env" OPHIRON_DQ_TOKEN "$token"
  echo "Gave the studio the drivers token (OPHIRON_DQ_TOKEN); restarting only its server to take it."
  # --no-deps: recreate the server container alone, leaving the studio's database and other services running
  (cd "$studio" && docker compose up -d --no-deps server)
fi

network=$(getenv .env OPHIRON_NETWORK)
network=${network:-ophiron}
if ! docker network inspect "$network" > /dev/null 2>&1; then
  echo "The studio's network \"$network\" does not exist yet: update and start the studio first:" >&2
  echo "  cd $studio && scripts/update.sh" >&2
  exit 1
fi

# An installation from before the rename runs as the Docker project talaxia-dq (COMPOSE_PROJECT_NAME in .env): it moves
# to ophiron-dq, with its data copied into a new volume (scripts/move-project.sh; the old volume is kept)
if grep -qs '^COMPOSE_PROJECT_NAME=talaxia-dq$' .env; then
  docker compose -p ophiron-dq build
  bash scripts/move-project.sh
fi

echo "Building and starting Ophiron Data Quality $(cat VERSION) ($(git describe --tags --always))..."
docker compose up -d --build
docker compose ps
echo
port=$(getenv .env OPHIRON_DQ_PORT)
echo "Done. Open http://$(hostname -I 2>/dev/null | awk '{print $1}'):${port:-8090} and sign in as admin. The first time, the password"
echo "is OPHIRON_DQ_ADMIN_PASSWORD from .env, or the one the server printed: docker compose logs dq-server | grep 'initial admin'"
