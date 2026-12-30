"""Produce a human-readable GitHub summary and machine-readable QA diagnostics."""
import json
import os
import re
import subprocess
import sys
from pathlib import Path
from qa_contract import UI_TESTS, UI_SHOTS, SMOKE_SHOTS

QA = Path("qa")
STAGES = [
    ("XCODE", "Xcode / SDK"), ("BOOT", "Start simulator boot"), ("UNIT", "Unit tests"),
    ("LIVE", "Live board/history decode"), ("BUILD", "Simulator build"), ("RELEASE", "Unsigned Release build & debug-flag isolation"),
    ("CAPTURE", "Live smoke capture"), ("XCTEST", "9 XCTest interactions"),
    ("EXPORT", "Export XCTest attachments"), ("COLLECT", "Collect 36 UI screenshots"),
    ("SMOKE", "Validate 7 live screenshots"), ("UI_IMAGES", "Validate 36 UI screenshots")
]

def content(path):
    p = Path(path)
    return p.read_text(errors="replace") if p.is_file() else ""

def ui_results():
    pattern = r"Test Case '-\[SkillRankUITests\.SkillRankUITests (test\w+)\]' (passed|failed|skipped)"
    matches = re.findall(pattern, content("ui-tests.log"))
    tests = {}
    for name in UI_TESTS:
        outcomes = [status for method, status in matches if method == name]
        tests[name] = outcomes[0] if len(outcomes) == 1 else ("not run" if not outcomes else "duplicate: " + ", ".join(outcomes))
    unexpected = [name for name, _ in matches if name not in UI_TESTS]
    return tests, unexpected

def images(log_path, names):
    log = content(log_path)
    output = {}
    for path in names:
        result = next((line for line in log.splitlines() if line.startswith("QA_IMAGE\t" + path + "\t")), "")
        if result:
            _, _, status, reason = result.split("\t", 3)
            output[path] = {"status": status, "reason": reason}
        else:
            output[path] = {"status": "NOT_RUN", "reason": "No validator result; capture/export may have failed"}
    return output

def report():
    QA.mkdir(exist_ok=True)
    stages = {key: {"label": label, "outcome": os.getenv("QA_" + key, "unknown")} for key, label in STAGES}
    tests, unexpected = ui_results()
    smoke = images(QA / "smoke.log", ["shots/" + n + ".png" for n in SMOKE_SHOTS])
    ui = images(QA / "ui-images.log", ["shots/ui-" + n + ".png" for n in UI_SHOTS])
    diagnoses = {}
    for file in ("test.log", "live-test.log", "build.log", "release-build.log", "release-test.log", "ui-tests.log", "qa/collect.log", "qa/smoke.log", "qa/ui-images.log"):
        lines = [l.strip() for l in content(file).splitlines() if re.search(r"\berror:|::error|Test Case .* (failed|skipped)|Fatal error|Traceback", l, re.I)]
        if lines:
            diagnoses[file] = lines[-20:]
    data = {"head": os.getenv("QA_HEAD", ""), "base": os.getenv("QA_BASE", ""),
            "checkout": os.getenv("GITHUB_SHA", ""), "event": os.getenv("GITHUB_EVENT_NAME", ""),
            "run_id": os.getenv("GITHUB_RUN_ID", ""), "attempt": os.getenv("GITHUB_RUN_ATTEMPT", ""),
            "stages": stages, "ui_tests": tests, "unexpected_ui_tests": unexpected,
            "smoke_images": smoke, "ui_images": ui, "diagnostics": diagnoses,
            "visual_review": "REQUIRED — automated checks do not establish Figma parity"}
    (QA / "report.json").write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
    lines = ["## iOS QA diagnostics", f"HEAD: `{data['head']}` · BASE: `{data['base']}` · checkout: `{data['checkout']}`",
             "", "| Gate | Result |", "|---|---|"]
    for stage in stages.values():
        status = {"success":"PASS","failure":"FAIL","skipped":"BLOCKED","cancelled":"CANCELLED"}.get(stage["outcome"], stage["outcome"].upper())
        lines.append(f"| {stage['label']} | {status} |")
    lines += ["", "### XCTest interactions", "", "| Test | Result |", "|---|---|"]
    for name, status in tests.items():
        lines.append(f"| `{name}` | {status} |")
    if unexpected:
        lines.append("Unexpected tests: " + ", ".join(unexpected))
    for title, results in [("Live smoke", smoke), ("UI screenshots", ui)]:
        ok = sum(r["status"] == "PASS" for r in results.values())
        lines += ["", f"### {title}: {ok}/{len(results)} pass", "", "| Image | Result | Details |", "|---|---|---|"]
        for name, result in results.items():
            reason = result["reason"].replace("|", "/").replace("\n", " ")
            lines.append(f"| `{name}` | {result['status']} | {reason} |")
    lines += ["", "### Evidence / errors", ""]
    for file, errors in diagnoses.items():
        lines += [f"**{file}**", "```text", *[e[:500] for e in errors], "```"]
    lines += ["", "**Visual review: pending** — inspect actual screenshots against Figma. A passing image heuristic is not design approval.", ""]
    markdown = "\n".join(lines)
    (QA / "report.md").write_text(markdown)
    if os.getenv("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as output:
            output.write(markdown + "\n")
    print(markdown)

if __name__ == "__main__":
    if sys.argv[1:] == ["validate-ui"]:
        paths = ["shots/ui-" + n + ".png" for n in UI_SHOTS]
        validator = os.getenv("QA_VALIDATOR")
        command = [validator] if validator and Path(validator).is_file() else ["swift", "scripts/validate-screenshots.swift"]
        raise SystemExit(subprocess.call([*command, *paths]))
    if sys.argv[1:] == ["report"]:
        report()
    else:
        raise SystemExit("Usage: qa-report.py validate-ui|report")
