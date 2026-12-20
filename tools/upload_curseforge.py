#!/usr/bin/env python3
"""Publish the checked ShamanPilot ZIP through the CurseForge author upload API."""

import argparse
import json
import os
from pathlib import Path
import re
import subprocess


ROOT = Path(__file__).resolve().parents[1]
TOC = ROOT / "ShamanPilot" / "ShamanPilot.toc"
FOREVER_GAME_VERSION = 17053  # WoW Forever 1.60.1
API = "https://wow.curseforge.com/api"
OPTIONAL_ADDONS = ("tomtom", "gearpilot-forever")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tag")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    tag = re.fullmatch(r"v([0-9]+\.[0-9]+\.[0-9]+)", args.tag)
    if not tag:
        raise SystemExit("Expected a release tag in the form v1.2.3.")

    fields = dict(re.findall(r"^## ([^:]+):[ \t]*(.+)$", TOC.read_text(encoding="utf-8"), re.MULTILINE))
    version = tag[1]
    if fields.get("Version") != version:
        raise SystemExit("The release tag must match the TOC version.")
    project = fields.get("X-Curse-Project-ID") or os.environ.get("CF_PROJECT_ID", "")
    if not re.fullmatch(r"[1-9][0-9]*", project):
        raise SystemExit("Set the ShamanPilot project ID in the TOC or the CF_PROJECT_ID repository variable.")

    archive = ROOT / "dist" / f"ShamanPilot-{version}.zip"
    notes = ROOT / "docs" / f"RELEASE_{version}.md"
    if not archive.is_file() or not notes.is_file():
        raise SystemExit(f"Missing {archive.name} or {notes.name}.")

    metadata = {
        "displayName": f"ShamanPilot {version}",
        "releaseType": "release",
        "gameVersions": [FOREVER_GAME_VERSION],
        "changelog": notes.read_text(encoding="utf-8"),
        "changelogType": "markdown",
        "relations": {"projects": [
            {"slug": slug, "type": "optionalDependency"} for slug in OPTIONAL_ADDONS
        ]},
    }
    if args.dry_run:
        print(f"Would upload {archive.name} to project {project} for WoW Forever ({FOREVER_GAME_VERSION}).")
        return

    token = os.environ.get("CF_API_TOKEN")
    if not token:
        raise SystemExit("The repository secret CF_API_TOKEN must contain a CurseForge author token.")
    result = subprocess.run(
        ["curl", "-q", "--silent", "--show-error", "--fail-with-body", "--connect-timeout", "30",
         "--max-time", "600", "--header", "@-", "--form-string", f"metadata={json.dumps(metadata)}",
         "--form", f"file=@{archive};type=application/zip", f"{API}/projects/{project}/upload-file"],
        input=f"X-Api-Token: {token}\n", capture_output=True, text=True,
    )
    if result.returncode:
        raise SystemExit(f"CurseForge upload failed: {result.stdout.strip() or result.stderr.strip()}")
    try:
        file_id = json.loads(result.stdout)["id"]
    except (ValueError, KeyError, TypeError):
        raise SystemExit("CurseForge returned no file ID. Check the author dashboard before retrying.") from None
    print(f"CurseForge accepted {archive.name} as file {file_id} for project {project}.")


if __name__ == "__main__":
    main()
