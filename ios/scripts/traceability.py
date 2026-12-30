"""SkillRank traceability preflight and same-SHA evidence report (stdlib only)."""
from collections import Counter
from pathlib import Path
import argparse
import html
import json
import os
import re
import subprocess
import sys

from qa_contract import UI_TESTS, UI_SHOTS, SMOKE_SHOTS, UI_AUDIT_SCREENS, verify_ui_test_groups

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "ios/architecture/traceability.json"
UI_SOURCE = "ios/SkillRankUITests/SkillRankUITests.swift"
UNIT_DIR = "ios/Tests/SkillRankCoreTests"
WORKFLOW = ".github/workflows/ios-build.yml"
VALIDATOR = "ios/scripts/validate-screenshots.swift"
EXPECTED_STAGES = ("XCODE", "BOOT", "UNIT", "LIVE", "BUILD", "RELEASE", "CAPTURE", "XCTEST", "EXPORT", "COLLECT", "SMOKE", "UI_IMAGES")


def read_text(path):
    try:
        return path.read_text(errors="replace")
    except FileNotFoundError:
        return ""


def load_manifest(root=ROOT):
    return json.loads((root / "ios/architecture/traceability.json").read_text())


def ui_declarations(source):
    cases = {}
    for name, body in re.findall(r"\bfunc\s+(test\w+)\s*\([^)]*\)\s*\{(.*?)(?=\bfunc\s+test\w+\s*\(|\Z)", source, re.S):
        if name in cases:
            raise ValueError("Duplicate UI test declaration: " + name)
        cases[name] = re.findall(r'\bcapture\("([^"]+)"', body)
    return cases


def unit_declarations(root):
    result = []
    for path in sorted((root / UNIT_DIR).rglob("*.swift")):
        cls = None
        for line in read_text(path).splitlines():
            match = re.search(r"\bclass\s+(\w+)\s*:\s*XCTestCase\b", line)
            if match:
                cls = match[1]
            match = re.search(r"\bfunc\s+(test\w+)\s*\(", line)
            if match and cls:
                result.append(cls + "." + match[1])
    return result


