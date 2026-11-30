#!/usr/bin/env bash
# Pull the latest main branch from the private Gitea mirror, build the Go
# service, apply migrations via t5d startup, health-check, and roll back the
# previous image on failure.
#
# Intended to run as root from a systemd timer on the HK host. The repository
# checkout is a read-only deployment mirror; never edit files in it by hand.
set -Eeuo pipefail

REPO_DIR=${T5_REPO_DIR:-/opt/t5/app}
ENV_FILE=${T5_ENV_FILE:-/etc/t5/t5.env}
STATE_DIR=${T5_STATE_DIR:-/opt/t5}
LOG_DIR=${T5_LOG_DIR:-$STATE_DIR/logs}
BACKUP_DIR=${T5_BACKUP_DIR:-$STATE_DIR/backups}
LOCK_FILE=${T5_DEPLOY_LOCK:-/run/lock/t5-autodeploy.lock}
GIT_REMOTE=${T5_GIT_REMOTE:-origin}
GIT_BRANCH=${T5_GIT_BRANCH:-main}
CONTAINER=${T5_CONTAINER:-t5-t5d-1}
HEALTH_TIMEOUT_SECONDS=${T5_HEALTH_TIMEOUT_SECONDS:-120}

install -d -m 755 "$STATE_DIR" "$LOG_DIR" "$BACKUP_DIR"
STAMP=$(date -u +%Y%m%dT%H%M%SZ)
LOG_FILE="$LOG_DIR/deploy-$STAMP.log"
exec > >(tee -a "$LOG_FILE") 2>&1

log() { printf '%s %s\n' "$(date -u +%FT%TZ)" "$*"; }

exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  log "another deployment is already running; skipping"
  exit 0
fi

[ -f "$ENV_FILE" ] || { log "missing env file: $ENV_FILE"; exit 1; }
[ -d "$REPO_DIR/.git" ] || { log "missing deployment checkout: $REPO_DIR"; exit 1; }

export T5_ENV_FILE="$ENV_FILE"
export T5_VERSION
export GIT_SSH_COMMAND="ssh -i /etc/t5/deploy_key -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new"

cd "$REPO_DIR"
log "fetching $GIT_REMOTE/$GIT_BRANCH"
git fetch --prune "$GIT_REMOTE" "$GIT_BRANCH"
REMOTE_SHA=$(git rev-parse "$GIT_REMOTE/$GIT_BRANCH")
CURRENT_SHA=$(git rev-parse HEAD)

if [ "$REMOTE_SHA" = "$CURRENT_SHA" ]; then
  log "already current at $CURRENT_SHA"
  if ! curl -fsS --max-time 5 http://127.0.0.1:8080/readyz >/dev/null; then
    log "source is current but t5d is unhealthy; restarting existing image"
    docker compose --env-file "$ENV_FILE" --profile bundled-db up -d --no-build --no-deps t5d
  fi
  exit 0
fi

log "new commit detected: $CURRENT_SHA -> $REMOTE_SHA"
VERSION_FILE="$REPO_DIR/VERSION"
if [ ! -f "$VERSION_FILE" ]; then
  log "missing VERSION file in new commit"
  exit 1
fi
T5_VERSION=$(tr -d '[:space:]' < "$VERSION_FILE")
if [ -z "$T5_VERSION" ]; then
  log "empty VERSION file"
  exit 1
fi
export T5_VERSION
log "target app version: $T5_VERSION"

# Keep a consistent pre-deploy database backup. Migrations are forward-only,
# so this is the recovery point if an incompatible schema change is shipped.
if docker compose --env-file "$ENV_FILE" --profile bundled-db ps mysql 2>/dev/null | grep -q 'Up'; then
  BACKUP_FILE="$BACKUP_DIR/t5-pre-deploy-$STAMP.sql.gz"
  log "backing up MySQL to $BACKUP_FILE"
  if docker compose --env-file "$ENV_FILE" --profile bundled-db exec -T mysql sh -c \
      'exec mysqldump --single-transaction --quick --routines --triggers --events --set-gtid-purged=OFF --default-character-set=utf8mb4 -uroot -p"$MYSQL_ROOT_PASSWORD" "$MYSQL_DATABASE"' \
      | gzip -9 > "$BACKUP_FILE"; then
    sha256sum "$BACKUP_FILE" > "$BACKUP_FILE.sha256"
  else
    log "database backup failed; refusing to deploy"
    rm -f "$BACKUP_FILE"
    exit 1
  fi
  ls -1t "$BACKUP_DIR"/t5-pre-deploy-*.sql.gz 2>/dev/null | tail -n +8 | xargs -r rm -f
  find "$BACKUP_DIR" -name 't5-pre-deploy-*.sql.gz.sha256' -mtime +30 -delete
