#!/usr/bin/env python3

"""Export Xcode application coverage to Cobertura XML."""

import argparse
import json
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path


def read_coverage(result_bundle, mode):
    output = subprocess.check_output(
        [
            "xcrun", "xccov", "view",
            mode, "--json", str(result_bundle),
        ],
        text=True,
    )
    return json.loads(output)


def relative_source_path(source_path, repository_root):
    parts = Path(source_path).parts

    for index in reversed(range(len(parts))):
        if parts[index] == "Panlane":
            relative_path = Path(*parts[index:])

            if (repository_root / relative_path).is_file():
                return relative_path.as_posix()

    raise ValueError(f"Cannot resolve source file: {source_path}")


def line_rate(covered, total):
    return f"{covered / total if total else 0:.8f}"


def export_coverage(result_bundle, output_path):
    repository_root = Path(__file__).resolve().parents[1]

    report = read_coverage(result_bundle, "--report")
    archive = read_coverage(result_bundle, "--archive")

    target = next(
        target for target in report["targets"]
        if target["name"] == "Panlane.app"
    )

    coverage = ET.Element("coverage", {
        "version": "1.0",
        "branch-rate": "0",
        "branches-covered": "0",
        "branches-valid": "0",
        "complexity": "0",
    })

    sources = ET.SubElement(coverage, "sources")
    ET.SubElement(sources, "source").text = "."

    packages = ET.SubElement(coverage, "packages")
    package = ET.SubElement(packages, "package", {
        "name": "Panlane",
        "branch-rate": "0",
        "complexity": "0",
    })

    classes = ET.SubElement(package, "classes")

    total_lines = 0
    covered_lines = 0
    exported_files = set()

    for source_file in sorted(
        target["files"], key=lambda item: item["path"]
    ):
        source_path = source_file["path"]
        filename = relative_source_path(
            source_path, repository_root
        )

        if filename in exported_files:
            raise ValueError(f"Duplicate source file: {filename}")

        exported_files.add(filename)

        executable_lines = [
            line for line in archive[source_path]
            if line["isExecutable"]
        ]

        source_line_count = len(
            (repository_root / filename).read_text(
                encoding="utf-8"
            ).splitlines()
        )

        line_numbers = [
            line["line"] for line in executable_lines
        ]

        if len(line_numbers) != len(set(line_numbers)):
            raise ValueError(f"Duplicate lines: {filename}")

        if any(
            not 1 <= number <= source_line_count
            for number in line_numbers
        ):
            raise ValueError(f"Invalid line numbers: {filename}")

        if any(
            line["executionCount"] < 0
            for line in executable_lines
        ):
            raise ValueError(f"Invalid execution count: {filename}")

        file_total = len(executable_lines)
        file_covered = sum(
            line["executionCount"] > 0
            for line in executable_lines
        )

        class_element = ET.SubElement(classes, "class", {
            "name": Path(filename).stem,
            "filename": filename,
            "line-rate": line_rate(file_covered, file_total),
            "branch-rate": "0",
            "complexity": "0",
        })

        ET.SubElement(class_element, "methods")
        lines = ET.SubElement(class_element, "lines")

        for line in executable_lines:
            ET.SubElement(lines, "line", {
                "number": str(line["line"]),
                "hits": str(line["executionCount"]),
                "branch": "false",
            })

        total_lines += file_total
        covered_lines += file_covered

    coverage.set("lines-valid", str(total_lines))
    coverage.set("lines-covered", str(covered_lines))
    coverage.set("line-rate", line_rate(covered_lines, total_lines))
    package.set("line-rate", line_rate(covered_lines, total_lines))

    if not exported_files or total_lines == 0:
        raise ValueError("No executable source lines found")

    tree = ET.ElementTree(coverage)
    ET.indent(tree, space="  ")
    tree.write(
        output_path,
        encoding="utf-8",
        xml_declaration=True,
    )

    print(f"Target: {target['name']}")
    print(f"Source files: {len(exported_files)}")
    print(f"Covered lines: {covered_lines}")
    print(f"Executable lines: {total_lines}")
    print(f"Xcode report coverage: {target['lineCoverage']:.2%}")
    print(f"Exported line coverage: {covered_lines / total_lines:.2%}")
    print(f"Report: {output_path}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("result_bundle", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()

    export_coverage(args.result_bundle, args.output)


if __name__ == "__main__":
    main()