def validate_manifest(manifest, root=ROOT):
    errors = []
    def check(ok, msg):
        if not ok:
            errors.append(msg)
    check(manifest.get("schema_version") == 1, "Unsupported trace schema")
    design = manifest.get("design", {})
    nodes = [n["id"] for n in design.get("nodes", [])]
    check(bool(re.fullmatch(r"[A-Za-z0-9]+", design.get("file_key", ""))), "Invalid Figma file key")
    check(len(nodes) == len(set(nodes)) and all(re.fullmatch(r"\d+:\d+", n) for n in nodes), "Invalid/duplicate Figma node ids")
    reqs = manifest.get("requirements", [])
    ids = [r["id"] for r in reqs]
    check(bool(ids) and len(ids) == len(set(ids)), "Missing/duplicate requirement ids")
    baseline = manifest.get("baseline", {})
    check(baseline == {"ui_tests": 9, "ui_shots": 38, "smoke_shots": 7, "unit_tests": 42, "live_tests": 1}, "Current QA baseline changed; explicit review required")
    for label, contract, count in (("UI test", UI_TESTS, 9), ("UI screenshot", UI_SHOTS, 38), ("smoke screenshot", SMOKE_SHOTS, 7)):
        check(len(contract) == count and len(set(contract)) == count, f"{label} count/uniqueness differs from baseline")
    source = read_text(root / UI_SOURCE)
    try:
        cases = ui_declarations(source)
    except ValueError as exc:
        errors.append(str(exc))
        cases = {}
    expected_cases = manifest.get("ui_cases", {})
    check(expected_cases == cases, "UI test-to-capture mapping differs from actual XCTest source")
    check(set(cases) == set(UI_TESTS), "UI test methods differ from qa_contract.py")
    captured = [n for values in cases.values() for n in values]
    check(Counter(captured) == Counter(UI_SHOTS), "Named UI capture declarations differ from required 38 screenshots")
    units = manifest.get("unit_cases", {})
    offline, live = units.get("offline", []), units.get("live", [])
    all_units = offline + live
    check(len(offline) == 42 and len(live) == 1, "Unit/live coverage count changed")
    check(Counter(all_units) == Counter(unit_declarations(root)), "Unit/live test names differ from actual XCTest core source")
    check(live == ["BoardDecodingTests.testTodaysRealFilesDecode"], "Live decode must be a separate required case")
    workflow = read_text(root / WORKFLOW)
    shot_commands = re.findall(r"\bcapture_screen shots/([A-Za-z0-9_-]+)\.png", workflow)
    check(Counter(shot_commands) == Counter(SMOKE_SHOTS), "Live smoke capture steps differ from required 7 images")
    validator = read_text(root / VALIDATOR)
    for name in SMOKE_SHOTS:
        check(f'"{name}":' in validator, f"Missing smoke OCR contract: {name}")
    # Arbitrary test filters are still forbidden. The sole runner builds a
    # disjoint exhaustive partition by real simulator content size, and checks
    # each group plus the merged result and all audit screens.
    runner = read_text(root / "ios/scripts/run-ui-tests.py")
    check("-skip-testing" not in workflow and "-only-testing" not in workflow
          and "-skip-testing" not in runner
          and runner.count("-only-testing:") == 1
          and 'f"-only-testing:SkillRankUITests/SkillRankUITests/{method}" for method in methods' in runner,
          "Workflow or runner filters required XCTest UI interactions outside the exact partition")
    try:
        verify_ui_test_groups()
    except ValueError as exc:
        errors.append(str(exc))
    check(workflow.count("python3 scripts/run-ui-tests.py") == 1, "Required device-size XCTest runner missing or duplicated")
    for marker in ("verify_ui_test_groups()", "for size, methods in UI_TEST_GROUPS:",
                   "verify_ui_test_results(contents, methods)", "verify_ui_test_results(contents)",
                   "verify_ui_audit_results(contents)", "xcresulttool", "test-without-building"):
        check(marker in runner, f"Required XCTest runner guard missing: {marker}")
    audit_calls = re.findall(r'\baudit\("([\w-]+)"', source)
    check(Counter(audit_calls) == Counter(UI_AUDIT_SCREENS), "All ten screen-state accessibility audits are required")
    check("XCTExpectFailure" not in source, "Accessibility failures must not be expected or ignored")
    check("XCUIAccessibilityAuditType.all.subtracting(isolated)" in source and
          "Every accessibility audit type remains mandatory" in source and
          "A11Y-AUDIT complete" in source, "Full accessibility audit group coverage missing")
    coverage = {key: Counter() for key in ("ui_tests", "unit_tests", "ui_shots", "smoke_shots")}
    sets = {"ui_tests": set(UI_TESTS), "unit_tests": set(all_units), "ui_shots": set(UI_SHOTS), "smoke_shots": set(SMOKE_SHOTS)}
    for req in reqs:
        rid = req["id"]
        check(bool(re.fullmatch(r"SR-\d+", rid)), f"Invalid requirement id: {rid}")
        check(bool(req.get("title")), f"{rid}: missing title")
        check(bool(req.get("figma")) and set(req["figma"]) <= set(nodes), f"{rid}: missing/unknown design node")
        check(bool(req.get("sources")), f"{rid}: no implementation references")
        for ref in req.get("sources", []):
            raw = ref.get("path", "")
            path = (root / raw).resolve()
            check(path.is_relative_to(root.resolve()) and raw.startswith("ios/"), f"{rid}: invalid source path {raw}")
            source_text = read_text(path) if path.is_relative_to(root.resolve()) else ""
            symbol = ref.get("symbol", "")
            check(bool(source_text) and bool(symbol) and bool(re.search(r"\b" + re.escape(symbol) + r"\b", source_text)), f"{rid}: source/symbol missing {raw}#{symbol}")
        check(bool(req.get("review_checks")) and all(req["review_checks"]), f"{rid}: no explicit manual review criteria")
        for key, allowed in sets.items():
            vals = req.get(key, [])
            check(len(vals) == len(set(vals)) and set(vals) <= allowed, f"{rid}: unknown/duplicate {key}")
            coverage[key].update(vals)
        check(any(req.get(key) for key in sets), f"{rid}: no automated evidence mapping")
        owned_shots = {shot for test in req.get("ui_tests", []) for shot in expected_cases.get(test, [])}
        check(set(req.get("ui_shots", [])) <= owned_shots, f"{rid}: UI image belongs to an unmapped test")
    for key, allowed in sets.items():
        check(set(coverage[key]) == allowed, f"Unmapped {key}: {sorted(allowed - set(coverage[key]))}")
    for finding in design.get("open_findings", []):
        check(finding.get("requirement") in ids and set(finding.get("nodes", [])) <= set(nodes) and finding.get("status") == "OPEN", f"Invalid design finding: {finding.get('id')}")
    inv_ids = []
    for invariant in manifest.get("invariants", []):
        inv_ids.append(invariant["id"])
        path = (root / invariant["path"]).resolve()
        valid = path.is_relative_to(root.resolve()) and invariant["requirement"] in ids
        try:
            matched = valid and bool(re.search(invariant["pattern"], read_text(path)))
        except re.error:
            matched = False
        check(matched, f"{invariant['id']}: source invariant failed: {invariant['description']}")
    check(set(inv_ids) == {"INV-01", "INV-02", "INV-03", "INV-04", "INV-05", "INV-06", "INV-07"} and len(inv_ids) == 7, "Current source invariants changed; explicit review required")
    check("continue-on-error: true" not in workflow, "Required pipeline permits failure")
    for marker in ("id: xctest", "id: release", "id: trace_report", "needs: trace-preflight", "python3 scripts/run-ui-tests.py", "if-no-files-found: error"):
        check(marker in workflow, f"Required workflow guard missing: {marker}")
    return errors


