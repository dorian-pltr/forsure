#!/usr/bin/env python3
"""Print an AltStore Classic source for an unsigned Sure release."""

import argparse
import datetime
import hashlib
import json
import plistlib
from pathlib import Path
from urllib.parse import quote
from zipfile import ZipFile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", type=Path)
    parser.add_argument("tag")
    parser.add_argument("--date", required=True, type=datetime.date.fromisoformat)
    args = parser.parse_args()

    repository = "dorian-pltr/sure"
    releases = f"https://github.com/{repository}/releases"
    icon = f"https://raw.githubusercontent.com/{repository}/{args.tag}/public/android-chrome-512x512.png"

    with ZipFile(args.ipa) as archive:
        plists = [
            name for name in archive.namelist()
            if name.startswith("Payload/") and name.count("/") == 2
            and name.endswith(".app/Info.plist")
        ]
        if len(plists) != 1:
            raise ValueError("Expected one main app in the IPA")
        info = plistlib.loads(archive.read(plists[0]))

    version = {
        "version": info["CFBundleShortVersionString"],
        "buildVersion": info["CFBundleVersion"],
        "localizedDescription": f"Sure Community {info['CFBundleShortVersionString']}.{info['CFBundleVersion']} — native positions, allocation and performance.",
        "date": args.date.isoformat(),
        "downloadURL": f"{releases}/download/{quote(args.tag)}/{quote(args.ipa.name)}",
        "size": args.ipa.stat().st_size,
        "minOSVersion": info["MinimumOSVersion"],
    }
    with args.ipa.open("rb") as ipa:
        version["sha256"] = hashlib.file_digest(ipa, "sha256").hexdigest()

    app = {
        "name": "Sure Community",
        "bundleIdentifier": info["CFBundleIdentifier"],
        "developerName": "Sure contributors and dorian-pltr",
        "subtitle": "Companion app for self-hosted Sure",
        "localizedDescription": (
            "Independent Sure fork with a compact navigation bar and a native view "
            "of investment positions, allocation and market returns. "
            "Connect to your own Sure server and sign the IPA before installing."
        ),
        "iconURL": icon,
        "version": version["version"],
        "versionDate": version["date"],
        "downloadURL": version["downloadURL"],
        "size": version["size"],
        "versions": [version],
        "appPermissions": {
            "entitlements": [],
            "privacy": {
                key: value for key, value in info.items() if key.endswith("UsageDescription")
            },
        },
    }
    source = {
        "name": "Sure Community",
        "identifier": "am.sure.community.source",
        "description": "Unsigned iOS releases of the independent Sure fork.",
        "website": f"https://github.com/{repository}",
        "apps": [app],
        "news": [],
    }
    print(json.dumps(source, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
