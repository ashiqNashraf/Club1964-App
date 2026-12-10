#!/usr/bin/env python3
"""Club 1964: the SideStore / AltStore source for the rolling club1964-latest
build. Add the source URL once in SideStore; every new build then shows up
there as an update, and SideStore keeps refreshing the 7-day signature.

Usage: gen_club1964_source.py <path-to-ipa> <output-path> <owner/repo>
"""
import datetime
import json
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from gen_altstore_source import read_info_plist  # noqa: E402


def main() -> None:
    if len(sys.argv) != 4:
        raise SystemExit(f"usage: {sys.argv[0]} <ipa> <out.json> <owner/repo>")
    ipa_path, out_path, repo = sys.argv[1:4]
    info = read_info_plist(ipa_path)
    bundle_id = info["CFBundleIdentifier"]
    version = info["CFBundleShortVersionString"]
    build = info.get("CFBundleVersion", version)
    size = os.path.getsize(ipa_path)
    base = f"https://github.com/{repo}/releases/download/club1964-latest"
    icon = (f"https://raw.githubusercontent.com/{repo}/main/ios/Runner/"
            "Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png")
    date = datetime.datetime.now(datetime.timezone.utc).strftime(
        "%Y-%m-%dT%H:%M:%SZ")
    app = {
        "name": "Club 1964",
        "bundleIdentifier": bundle_id,
        "developerName": "Club 1964",
        "subtitle": "Zoop by Club 1964",
        "localizedDescription": (
            "Health app for your band: sleep, recovery, heart and Apple Health. "
            "Based on OpenStrap Edge (AGPL-3.0)."),
        "iconURL": icon,
        "tintColor": "#E8B84B",
        # Older SideStore / AltStore read these top-level fields.
        "version": version,
        "versionDate": date,
        "downloadURL": f"{base}/{os.path.basename(ipa_path)}",
        "size": size,
        "versions": [{
            "version": version,
            "buildVersion": build,
            "date": date,
            "localizedDescription": f"Club 1964 {version} (build {build}).",
            "downloadURL": f"{base}/{os.path.basename(ipa_path)}",
            "size": size,
            "minOSVersion": info.get("MinimumOSVersion", "15.0"),
        }],
        "appPermissions": {"entitlements": [], "privacy": {}},
    }
    source = {
        "name": "Club 1964",
        "identifier": "com.club1964.source",
        "iconURL": icon,
        "tintColor": "#E8B84B",
        "apps": [app],
        "news": [],
    }
    with open(out_path, "w") as f:
        json.dump(source, f, indent=2)
        f.write("\n")
    print(f"wrote {out_path}: {bundle_id} {version} ({build}), {size} bytes")


if __name__ == "__main__":
    main()
