import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from update_test_metrics import (
    extract_test_metrics,
    extract_coverage,
    build_metric_badges,
)


def make_node(kind, name, children=None, result="Passed"):
    return {
        "nodeType": kind,
        "name": name,
        "nodeIdentifierURL": f"test://{kind}/{name}",
        "result": result,
        "children": children or [],
    }


def make_report():
    unit_tests = make_node(
        "Unit test bundle",
        "PanlaneTests",
        [
            make_node(
                "Test Suite",
                "ExampleTests",
                [
                    make_node("Test Case", "simpleTest"),
                    make_node(
                        "Test Case",
                        "parameterizedTest",
                        [
                            make_node("Arguments", "first"),
                            make_node("Arguments", "second"),
                            make_node("Arguments", "third"),
                        ],
                    ),
                ],
            ),
        ],
    )

    ui_tests = make_node(
        "UI test bundle",
        "PanlaneUITests",
        [
            make_node(
                "Test Suite",
                "UITests",
                [make_node("Test Case", "launchTest")],
            ),
        ],
    )

    return {
        "testNodes": [
            make_node(
                "Test Plan",
                "Panlane",
                [unit_tests, ui_tests],
            )
        ]
    }


class TestMetricsTests(unittest.TestCase):

    def test_extract_unit_test_metrics(self):
        self.assertEqual(
            extract_test_metrics(make_report()),
            {
                "unit_tests": 2,
                "test_suites": 1,
                "test_executions": 4,
            },
        )

    def test_ui_tests_are_excluded(self):
        report = make_report()
        report["testNodes"][0]["children"].pop()

        self.assertEqual(
            extract_test_metrics(report),
            extract_test_metrics(make_report()),
        )

    def test_missing_unit_test_bundle(self):
        report = {"testNodes": []}

        with self.assertRaises(ValueError):
            extract_test_metrics(report)

    def test_duplicate_unit_test_bundle(self):
        report = make_report()
        bundles = report["testNodes"][0]["children"]
        bundles.append(bundles[0])

        with self.assertRaises(ValueError):
            extract_test_metrics(report)

    def test_empty_unit_test_bundle(self):
        report = make_report()
        report["testNodes"][0]["children"][0]["children"] = []

        with self.assertRaises(ValueError):
            extract_test_metrics(report)

    def test_skipped_test_is_not_counted_as_execution(self):
        report = make_report()
        suite = report["testNodes"][0]["children"][0]["children"][0]
        suite["children"][0]["result"] = "Skipped"

        metrics = extract_test_metrics(report)

        self.assertEqual(metrics["unit_tests"], 2)
        self.assertEqual(metrics["test_executions"], 3)

    def test_extract_application_coverage(self):
        report = {
            "targets": [
                {
                    "name": "Panlane.app",
                    "coveredLines": 2010,
                    "executableLines": 3850,
                },
                {
                    "name": "PanlaneTests.xctest",
                    "coveredLines": 100,
                    "executableLines": 100,
                },
            ]
        }

        self.assertAlmostEqual(
            extract_coverage(report),
            52.2077922078,
        )

    def test_missing_application_target(self):
        with self.assertRaises(ValueError):
            extract_coverage({"targets": []})

    def test_invalid_coverage(self):
        for covered, executable in [(0, 0), (101, 100), (-1, 100)]:
            with self.subTest(covered=covered, executable=executable):
                report = {
                    "targets": [
                        {
                            "name": "Panlane.app",
                            "coveredLines": covered,
                            "executableLines": executable,
                        }
                    ]
                }

                with self.assertRaises(ValueError):
                    extract_coverage(report)

    def test_build_metric_badges(self):
        badges = build_metric_badges(
            {
                "unit_tests": 110,
                "test_suites": 15,
                "test_executions": 153,
            },
            52.207792,
        )

        self.assertEqual(len(badges), 4)
        self.assertEqual(badges["unit-tests.json"]["message"], "110")
        self.assertEqual(badges["test-suites.json"]["message"], "15")
        self.assertEqual(badges["test-executions.json"]["message"], "153")
        self.assertEqual(badges["xcode-coverage.json"]["message"], "52.21%")


if __name__ == "__main__":
    unittest.main()
