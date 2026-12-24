#!/usr/bin/env python3

import argparse
import json
import subprocess
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "Panlane.xcodeproj"
WORKFLOW = ROOT / ".github/workflows/ci.yml"
PACKAGE_RESOLVED = (
    PROJECT
    / "project.xcworkspace"
    / "xcshareddata"
    / "swiftpm"
    / "Package.resolved"
)


def validate_version(value):
    if not isinstance(value, str) or not re.fullmatch(
        r"\d+(?:\.\d+){1,2}", value
    ):
        raise ValueError(f"Invalid version: {value!r}")
    return value



def load_project(path):
    content = path.read_text()

    # Remove trailing commas outside quoted strings.
    pattern = r'"(?:\\.|[^"\\])*"|,\s*(?=[}\]])'

    normalized = re.sub(
        pattern,
        lambda match: (
            match.group(0)
            if match.group(0).startswith('"')
            else ""
        ),
        content,
    )

    return json.loads(normalized)


def read_versions():
    project = load_project(PROJECT / "project.xcproj")

    targets = [
        target for target in project["targets"]
        if target["name"] == "Panlane"
        and target["product-type"] == "application"
    ]

    if len(targets) != 1:
        raise ValueError("Expected exactly one Panlane app target")

    settings = targets[0]["build-settings"]

    swift = validate_version(settings["SWIFT_VERSION"])
    ios = validate_version(settings["IPHONEOS_DEPLOYMENT_TARGET"])

    workflow = WORKFLOW.read_text()

    xcode_versions = set(re.findall(
        r"/Applications/Xcode_(\d+(?:\.\d+){1,2})\.app",
        workflow
    ))

    if len(xcode_versions) != 1:
        raise ValueError("Inconsistent or missing Xcode version")

    xcode = validate_version(xcode_versions.pop())

    resolved = json.loads(PACKAGE_RESOLVED.read_text())

    pins = [
        pin for pin in resolved["pins"]
        if pin["identity"] == "swiftlintplugins"
    ]

    if len(pins) != 1:
        raise ValueError("Expected exactly one SwiftLint package")

    swiftlint = validate_version(pins[0]["state"]["version"])

    ci_versions = set(re.findall(
        r'SWIFTLINT_VERSION:\s*["\']?(\d+(?:\.\d+){1,2})',
        workflow
    ))

    if ci_versions != {swiftlint}:
        raise ValueError(
            "SwiftLint version mismatch between CI and Package.resolved"
        )

    return {
        "swift": swift,
        "ios": ios,
        "xcode": xcode,
        "swiftlint": swiftlint,
    }


def make_badge(label, message, color, logo=None):
    badge = {
        "schemaVersion": 1,
        "label": label,
        "message": message,
        "color": color,
    }

    if logo:
        badge["namedLogo"] = logo
        badge["logoColor"] = "white"

    return badge


def build_badges(versions):
    return {
        "swift.json": make_badge(
            "Swift", versions["swift"], "F05138", "swift"
        ),
        "ios.json": make_badge(
            "iOS", versions["ios"] + "+", "007ACC", "apple"
        ),
        "xcode.json": make_badge(
            "Xcode", versions["xcode"], "147EFB", "xcode"
        ),
        "swiftlint.json": make_badge(
            "SwiftLint", versions["swiftlint"], "4C1"
        ),
    }


def update_gist(gist_id, badges):
    if not re.fullmatch(r"[a-f0-9]{32}", gist_id):
        raise ValueError("Invalid Gist ID")

    endpoint = f"gists/{gist_id}"

    response = subprocess.run(
        ["gh", "api", endpoint],
        check=True,
        capture_output=True,
        text=True,
    )

    current_files = json.loads(response.stdout)["files"]
    changed_files = {}

    for filename, badge in badges.items():
        current = current_files.get(filename, {})

        try:
            existing = json.loads(current.get("content", ""))
        except json.JSONDecodeError:
            existing = None

        if existing != badge:
            changed_files[filename] = {
                "content": json.dumps(badge, indent=2) + "\n"
            }

    if not changed_files:
        print("All badges are up to date.")
        return

    subprocess.run(
        [
            "gh", "api",
            "--method", "PATCH",
            endpoint,
            "--input", "-",
            "--silent",
        ],
        input=json.dumps({"files": changed_files}),
        check=True,
        text=True,
    )

    print("Updated badges: " + ", ".join(sorted(changed_files)))


def main():
    parser = argparse.ArgumentParser(
        description="Generate and publish Panlane version badges"
    )
    parser.add_argument(
        "--gist-id",
        help="Publish badges to the specified GitHub Gist",
    )
    args = parser.parse_args()

    versions = read_versions()
    badges = build_badges(versions)

    if args.gist_id:
        update_gist(args.gist_id, badges)
    else:
        print(json.dumps(badges, indent=2))


if __name__ == "__main__":
    main()
