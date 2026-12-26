"""Copy named XCTest image attachments (not failure screenshots) for QA."""
import json
import pathlib
import re
import shutil
import sys

source, dest = map(pathlib.Path, sys.argv[1:])
required = {
    "onboarding-fields-dark", "onboarding-notifications-dark",
    "notification-sheet-medium-dark", "notification-sheet-custom-expanded",
    "saved-empty-light", "settings-light", "settings-dark", "today-dark-after-appearance",
    "today-search-keyboard", "skill-detail-dark", "saved-multi-undo-dark",
    "saved-restored-dark", "compare-dark", "today-offline-dark", "today-cached-light",
    "today-loading-dark", "onboarding-notifications-accessibility-large-light",
    "saved-empty-accessibility-large-light",
    "today-vietnamese-dark", "settings-legal-vietnamese-dark",
}
manifest = json.loads((source / "manifest.json").read_text())
found = set()

def visit(node):
    if isinstance(node, list):
        for item in node:
            visit(item)
    elif isinstance(node, dict):
        name = node.get("suggestedHumanReadableName") or node.get("name") or ""
        exported = node.get("exportedFileName") or ""
        if exported and name:
            for expected in required:
                if expected in name and exported.lower().endswith(".png"):
                    shutil.copyfile(source / exported, dest / f"ui-{expected}.png")
                    found.add(expected)
        for child in node.values():
            if isinstance(child, (list, dict)):
                visit(child)
visit(manifest)
missing = required - found
if missing:
    raise SystemExit("Missing XCTest screenshots: " + ", ".join(sorted(missing)))
print("Exported all", len(found), "required UI captures.")