fi

# Preserve the current image for a fast rollback. The first deployment has no
# previous image, in which case rollback falls back to the old source tree.
if docker image inspect t5-t5d:latest >/dev/null 2>&1; then
  docker tag t5-t5d:latest t5-t5d:previous
  HAVE_PREVIOUS_IMAGE=1
else
  HAVE_PREVIOUS_IMAGE=0
fi

log "checking out $REMOTE_SHA"
git reset --hard "$REMOTE_SHA"
git clean -fd

log "building t5d $T5_VERSION"
if ! docker compose --env-file "$ENV_FILE" --profile bundled-db build t5d; then
  log "build failed; source checkout remains at $REMOTE_SHA but running image is unchanged"
  printf '{"status":"build_failed","commit":"%s","previous_commit":"%s","version":"%s","time":"%s"}\n' \
    "$REMOTE_SHA" "$CURRENT_SHA" "$T5_VERSION" "$STAMP" > "$STATE_DIR/state.json"
  exit 1
fi

log "recreating t5d"
docker compose --env-file "$ENV_FILE" --profile bundled-db up -d --no-build --no-deps t5d

healthy=0
for _ in $(seq 1 $((HEALTH_TIMEOUT_SECONDS / 2))); do
  status=$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$CONTAINER" 2>/dev/null || true)
  if [ "$status" = "healthy" ] && curl -fsS --max-time 5 http://127.0.0.1:8080/readyz >/dev/null; then
    healthy=1
    break
  fi
  sleep 2
done

if [ "$healthy" != "1" ]; then
  log "health check failed for $REMOTE_SHA; starting rollback"
  if [ "$HAVE_PREVIOUS_IMAGE" = "1" ]; then
    docker tag t5-t5d:previous t5-t5d:latest
    docker compose --env-file "$ENV_FILE" --profile bundled-db up -d --no-build --no-deps --force-recreate t5d || true
    for _ in $(seq 1 30); do
      status=$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$CONTAINER" 2>/dev/null || true)
      [ "$status" = "healthy" ] && break
      sleep 2
    done
  fi
  git reset --hard "$CURRENT_SHA"
  git clean -fd
  printf '{"status":"rolled_back","failed_commit":"%s","restored_commit":"%s","version":"%s","time":"%s"}\n' \
    "$REMOTE_SHA" "$CURRENT_SHA" "$T5_VERSION" "$STAMP" > "$STATE_DIR/state.json"
  log "rollback finished; previous commit restored"
  exit 1
fi

printf '{"status":"healthy","commit":"%s","previous_commit":"%s","version":"%s","time":"%s"}\n' \
  "$REMOTE_SHA" "$CURRENT_SHA" "$T5_VERSION" "$STAMP" > "$STATE_DIR/state.json"
printf '%s\n' "$REMOTE_SHA" > "$STATE_DIR/current_commit"
log "deployment healthy: commit=$REMOTE_SHA version=$T5_VERSION"

# Optional app-update announcements. This file is generated only after real
# signed artifacts have been uploaded and verified; auto-deploy never invents
# a download URL.
UPDATE_MANIFEST="$STATE_DIR/updates.json"
if [ -f "$UPDATE_MANIFEST" ]; then
  log "publishing app update announcements from $UPDATE_MANIFEST"
  if ! python3 "$REPO_DIR/deploy/scripts/publish-updates.py" "$UPDATE_MANIFEST"; then
    log "warning: app update announcement publish failed; deployment stays healthy"
  fi
fi