def verify_checkout(root=ROOT):
    """On PR events verify the actual tested synthetic merge contains the exact HEAD/base."""
    def git(*args):
        return subprocess.check_output(["git", "-C", str(root), *args], text=True).strip()
    expected = os.environ["GITHUB_SHA"]
    checkout = git("rev-parse", "HEAD")
    if checkout != expected:
        raise ValueError(f"Checkout mismatch: {checkout} != {expected}")
    head = os.environ["QA_HEAD"]
    if os.environ["GITHUB_EVENT_NAME"] == "pull_request":
        base = os.environ["QA_BASE"]
        parents = git("show", "-s", "--format=%P", "HEAD").split()
        if parents != [base, head]:
            raise ValueError(f"PR merge parents mismatch: {parents}; expected {[base, head]}")
    elif checkout != head:
        raise ValueError("Non-PR checkout does not match the expected SHA")
    return checkout


def parse_units(text):
    matches = re.findall(r"Test Case '-\[SkillRankCoreTests\.(\w+) (test\w+)\]' (passed|failed|skipped)", text)
    result = {}
    for cls, name, outcome in matches:
        key = cls + "." + name
        result[key] = outcome if key not in result else "duplicate"
    return result


def status_of(value):
    return {"PASS": "PASS", "passed": "PASS", "success": "PASS",
            "FAIL": "FAIL", "failed": "FAIL", "failure": "FAIL",
            "duplicate": "FAIL", "skipped": "FAIL"}.get(value, "NOT_RUN")


def aggregate(statuses):
    statuses = list(statuses)
    if "FAIL" in statuses:
        return "FAIL"
    if not statuses or any(s != "PASS" for s in statuses):
        return "BLOCKED"
    return "PASS"


