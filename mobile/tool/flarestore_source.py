#!/usr/bin/env python3
"""Merge an unsigned ForSure release into the FlareStore catalog and print it."""

import argparse
import datetime
import hashlib
import json
import plistlib
import subprocess
from pathlib import Path
from urllib.parse import quote
from zipfile import ZipFile


def is_legacy_calver(version_str):
    parts = tuple(map(int, version_str.split(".")))
    return bool(parts and parts[0] >= 2000)


def version_key(entry):
    parts = tuple(map(int, entry["version"].split(".")))
    # SemVer (1.0.0+) supersedes the early upstream-mirrored CalVer (2026.x).
    epoch = 0 if parts and parts[0] >= 2000 else 1
    return epoch, parts, int(entry["buildVersion"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", type=Path)
    parser.add_argument("tag")
    parser.add_argument("--date", required=True, type=datetime.date.fromisoformat)
    parser.add_argument("--description", help="Override the versioned release notes")
    parser.add_argument("--history", type=Path, help="Defaults to the committed source.json")
    args = parser.parse_args()

    # Reading HEAD also supports redirecting stdout to the working source.json.
    root = Path(__file__).resolve().parents[2]
    source = json.loads(args.history.read_bytes() if args.history else subprocess.check_output(
        ["git", "-C", str(root), "show", "HEAD:source.json"]
    ))
    with ZipFile(args.ipa) as archive:
        plists = [
            name for name in archive.namelist()
            if name.startswith("Payload/") and name.count("/") == 2
            and name.endswith(".app/Info.plist")
        ]
        if len(plists) != 1:
            parser.error("Expected one main app in the IPA")
        info = plistlib.loads(archive.read(plists[0]))

    matches = [a for a in source["apps"] if a["bundleIdentifier"] == info["CFBundleIdentifier"]]
    if len(matches) != 1:
        parser.error("The IPA must match one app in the existing catalog")
    app = matches[0]
    version = info["CFBundleShortVersionString"]
    build = info["CFBundleVersion"]
    legacy = is_legacy_calver(version)
    marketing = f"{version}.{build}" if legacy else version
    expected_tag = f"ios-{marketing}" if legacy else f"forsure-v{version}"
    if args.tag != expected_tag:
        parser.error(f"The release tag must match the IPA: {expected_tag}")

    repository = "dorian-pltr/forsure"
    asset = f"https://github.com/{repository}/releases/download/{quote(args.tag)}/{quote(args.ipa.name)}"
    with args.ipa.open("rb") as ipa:
        digest = hashlib.file_digest(ipa, "sha256").hexdigest()
    entry = {
        "version": version,
        "buildVersion": build,
        "marketingVersion": marketing,
        "date": args.date.isoformat(),
        "downloadURL": asset,
        "size": args.ipa.stat().st_size,
        "minOSVersion": info["MinimumOSVersion"],
        "sha256": digest,
    }

    history = app["versions"]
    existing = next((v for v in history if version_key(v) == version_key(entry)), None)
    if existing is None:
        history.append(entry)
    else:
        if existing["sha256"] != digest or existing["downloadURL"] != asset:
            parser.error("This build already identifies a different release asset")
        entry = existing
    # Some clients show only the shared short version in the history heading.
    label = f"Build {build} · {marketing}" if legacy else f"v{version} (Build {build})"
    notes_dir = root / "mobile" / "release-notes"
    notes_file = notes_dir / f"{marketing}.txt"
    if not notes_file.exists() and not legacy:
        alt_notes = notes_dir / f"{version}.{build}.txt"
        if alt_notes.exists():
            notes_file = alt_notes
    description = args.description
    if description is None:
        description = notes_file.read_text() if notes_file.exists() else entry.get("localizedDescription", "")
    description = description.strip()
    if not description or description == label:
        parser.error(f"Missing release notes for {marketing}: {notes_file.name}")
    if description != label and not description.startswith(label + " — "):
        description = f"{label} — {description}" if description else label
    entry["localizedDescription"] = description
    for v in history:
        v["marketingVersion"] = (
            f"{v['version']}.{v['buildVersion']}"
            if is_legacy_calver(v["version"])
            else v["version"]
        )
    history.sort(key=version_key, reverse=True)

    latest = history[0]
    for key in ("version", "buildVersion", "marketingVersion", "downloadURL", "size"):
        app[key] = latest[key]
    app["subtitle"] = (
        f"Build {latest['buildVersion']} · Companion app for self-hosted Sure"
        if is_legacy_calver(latest["version"])
        else f"v{latest['version']} · Wealth, FIRE & investments for Sure"
    )
    app["versionDate"] = latest["date"]
    app["versionDescription"] = latest["localizedDescription"]
    if latest is entry:
        display_name = info.get("CFBundleDisplayName")
        if display_name in {"For Sure", "ForSure"}:
            source["name"] = app["name"] = "ForSure"
            source["description"] = (
                "Unsigned iOS releases of ForSure, an enhanced wealth, FIRE & "
                "personal finance companion for self-hosted Sure."
            )
            app["localizedDescription"] = (
                "ForSure is an enhanced, independent iOS companion for self-hosted Sure (v2026.12+).\n\n"
                "What ForSure adds beyond Sure Original:\n"
                "• Invest hub: positions & allocation by security, wallet or type, weighted cost basis, Smart DCA rebalancing, concentration alerts, interactive TWR/MWR performance curves and market detail panel\n"
                "• Fee Analyzer & Scanner: real paid trading/bank fees, ETF TER & account wrapper scanner, and 10/20/30-year compounded Fee Drag simulator\n"
                "• Wealth Projections & FIRE simulator: pre-filled compound interest calculator, FIRE / Coast FIRE / Lean FIRE / Fat FIRE milestones, and Monte Carlo probability cones\n"
                "• Native iOS navigation (Liquid Glass on iOS 26), privacy mode, and 30-day offline read cache\n"
                "• Accounts, transactions, budgets with recurring bill matches, calendar, and cash flow\n\n"
                "Connect to your own Sure server and sign the unsigned IPA before installing."
            )
            icon_path = (
                "mobile/ios/Runner/Assets.xcassets/AppIcon.appiconset/"
                "Icon-App-1024x1024@1x.png"
            )
        else:
            icon_path = "public/android-chrome-512x512.png"
        app["iconURL"] = f"https://raw.githubusercontent.com/{repository}/{args.tag}/{icon_path}"
        app["appPermissions"]["privacy"] = {
            k: v for k, v in info.items() if k.endswith("UsageDescription")
        }
    print(json.dumps(source, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
