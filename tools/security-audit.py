#!/usr/bin/env python3
"""Fail if tracked files contain obvious secrets or signing private keys.

This is a lightweight pre-commit/CI guard, not a replacement for a full secret
scanner. It intentionally prints file/line/reason only, never the secret value.
"""
from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAX_BYTES = 1_500_000
SKIP_SUFFIXES = {
    ".png", ".jpg", ".jpeg", ".gif", ".webp", ".ico", ".zip", ".gz",
    ".apk", ".exe", ".dll", ".so", ".bin", ".sqlite", ".db", ".woff",
    ".woff2", ".ttf", ".otf", ".pfx", ".p12", ".jks", ".keystore",
}

FORBIDDEN_TRACKED_SUFFIXES = {".pfx", ".p12", ".jks", ".keystore"}
KNOWN_FORBIDDEN_LITERALS = (
    "t5msix2026",
    "t5test2026",
    "PalAdmin-HK2026",
    "PZPanel-HK2026",
    "Umami-HK-2026",
    "Kuma-HK-2026",
    "PalDash-HK2026",
    "PZAdmin",
)
PATTERNS = [
    ("private-key", re.compile(r"-----BEGIN (?:OPENSSH|RSA|EC|PRIVATE) KEY-----")),
    ("cloudflare-token", re.compile(r"cfut_[A-Za-z0-9_-]{10,}")),
    ("github-token", re.compile(r"gh[pousr]_[A-Za-z0-9]{20,}")),
    ("openai-key", re.compile(r"sk-[A-Za-z0-9]{20,}")),
    ("aws-access-key", re.compile(r"\bAKIA[0-9A-Z]{16}\b")),
    (
        "bearer-token",
        re.compile(r"(?i)(?:authorization|auth)\s*[:=]\s*[\"']?Bearer\s+[A-Za-z0-9._~+/=-]{16,}"),
    ),
    (
        "url-password",
        re.compile(r"[a-z][a-z0-9+.-]*://[^/\s:@]+:[^/\s@]{4,}@", re.I),
    ),
]
SECRET_ASSIGNMENT = re.compile(
    r"^\s*(?:export\s+)?([A-Za-z0-9_.-]+)\s*[:=]\s*[\"']?([^\"'\s#]+)",
    re.I,
)
SECRET_KEY = re.compile(
    r"(?:^|_)(?:PASSWORD|PASSWD|SECRET|TOKEN|API_KEY|APIKEY|DSN|PRIVATE_KEY|CREDENTIAL)$",
    re.I,
)
PLACEHOLDER = re.compile(
    r"(?:CHANGE_ME|change-me|changeme|REPLACE|required|optional|example|your[-_]|"
    r"paired-device-token|device-token|"
    r"<[^>]*>|\$\{[^}]+\}|密码|数据库密码|同一个|独立强密码|\.\.\.|tcp\(|https?://|[\[\]()$])",
    re.I,
)


def tracked_files() -> list[Path]:
    out = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT)
    return [ROOT / p.decode() for p in out.split(b"\0") if p]


def main() -> int:
    findings: list[str] = []
    for path in tracked_files():
        rel = path.relative_to(ROOT)
        if rel.as_posix() == "tools/security-audit.py":
            continue
        if path.suffix.lower() in FORBIDDEN_TRACKED_SUFFIXES:
            findings.append(f"{rel}: tracked signing/private-key file")
            continue
        if path.suffix.lower() in SKIP_SUFFIXES:
            continue
        try:
            if path.stat().st_size > MAX_BYTES:
                continue
            data = path.read_bytes()
        except OSError:
            continue
        if b"\0" in data:
            continue
        text = data.decode("utf-8", "ignore")
        for literal in KNOWN_FORBIDDEN_LITERALS:
            if literal in text:
                findings.append(f"{rel}: known credential literal")
        for line_no, line in enumerate(text.splitlines(), 1):
            for reason, pattern in PATTERNS:
                if pattern.search(line):
                    findings.append(f"{rel}:{line_no}: {reason}")
            match = SECRET_ASSIGNMENT.match(line)
            if (
                match
                and SECRET_KEY.search(match.group(1))
                and len(match.group(2)) >= 12
                and not PLACEHOLDER.search(match.group(2))
            ):
                findings.append(f"{rel}:{line_no}: non-placeholder secret assignment ({match.group(1)})")
    if findings:
        print("Security audit failed:", file=sys.stderr)
        for item in sorted(set(findings)):
            print(" -", item, file=sys.stderr)
        return 1
    print(f"Security audit passed ({len(tracked_files())} tracked files).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