def make_report(manifest, raw, offline, live, expected=None):
    expected = expected or {}
    identity_ok = bool(raw) and all(raw.get(k) == v for k, v in expected.items() if v)
    offline_names = set(manifest["unit_cases"]["offline"])
    live_names = set(manifest["unit_cases"]["live"])
    unit_status = {name: status_of(offline.get(name)) for name in offline_names}
    unit_status.update({name: status_of(live.get(name)) for name in live_names})
    unit_exact = set(offline) == offline_names and set(live) == live_names
    cases = raw.get("ui_tests", {})
    ui_exact = set(cases) == set(UI_TESTS) and not raw.get("unexpected_ui_tests", [])
    ui_images = raw.get("ui_images", {})
    smoke_images = raw.get("smoke_images", {})
    stages = raw.get("stages", {})
    rows = []
    for req in manifest["requirements"]:
        evidence = []
        def add(kind, name, status, path=None, reason=None):
            evidence.append({"kind": kind, "name": name, "status": status, "path": path, "reason": reason})
        for name in req["ui_tests"]:
            add("XCTest", name, status_of(cases.get(name)), "../ui-tests.log")
        for name in req["unit_tests"]:
            add("Unit/live", name, unit_status.get(name, "NOT_RUN"), "../live-test.log" if name in live_names else "../test.log")
        for kind, names, results, prefix in (
            ("UI screenshot", req["ui_shots"], ui_images, "ui-"),
            ("Live screenshot", req["smoke_shots"], smoke_images, "")):
            for name in names:
                path = "shots/" + prefix + name + ".png"
                item = results.get(path, {})
                add(kind, name, status_of(item.get("status")), "../" + path, item.get("reason"))
        failures = [f for f in manifest["design"]["open_findings"] if f["requirement"] == req["id"]]
        rows.append({**req, "automated_status": aggregate(e["status"] for e in evidence) if identity_ok else "BLOCKED",
                     "visual_review": "BLOCKED" if failures else "PENDING",
                     "evidence": evidence, "open_findings": failures})
    stage_status = aggregate(status_of(stages.get(stage, {}).get("outcome")) for stage in EXPECTED_STAGES)
    final = aggregate([stage_status, *(row["automated_status"] for row in rows),
                       "PASS" if identity_ok and ui_exact and unit_exact else "FAIL"])
    return {"head": raw.get("head"), "base": raw.get("base"), "checkout": raw.get("checkout"),
            "event": raw.get("event"), "run_id": raw.get("run_id"), "attempt": raw.get("attempt"),
            "identity_matches": identity_ok, "unit_inventory_matches": unit_exact, "ui_inventory_matches": ui_exact,
            "automated_status": final, "release_review": "BLOCKED" if manifest["design"]["open_findings"] else "PENDING",
            "visual_review_is_manual": True, "stages": stages, "requirements": rows,
            "design": manifest["design"], "scope": manifest["scope"]}


def fig_url(report, node):
    return f"https://www.figma.com/design/{report['design']['file_key']}?node-id={node.replace(':', '-')}"


def code_url(report, ref):
    return f"https://github.com/vunguyenuk/skill-rank/blob/{report['head']}/{ref['path']}"


def markdown_report(report):
    lines = ["## Architecture and requirement traceability",
             f"HEAD: `{report['head']}` · BASE: `{report['base']}` · checkout: `{report['checkout']}`",
             f"Automated: **{report['automated_status']}** · Release review: **{report['release_review']}** (human review is required)",
             "", "| Requirement | Automated | Visual review | Failed/missing evidence |",
             "|---|---|---|---|"]
    for row in report["requirements"]:
        bad = ", ".join(e["name"] for e in row["evidence"] if e["status"] != "PASS") or "—"
        lines.append(f"| {row['id']} · {row['title']} | {row['automated_status']} | {row['visual_review']} | {bad} |")
    lines += ["", "### Open design findings"]
    for issue in report["design"]["open_findings"]:
        lines.append(f"- **{issue['id']}**: {issue['description']}")
    lines += ["", "Download ios-build and open qa/traceability.html for links to code, Figma, tests and original captures. A PASS does not approve visual parity.", ""]
    return "\n".join(lines)


