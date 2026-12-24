import json
import tempfile
import unittest
from pathlib import Path

from scripts.update_badges import (
    build_badges,
    load_project,
    make_badge,
    read_versions,
    validate_version,
)


class BadgeTests(unittest.TestCase):

    def test_valid_versions(self):
        for version in ("6.0", "18.0", "27.2", "0.65.1"):
            with self.subTest(version=version):
                self.assertEqual(validate_version(version), version)

    def test_invalid_versions(self):
        for version in ("", "latest", "6.x", None, 6):
            with self.subTest(version=version):
                with self.assertRaises(ValueError):
                    validate_version(version)

    def test_project_with_trailing_commas(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "project.xcproj"
            path.write_text(
                '{"items": ["Swift", "iOS",],}'
            )

            self.assertEqual(
                load_project(path),
                {"items": ["Swift", "iOS"]},
            )

    def test_parser_preserves_quoted_strings(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "project.xcproj"
            path.write_text('{"value": "text,}",}')

            self.assertEqual(
                load_project(path),
                {"value": "text,}"},
            )

    def test_badge_with_logo(self):
        badge = make_badge("Swift", "6.0", "F05138", "swift")

        self.assertEqual(badge["schemaVersion"], 1)
        self.assertEqual(badge["namedLogo"], "swift")
        self.assertEqual(badge["logoColor"], "white")

    def test_badge_without_logo(self):
        badge = make_badge("SwiftLint", "0.65.1", "4C1")

        self.assertNotIn("namedLogo", badge)
        self.assertNotIn("logoColor", badge)

    def test_build_badges(self):
        versions = {
            "swift": "6.0",
            "ios": "18.0",
            "xcode": "27.2",
            "swiftlint": "0.65.1",
        }

        badges = build_badges(versions)

        self.assertEqual(len(badges), 4)
        self.assertEqual(badges["swift.json"]["message"], "6.0")
        self.assertEqual(badges["ios.json"]["message"], "18.0+")
        self.assertEqual(badges["xcode.json"]["message"], "27.2")
        self.assertEqual(
            badges["swiftlint.json"]["message"], "0.65.1"
        )

    def test_current_project_configuration(self):
        versions = read_versions()

        self.assertEqual(
            set(versions),
            {"swift", "ios", "xcode", "swiftlint"},
        )

        for version in versions.values():
            self.assertEqual(validate_version(version), version)

        badges = build_badges(versions)
        self.assertEqual(json.loads(json.dumps(badges)), badges)


if __name__ == "__main__":
    unittest.main()
