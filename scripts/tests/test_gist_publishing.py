import json
import unittest
from unittest.mock import Mock, patch

from scripts.update_badges import build_badges, update_gist


class GistPublishingTests(unittest.TestCase):

    def setUp(self):
        self.gist_id = "a" * 32
        self.badges = build_badges({
            "swift": "6.0",
            "ios": "18.0",
            "xcode": "27.2",
            "swiftlint": "0.65.1",
        })

    def mock_response(self, badges):
        return Mock(stdout=json.dumps({
            "files": {
                name: {"content": json.dumps(badge)}
                for name, badge in badges.items()
            }
        }))

    @patch("scripts.update_badges.subprocess.run")
    def test_unchanged_badges_skip_update(self, run):
        run.return_value = self.mock_response(self.badges)

        update_gist(self.gist_id, self.badges)

        self.assertEqual(run.call_count, 1)

    @patch("scripts.update_badges.subprocess.run")
    def test_missing_badges_are_created(self, run):
        run.return_value = self.mock_response({})

        update_gist(self.gist_id, self.badges)

        self.assertEqual(run.call_count, 2)

        payload = json.loads(run.call_args.kwargs["input"])

        self.assertEqual(
            set(payload["files"]),
            set(self.badges),
        )

    @patch("scripts.update_badges.subprocess.run")
    def test_only_changed_badges_are_updated(self, run):
        existing = {
            name: dict(badge)
            for name, badge in self.badges.items()
        }
        existing["swift.json"]["message"] = "5.0"

        run.return_value = self.mock_response(existing)

        update_gist(self.gist_id, self.badges)

        self.assertEqual(run.call_count, 2)

        payload = json.loads(run.call_args.kwargs["input"])

        self.assertEqual(
            set(payload["files"]),
            {"swift.json"},
        )

        updated = json.loads(
            payload["files"]["swift.json"]["content"]
        )

        self.assertEqual(updated, self.badges["swift.json"])

    @patch("scripts.update_badges.subprocess.run")
    def test_invalid_gist_id_is_rejected(self, run):
        with self.assertRaises(ValueError):
            update_gist("invalid-id", self.badges)

        run.assert_not_called()


if __name__ == "__main__":
    unittest.main()