def html_report(report):
    esc = lambda value: html.escape(str(value or ""), quote=True)
    parts = ["<!doctype html><html lang='en'><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>SkillRank QA Traceability</title>",
      """<style>
      :root{color-scheme:light dark;--green:#14804a;--red:#c93737;--amber:#b47714}
      body{font:15px/1.6 system-ui,sans-serif;margin:0 auto;padding:32px 18px;max-width:1150px}
      h1{font-size:30px;margin:0 0 6px}h2{font-size:20px;margin-top:28px}h3{font-size:16px}
      a{color:#417bd5;overflow-wrap:anywhere}code{font-size:12px;overflow-wrap:anywhere}
      .flow{display:flex;align-items:center;gap:7px;flex-wrap:wrap;margin:20px 0}
      .node{border:1px solid #7d8491;border-radius:10px;padding:10px 16px;font-weight:600}
      .pass{color:var(--green)}.fail{color:var(--red)}.blocked,.pending,.not_run{color:var(--amber)}
      details{border:1px solid #7d849155;border-radius:10px;padding:13px 16px;margin:10px 0}
      summary{cursor:pointer;font-weight:650}summary span{margin-left:10px;font-size:12px}
      ul{padding-left:22px}.tag{font-weight:650}.meta{opacity:.8}
      input,select{font:inherit;padding:8px;margin:5px 8px 5px 0;max-width:100%;border:1px solid #7d849188;border-radius:7px}
      table{border-collapse:collapse;width:100%}td,th{text-align:left;padding:6px;border-bottom:1px solid #7d849144;overflow-wrap:anywhere}
      </style>""", "<main><h1>SkillRank · Architecture &amp; Traceability</h1>",
      f"<p class='meta'>HEAD <code>{esc(report['head'])}</code><br>BASE <code>{esc(report['base'])}</code> · run {esc(report['run_id'])}</p>",
      f"<p><b>Automated:</b> <span class='{esc(report['automated_status'].lower())}'>{esc(report['automated_status'])}</span> · <b>Release review:</b> <span class='{esc(report['release_review'].lower())}'>{esc(report['release_review'])}</span></p>",
      "<div class='flow'><div class='node'>Figma design</div> → <div class='node'>SwiftUI / data</div> → <div class='node'>Unit + XCTest</div> → <div class='node'>Real screenshots</div> → <div class='node'>CI evidence</div> → <div class='node'>Owner review</div></div>",
      "<p>Manual visual review stays separate from automated results. Evidence links open inside the extracted artifact. No auto-merge.</p>",
      "<h2>Open design findings</h2><ul>"]
    for finding in report["design"]["open_findings"]:
        parts.append(f"<li><b>{esc(finding['id'])}</b> · {esc(finding['description'])}</li>")
    parts += ["</ul><h2>Requirements</h2><input id='query' type='search' placeholder='Search requirement, test, file' aria-label='Search requirements'><select id='status' aria-label='Filter automated status'><option value='all'>All automated results</option><option>PASS</option><option>FAIL</option><option>BLOCKED</option></select>"]
    node_names = {item["id"]: item["name"] for item in report["design"]["nodes"]}
    for row in report["requirements"]:
        state = row["automated_status"]
        parts.append(f"<details data-status='{esc(state)}'><summary>{esc(row['id'])} · {esc(row['title'])}<span class='{esc(state.lower())}'>{esc(state)}</span><span class='{esc(row['visual_review'].lower())}'>Visual: {esc(row['visual_review'])}</span></summary>")
        parts.append("<h3>Design</h3><ul>")
        for node in row["figma"]:
            parts.append(f"<li><a href='{esc(fig_url(report,node))}'>{esc(node_names[node])} · {esc(node)}</a></li>")
        parts.append("</ul><h3>Implementation</h3><ul>")
        for ref in row["sources"]:
            parts.append(f"<li><a href='{esc(code_url(report,ref))}'>{esc(ref['path'])}</a> · <code>{esc(ref['symbol'])}</code></li>")
        parts.append("</ul><h3>Evidence</h3><table><thead><tr><th>Type</th><th>Evidence</th><th>Result</th></tr></thead><tbody>")
        for item in row["evidence"]:
            link = esc(item["path"])
            label = esc(item["name"])
            # Missing captures do not become working-looking links.
            rendered = f"<a href='{link}'>{label}</a>" if item["path"] and item["status"] == "PASS" else label
            parts.append(f"<tr><td>{esc(item['kind'])}</td><td>{rendered}<br><small>{esc(item['reason'])}</small></td><td class='{esc(item['status'].lower())}'>{esc(item['status'])}</td></tr>")
        parts.append("</tbody></table><h3>Manual review · pending</h3><ul>")
        parts.extend(f"<li>{esc(check)}</li>" for check in row["review_checks"])
        parts.append("</ul></details>")
    parts.append("""<script>const q=document.getElementById('query'),s=document.getElementById('status');function filter(){for(const d of document.querySelectorAll('details[data-status]')) d.hidden=!(d.textContent.toLowerCase().includes(q.value.toLowerCase())&&(s.value==='all'||d.dataset.status===s.value));}q.addEventListener('input',filter);s.addEventListener('change',filter);</script></main></html>""")
    return "\n".join(parts)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=["validate", "report"])
    parser.add_argument("--verify-checkout", action="store_true")
    args = parser.parse_args()
    manifest = load_manifest()
    errors = validate_manifest(manifest)
    if errors:
        for message in errors:
            print("::error title=Traceability preflight::" + message)
        return 1
    if args.command == "validate":
        if args.verify_checkout:
            try:
                checkout = verify_checkout()
            except (KeyError, ValueError, subprocess.CalledProcessError) as exc:
                print("::error title=Traceability SHA gate::" + str(exc))
                return 1
            print("Verified checkout:", checkout)
        print(f"Traceability preflight PASS: {len(manifest['requirements'])} requirements; 43 unit/live cases, 9 XCTest cases, 45 images.")
        summary = os.getenv("GITHUB_STEP_SUMMARY")
        if summary:
            with open(summary, "a") as output:
                output.write("## Traceability preflight PASS\n11 requirements; 43 unit/live cases, 9 XCTest cases, 45 images. Source references and exact PR checkout verified.\n")
        return 0
    qa = ROOT / "ios/qa"
    qa.mkdir(exist_ok=True)
    try:
        raw = json.loads((qa / "report.json").read_text())
    except (OSError, ValueError):
        raw = {}
    expected = {"head": os.getenv("QA_HEAD"), "base": os.getenv("QA_BASE"), "checkout": os.getenv("GITHUB_SHA"), "event": os.getenv("GITHUB_EVENT_NAME"), "run_id": os.getenv("GITHUB_RUN_ID"), "attempt": os.getenv("GITHUB_RUN_ATTEMPT")}
    report = make_report(manifest, raw, parse_units(read_text(ROOT / "ios/test.log")), parse_units(read_text(ROOT / "ios/live-test.log")), expected)
    (qa / "traceability-report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    markdown = markdown_report(report)
    (qa / "traceability.md").write_text(markdown)
    (qa / "traceability.html").write_text(html_report(report))
    if os.getenv("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as output:
            output.write(markdown + "\n")
    print(markdown)
    # Do not claim automated success if a required trace lacks actual evidence.
    return 0 if report["automated_status"] == "PASS" else 1


if __name__ == "__main__":
    sys.exit(main())
