#!/usr/bin/env python3
"""Publish T5 app update announcements from a JSON manifest.

The manifest is an array of objects with:
  platform, version, url, sha256, notes, channel, mandatory

This script intentionally only republishes existing, already-uploaded
artifacts. It does not build or upload any file.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys

ENV_FILE = "/etc/t5/t5.env"
COMPOSE_PROJECT_DIR = "/opt/t5/app/deploy"


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: publish-updates.py /opt/t5/updates.json", file=sys.stderr)
        return 2
    path = sys.argv[1]
    with open(path, encoding="utf-8-sig") as f:
        items = json.load(f)
    if not isinstance(items, list):
        print("updates manifest must be a JSON array", file=sys.stderr)
        return 2
    for item in items:
        cmd = [
            "docker", "compose",
            "--project-directory", COMPOSE_PROJECT_DIR,
            "--env-file", ENV_FILE,
            "--profile", "bundled-db",
            "exec", "-T", "t5d", "/app/t5d", "publish-release",
            "-platform", str(item["platform"]),
            "-version", str(item["version"]),
            "-url", str(item["url"]),
            "-sha256", str(item["sha256"]),
            "-notes", str(item.get("notes", "")),
            "-channel", str(item.get("channel", "stable")),
        ]
        if item.get("mandatory"):
            cmd.append("-mandatory")
        print("publishing:", item.get("platform"), item.get("version"))
        env = dict(os.environ, T5_ENV_FILE=ENV_FILE)
        subprocess.run(cmd, check=True, env=env)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
