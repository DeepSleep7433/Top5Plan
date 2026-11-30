#!/usr/bin/env bash
# Install/refresh the HK auto-deploy timer from the checked-out repo.
# Run as root after the first manual clone at /opt/t5/app.
set -euo pipefail
REPO_DIR=${T5_REPO_DIR:-/opt/t5/app}
UNIT_DIR=/etc/systemd/system

install -d -m 755 /opt/t5/logs /opt/t5/backups /var/www/t5/downloads
chown caddy:caddy /var/www/t5/downloads
chmod 755 "$REPO_DIR/deploy/scripts/auto-deploy.sh" "$REPO_DIR/deploy/scripts/publish-updates.py"
install -m 644 "$REPO_DIR/deploy/systemd/t5-autodeploy.service" "$UNIT_DIR/t5-autodeploy.service"
install -m 644 "$REPO_DIR/deploy/systemd/t5-autodeploy.timer" "$UNIT_DIR/t5-autodeploy.timer"
systemctl daemon-reload
systemctl enable --now t5-autodeploy.timer
systemctl start t5-autodeploy.service || true
systemctl --no-pager --full status t5-autodeploy.timer t5-autodeploy.service || true
