#!/usr/bin/env python3

import argparse
import json
import subprocess
from pathlib import Path

from update_badges import make_badge, update_gist


def read_json_command(command):
    result = subprocess.run(
        command,
        check=True,
        capture_output=True,
        text=True,
    )
    return json.loads(result.stdout)


def walk_nodes(nodes):
    for node in nodes:
        yield node
        yield from walk_nodes(node.get("children", []))


def extract_test_metrics(report):
    bundles = [
        node
        for node in walk_nodes(report["testNodes"])
        if node.get("nodeType") == "Unit test bundle"
        and node.get("name") == "PanlaneTests"
    ]

    if len(bundles) != 1:
        raise ValueError("Expected exactly one PanlaneTests bundle")

    nodes = list(walk_nodes(bundles[0].get("children", [])))

    suites = [
        node for node in nodes
        if node.get("nodeType") == "Test Suite"
    ]

    tests = [
        node for node in nodes
        if node.get("nodeType") == "Test Case"
    ]

    if not tests or not suites:
        raise ValueError("No unit tests or test suites found")

    suite_ids = {node["nodeIdentifierURL"] for node in suites}
    test_ids = {node["nodeIdentifierURL"] for node in tests}

    executions = 0

    for test in tests:
        arguments = [
            node
            for node in walk_nodes(test.get("children", []))
            if node.get("nodeType") == "Arguments"
        ]

        if arguments:
            executions += sum(
                node.get("result") == "Passed"
                for node in arguments
            )
        elif test.get("result") == "Passed":
            executions += 1

    return {
        "unit_tests": len(test_ids),
        "test_suites": len(suite_ids),
        "test_executions": executions,
    }


def extract_coverage(report):
    targets = [
        target for target in report["targets"]
        if target.get("name") == "Panlane.app"
    ]

    if len(targets) != 1:
        raise ValueError("Expected exactly one Panlane app target")

    target = targets[0]
    covered = target["coveredLines"]
    executable = target["executableLines"]

    if executable <= 0 or not 0 <= covered <= executable:
        raise ValueError("Invalid application coverage")

    return covered / executable * 100


def build_metric_badges(metrics, coverage):
    return {
        "unit-tests.json": make_badge(
            "Tests", str(metrics["unit_tests"]), "4C1"
        ),
        "test-suites.json": make_badge(
            "Suites", str(metrics["test_suites"]), "007ACC"
        ),
        "test-executions.json": make_badge(
            "Executions", str(metrics["test_executions"]), "007ACC"
        ),
        "xcode-coverage.json": make_badge(
            "Coverage", f"{coverage:.2f}%", "007ACC"
        ),
    }


def main():
    parser = argparse.ArgumentParser(
        description="Generate and publish Panlane test metrics"
    )

    parser.add_argument("result_bundle", type=Path)
    parser.add_argument("--gist-id")

    args = parser.parse_args()

    if not args.result_bundle.is_dir():
        raise ValueError("Result bundle does not exist")

    result_path = str(args.result_bundle)

    summary = read_json_command([
        "xcrun", "xcresulttool", "get", "test-results",
        "summary", "--path", result_path,
    ])

    if summary.get("result") != "Passed":
        raise ValueError("Test run did not pass")

    tests = read_json_command([
        "xcrun", "xcresulttool", "get", "test-results",
        "tests", "--path", result_path,
    ])

    coverage_report = read_json_command([
        "xcrun", "xccov", "view",
        "--report", "--json", result_path,
    ])

    metrics = extract_test_metrics(tests)
    coverage = extract_coverage(coverage_report)

    badges = build_metric_badges(metrics, coverage)

    print(json.dumps(badges, indent=2))

    if args.gist_id:
        update_gist(args.gist_id, badges)


if __name__ == "__main__":
    main()
