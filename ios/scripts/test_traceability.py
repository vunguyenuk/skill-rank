"""Regression tests for the gate; fixture statuses below are simulated, not CI evidence."""
import copy
import runpy
import subprocess
from pathlib import Path
import unittest
from unittest import mock
import traceability as t
from qa_contract import (
    UI_TESTS, UI_SHOTS, SMOKE_SHOTS, UI_TEST_GROUPS, UI_AUDIT_SCREENS, UI_AUDIT_GROUPS,
    verify_ui_test_groups, verify_ui_test_results, verify_ui_audit_results,
)


class TraceabilityTests(unittest.TestCase):
    def setUp(self):
        self.manifest = t.load_manifest()

    def test_current_source_trace_is_complete(self):
        self.assertEqual(t.validate_manifest(self.manifest), [])

    def test_missing_mapping_is_blocked(self):
        changed = copy.deepcopy(self.manifest)
        changed["requirements"] = [r for r in changed["requirements"] if r["id"] != "SR-04"]
        errors = t.validate_manifest(changed)
        self.assertTrue(any("Unmapped" in e for e in errors), errors)

    def test_nonexistent_source_is_blocked(self):
        changed = copy.deepcopy(self.manifest)
        changed["requirements"][0]["sources"][0]["path"] = "ios/does-not-exist.swift"
        self.assertTrue(any("source/symbol missing" in e for e in t.validate_manifest(changed)))

    def test_moving_capture_to_wrong_test_is_blocked(self):
        changed = copy.deepcopy(self.manifest)
        changed["ui_cases"]["testCompareKeepAndUndo"].append("saved-restored-dark")
        self.assertTrue(any("test-to-capture" in e for e in t.validate_manifest(changed)))

    def test_unknown_design_node_is_blocked(self):
        changed = copy.deepcopy(self.manifest)
        changed["requirements"][0]["figma"] = ["999999:1"]
        self.assertTrue(any("unknown design node" in e for e in t.validate_manifest(changed)))

    def test_duplicate_requirement_is_blocked(self):
        changed = copy.deepcopy(self.manifest)
        changed["requirements"].append(changed["requirements"][0])
        self.assertTrue(any("duplicate requirement" in e for e in t.validate_manifest(changed)))

    def test_changed_hot_score_invariant_is_blocked(self):
        changed = copy.deepcopy(self.manifest)
        changed["invariants"][1]["pattern"] = "nonexistent-typography-token"
        self.assertTrue(any("source invariant failed" in e for e in t.validate_manifest(changed)))

    def test_compare_history_anchor_and_shared_meter_width_fail_closed(self):
        original = t.read_text
        cases = [
            ('scrollPosition.scrollTo(id: "compare-history-chart", anchor: .top)',
             'scrollPosition.scrollTo(id: "compare-score", anchor: .top)', "INV-04"),
            ('proposal: .init(width: meterWidth, height: meterHeight)',
             'proposal: .init(width: meterWidth / 2, height: meterHeight)', "INV-05"),
            ('proposal: .init(width: bounds.width, height: meterHeight)',
             'proposal: .init(width: bounds.width / 2, height: meterHeight)', "INV-05"),
        ]
        for before, after, invariant in cases:
            def changed(path):
                value = original(path)
                if path.name == "CompareView.swift":
                    self.assertIn(before, value)
                    return value.replace(before, after, 1)
                return value
            with mock.patch.object(t, "read_text", side_effect=changed):
                errors = t.validate_manifest(self.manifest)
                self.assertTrue(any(invariant + ": source invariant failed" in e for e in errors), errors)

    def test_native_viewport_text_must_remain_accessible_and_dynamic(self):
        original = t.read_text
        for before, after in (
            ("label.isAccessibilityElement = true", "label.isAccessibilityElement = false"),
            ("label.adjustsFontForContentSizeCategory = true", "label.adjustsFontForContentSizeCategory = false"),
        ):
            def changed(path):
                value = original(path)
                if path.name == "Typography.swift":
                    self.assertIn(before, value)
                    return value.replace(before, after, 1)
                return value
            with mock.patch.object(t, "read_text", side_effect=changed):
                errors = t.validate_manifest(self.manifest)
                self.assertTrue(any("INV-07: source invariant failed" in e for e in errors), errors)

    def test_exact_device_size_partition(self):
        verify_ui_test_groups()
        default, ax3 = UI_TEST_GROUPS
        with self.assertRaises(ValueError):
            verify_ui_test_groups(((default[0], default[1][1:]), ax3))
        with self.assertRaises(ValueError):
            verify_ui_test_groups(((default[0], default[1] + ax3[1]), ax3))
        with self.assertRaises(ValueError):
            verify_ui_test_groups((default, (ax3[0], default[1])))

    def test_restart_for_second_batch_is_boot_checked_and_fail_closed(self):
        runner = runpy.run_path(str(Path(__file__).with_name("run-ui-tests.py")))
        restart = runner["restart_simulator_for_next_batch"]
        expected = [
            mock.call(["xcrun", "simctl", "shutdown", "device"], check=True),
            mock.call(["xcrun", "simctl", "boot", "device"], check=True),
            mock.call(["xcrun", "simctl", "bootstatus", "device", "-b"], check=True),
        ]
        with mock.patch("subprocess.run") as run:
            restart("device")
            self.assertEqual(run.call_args_list, expected)
        with mock.patch("subprocess.run", side_effect=[
            None, None, subprocess.CalledProcessError(1, "bootstatus"),
        ]) as run:
            with self.assertRaises(subprocess.CalledProcessError):
                restart("device")
            self.assertEqual(run.call_args_list, expected)

    def test_required_device_size_batch_results_fail_closed(self):
        results = [f"Test Case '-[SkillRankUITests.SkillRankUITests {m}]' passed" for m in UI_TESTS]
        verify_ui_test_results("\n".join(results))
        for bad in (results[:-1], results + results[:1],
                    results[:-1] + [results[-1].replace("passed", "skipped")],
                    results[:-1] + [results[-1].replace("passed", "failed")],
                    results + ["Test Case '-[SkillRankUITests.SkillRankUITests testUnexpected]' passed"]):
            with self.assertRaises(ValueError):
                verify_ui_test_results("\n".join(bad))
        with self.assertRaises(ValueError):
            verify_ui_test_results("\n".join(results), UI_TEST_GROUPS[1][1])

    def test_all_audit_groups_must_complete_without_issues(self):
        self.assertEqual(set(UI_AUDIT_SCREENS), {
            "onboarding-welcome-dark", "onboarding-fields-dark", "saved-empty-light",
            "settings-light", "settings-light-appearance", "today-dark", "skill-detail-dark",
            "compare-dark", "compare-dark-bottom", "skill-detail-accessibility-large-light",
        })
        self.assertEqual(len(UI_AUDIT_SCREENS) * len(UI_AUDIT_GROUPS), 40)
        lines = [f"A11Y-AUDIT complete screen={screen} group={group}"
                 for screen in UI_AUDIT_SCREENS for group in UI_AUDIT_GROUPS]
        verify_ui_audit_results("\n".join(lines))
        for bad in (lines[:-1], lines + lines[:1], lines + ["A11Y-AUDIT ISSUE screen=compare-dark"],
                    lines + ["A11Y-AUDIT accepted screen=compare-dark"]):
            with self.assertRaises(ValueError):
                verify_ui_audit_results("\n".join(bad))

    def fixture_results(self):
        raw = {"head": "expected", "base": "base", "checkout": "merge",
               "event": "pull_request", "run_id": "1", "attempt": "1",
               "stages": {key: {"outcome": "success"} for key in t.EXPECTED_STAGES},
               "ui_tests": {n: "passed" for n in UI_TESTS},
               "unexpected_ui_tests": [],
               "ui_images": {"shots/ui-" + n + ".png": {"status": "PASS"} for n in UI_SHOTS},
               "smoke_images": {"shots/" + n + ".png": {"status": "PASS"} for n in SMOKE_SHOTS}}
        offline = {n: "passed" for n in self.manifest["unit_cases"]["offline"]}
        live = {n: "passed" for n in self.manifest["unit_cases"]["live"]}
        return raw, offline, live

    def test_green_automation_does_not_approve_figma(self):
        raw, offline, live = self.fixture_results()
        data = t.make_report(self.manifest, raw, offline, live, {"head": "expected"})
        self.assertEqual(data["automated_status"], "PASS")
        self.assertEqual(data["release_review"], "BLOCKED")
        self.assertEqual(next(r for r in data["requirements"] if r["id"] == "SR-09")["visual_review"], "BLOCKED")

    def test_wrong_sha_blocks_even_green_evidence(self):
        raw, offline, live = self.fixture_results()
        data = t.make_report(self.manifest, raw, offline, live, {"head": "different"})
        self.assertNotEqual(data["automated_status"], "PASS")

    def test_failed_image_blocks_requirement(self):
        raw, offline, live = self.fixture_results()
        raw["smoke_images"]["shots/compare-bottom-dark.png"] = {"status": "FAIL"}
        data = t.make_report(self.manifest, raw, offline, live)
        self.assertEqual(data["automated_status"], "FAIL")
        self.assertEqual(next(r for r in data["requirements"] if r["id"] == "SR-05")["automated_status"], "FAIL")

    def test_missing_unit_evidence_fails_closed(self):
        raw, offline, live = self.fixture_results()
        offline.pop(next(iter(offline)))
        self.assertNotEqual(t.make_report(self.manifest, raw, offline, live)["automated_status"], "PASS")

    def test_missing_artifact_report_cannot_pass(self):
        self.assertNotEqual(t.make_report(self.manifest, {}, {}, {})["automated_status"], "PASS")

    def test_missing_stage_cannot_pass(self):
        raw, offline, live = self.fixture_results()
        raw["stages"].pop("BUILD")
        self.assertNotEqual(t.make_report(self.manifest, raw, offline, live)["automated_status"], "PASS")


if __name__ == "__main__":
    unittest.main()
