"""Copy only unique, named XCTest screenshots, preserving partial evidence on failure."""
import json
import pathlib
import shutil
import sys
from qa_contract import UI_SHOTS

source, dest = map(pathlib.Path, sys.argv[1:])
dest.mkdir(parents=True, exist_ok=True)
manifest = json.loads((source / "manifest.json").read_text())
matches = {name: [] for name in UI_SHOTS}

def visit(node):
    if isinstance(node, list):
        for item in node:
            visit(item)
    elif isinstance(node, dict):
        name = node.get("suggestedHumanReadableName") or node.get("name") or ""
        exported = node.get("exportedFileName") or ""
        if exported.lower().endswith(".png") and not node.get("isAssociatedWithFailure"):
            for expected in UI_SHOTS:
                if name == expected + ".png" or name.startswith(expected + "_"):
                    matches[expected].append(exported)
        for child in node.values():
            if isinstance(child, (list, dict)):
                visit(child)

visit(manifest)
errors = []
collected = {}
for name, files in matches.items():
    if len(files) != 1:
        errors.append(f"{name}: expected 1 named capture, found {len(files)}")
        continue
    path = source / files[0]
    if path.parent != source or not path.is_file():
        errors.append(f"{name}: attachment not a local exported file")
        continue
    shutil.copyfile(path, dest / f"ui-{name}.png")
    collected[name] = path
    print(f"Collected UI screenshot: {name}")
# These states must differ: #79 silently captured standard-size text twice even
# though the attachment names and filenames were distinct. Restored Compare
# states can legitimately be identical, so do not reject those duplicates.
normal = collected.get("skill-detail-prompts-light")
large = collected.get("skill-detail-prompts-accessibility-large-light")
if normal is not None and large is not None and normal.read_bytes() == large.read_bytes():
    errors.append("Prompt Dynamic Type proof repeats the standard-size screenshot byte-for-byte")
if errors:
    for message in errors:
        print(f"::error title=UI screenshot collection::{message}")
    raise SystemExit(1)
print(f"Exported all {len(UI_SHOTS)} required UI captures.")
