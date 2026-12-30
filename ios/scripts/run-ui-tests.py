#!/usr/bin/env python3
"""Execute every required XCTest at its actual device content size, fail closed."""
import os
import re
import subprocess
import sys
from collections import deque
from pathlib import Path

from qa_contract import (
    UI_TEST_GROUPS, verify_ui_audit_results, verify_ui_test_groups, verify_ui_test_results,
)


def set_content_size(device, size):
    command = ["xcrun", "simctl", "ui", device, "content_size"]
    subprocess.run(command + [size], check=True)
    reported = subprocess.check_output(command, text=True).strip()
    print(f"Simulator content size: {reported}", flush=True)
    if size not in re.findall(r"[a-z]+(?:-[a-z]+)*", reported.lower()):
        raise RuntimeError(f"Expected simulator content size {size}, got {reported}")

def restart_simulator_for_next_batch(device):
    """Restart the same device without erase; clear previous AX daemon session."""
    print(f"Restart simulator before next required content-size batch: {device}", flush=True)
    commands = [
        ["xcrun", "simctl", "shutdown", device],
        ["xcrun", "simctl", "boot", device],
        ["xcrun", "simctl", "bootstatus", device, "-b"],
    ]
    for command in commands:
        subprocess.run(command, check=True)


def main():
    verify_ui_test_groups()
    device = os.environ["SIMULATOR_UDID"]
    failures = []
    bundles = []
    combined = Path("ui-tests.log")
    with combined.open("w") as log:
        try:
            needs_restart = False
            for size, methods in UI_TEST_GROUPS:
                bundle = Path(f"ui-tests-{size}.xcresult")
                group_log = Path(f"ui-tests-{size}.log")
                print(f"Required XCTest at {size}: {', '.join(methods)}", flush=True)
                log.write(f"QA-CONTENT-SIZE {size}\n")
                log.flush()
                try:
                    # The standard-size audit changes real system text size
                    # repeatedly. Run AX3 in a fresh simulator/AX daemon
                    # session, rather than reusing the wedged UI runner (#91).
                    # Do not erase device state, retry tests, or waive failures.
                    if needs_restart:
                        restart_simulator_for_next_batch(device)
                    set_content_size(device, size)
                    command = [
                        "xcodebuild", "-project", "SkillRank.xcodeproj", "-scheme", "SkillRank",
                        "-destination", f"platform=iOS Simulator,id={device}",
                        "-configuration", "Debug", "-derivedDataPath", "build",
                        "-resultBundlePath", str(bundle), "-parallel-testing-enabled", "NO",
                        "CODE_SIGNING_ALLOWED=NO",
                        *[f"-only-testing:SkillRankUITests/SkillRankUITests/{method}" for method in methods],
                        "test-without-building",
                    ]
                    tail = deque(maxlen=100)
                    with group_log.open("w") as output, subprocess.Popen(
                        command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                        errors="replace", bufsize=1,
                    ) as proc:
                        for line in proc.stdout:
                            output.write(line)
                            log.write(line)
                            tail.append(line)
                            if "Test Case " in line or "A11Y-AUDIT" in line or "error:" in line:
                                print(line, end="", flush=True)
                        status = proc.wait()
                    log.flush()
                    print("".join(tail), end="", flush=True)
                    if status:
                        raise RuntimeError(f"xcodebuild exited {status}")
                    contents = group_log.read_text(errors="replace")
                    if not re.search(r"TEST( EXECUTE)? SUCCEEDED", contents):
                        raise ValueError("Missing XCTest success marker")
                    verify_ui_test_results(contents, methods)
                except (OSError, RuntimeError, ValueError, subprocess.SubprocessError) as exc:
                    failures.append(f"{size}: {exc}")
                finally:
                    needs_restart = True
                    if bundle.is_dir():
                        bundles.append(bundle)
        finally:
            # Avoid leaving subsequent screenshots/device in an accessibility-only mode.
            try:
                set_content_size(device, "large")
            except (OSError, RuntimeError, subprocess.SubprocessError) as exc:
                failures.append(f"Restore content size: {exc}")

    # Preserve original result bundles even after test failure; downstream
    # attachments and diagnostics consume the combined bundle, never a partial pass.
    if len(bundles) != len(UI_TEST_GROUPS):
        failures.append("A required XCTest result bundle is missing")
    if bundles:
        try:
            subprocess.run(
                ["xcrun", "xcresulttool", "merge", *map(str, bundles), "--output-path", "ui-tests.xcresult"],
                check=True,
            )
        except (OSError, subprocess.SubprocessError) as exc:
            failures.append(f"Merge XCTest result bundles: {exc}")
    try:
        contents = combined.read_text(errors="replace")
        verify_ui_test_results(contents)
        verify_ui_audit_results(contents)
    except ValueError as exc:
        failures.append(str(exc))
    if failures:
        print("\n".join(f"::error::{message}" for message in failures), file=sys.stderr)
        return 1
    print("Verified all 9 required XCTest methods passed without skips and all 40 accessibility audit groups completed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
