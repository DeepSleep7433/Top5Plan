#!/usr/bin/env bash
# Non-destructive HK server credential hygiene check. Prints no secret values.
set -euo pipefail

fail=0
note() { printf '%s\n' "$*"; }
bad() { printf 'FAIL: %s\n' "$*"; fail=1; }

# Credential notes / old backups that must not be left on the server.
for p in \
  /root/1panel-credentials.txt \
  /root/ops-credentials.txt \
  /root/security-backups \
  /root/backups \
  /root/.dsh \
  /root/.dsh-tui \
  /opt/uptime-kuma/.env \
  /opt/uptime-kuma/setup; do
  [ ! -e "$p" ] || bad "legacy credential artifact exists: $p"
done

# No private signing material may be present in the deployment checkout.
if [ -d /opt/t5/app ]; then
  while IFS= read -r p; do
    [ -z "$p" ] || bad "signing private key in deployment checkout: $p"
  done < <(find /opt/t5/app -type f \( -iname '*.pfx' -o -iname '*.p12' -o -iname '*.jks' -o -iname '*.keystore' \) -print 2>/dev/null)
  (cd /opt/t5/app && python3 tools/security-audit.py >/dev/null) || bad "T5 tracked-file security audit failed"
fi

# Required runtime files must not be readable by other users.
for p in /etc/t5/t5.env /etc/t5-auth/auth.env /root/.secrets/cloudflare.ini; do
  if [ -e "$p" ]; then
    mode=$(stat -c '%a' "$p")
    case "$mode" in
      600|640) ;;
      *) bad "runtime secret has unexpected mode $mode: $p" ;;
    esac
  fi
done

# No .env / credential / signing file with "others read" permission under
# service directories. Group-readable service env files such as 640 are allowed.
while IFS= read -r p; do
  [ -z "$p" ] || bad "world-readable credential file: $p"
done < <(find /opt /etc /srv /root -xdev -type f -perm -004 \
  \( -name '.env' -o -name '*.env' -o -iname '*credential*' \
     -o -iname '*.pfx' -o -iname '*.p12' -o -iname '*.jks' -o -iname '*.keystore' \) \
  ! -name '*.env.example' -print 2>/dev/null)

if [ "$fail" -ne 0 ]; then
  note "server security check: FAILED"
  exit 1
fi
note "server security check: OK"
