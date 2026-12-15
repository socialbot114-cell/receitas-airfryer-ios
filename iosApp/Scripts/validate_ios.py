#!/usr/bin/env python3
"""Content-only validation for the offline iOS foundation."""
import json
import plistlib
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
payload_path = ROOT / "Resources/Recipes/recipes.json"
payload = json.loads(payload_path.read_text(encoding="utf-8"))
source_recipes = payload["recipes"]
recipes_by_id = {}
for recipe in source_recipes:
    existing = recipes_by_id.setdefault(recipe["id"], recipe)
    assert existing == recipe, f"Conflicting duplicate recipe ID: {recipe['id']}"
recipes = list(recipes_by_id.values())
assert len(recipes) == 300, len(recipes)
assert len({recipe["name"].casefold() for recipe in recipes}) == 300
assert all(recipe["ingredients"] and len(recipe["steps"]) >= 4 for recipe in recipes)
assert all(100 <= recipe["temperature"] <= 205 and recipe["minutes"] > 0 for recipe in recipes)
assert all(step["instruction"] and step["minutes"] >= 0 for recipe in recipes for step in recipe["steps"])
assert len(payload["guide"]) == 15

# What the screens promise must match the instructions the cook reads.
flip_words = re.compile(r"\b(vire|virar|virando|revire|agite|agitar|agitando|sacuda|sacudindo)\b")
stir_words = re.compile(r"\b(mexa|mexer|mexendo)\b")


def needs_turning(steps):
    for step in steps:
        text = step["instruction"].lower()
        if flip_words.search(text) and "sem virar" not in text:
            return True
        # Stirring only counts while cooking, not while mixing a batter.
        if step["minutes"] > 0 and stir_words.search(text) and "sem mexer" not in text:
            return True
    return False


for recipe in recipes:
    steps = recipe["steps"]
    assert recipe["minutes"] == sum(step["minutes"] for step in steps), f"Total time differs from the steps: {recipe['id']}"
    assert recipe["turn"] == needs_turning(steps), f"Turn flag differs from the steps: {recipe['id']}"
    if recipe["preheat"]:
        assert any("preaque" in step["instruction"].lower() for step in steps), f"Missing preheat step: {recipe['id']}"
    assert not any(step["minutes"] and step["instruction"].startswith("Sirva") for step in steps), f"Timer on serving: {recipe['id']}"

# Allergy/diet metadata is intentionally not presented: incomplete positive or
# negative claims are unsafe without supplier and cross-contamination data.
for recipe in recipes:
    assert isinstance(recipe.get("allergens"), list)
    assert isinstance(recipe.get("dietaryTags"), list)
    assert all(isinstance(value, str) and value.strip() for key in ("allergens", "dietaryTags") for value in recipe[key])
view_source = "\n".join(path.read_text(encoding="utf-8") for path in (ROOT / "Sources/Views").glob("*.swift"))
assert not re.search(r"\.(allergens|dietaryTags)\b", view_source)

resource_names = {path.stem for path in (ROOT / "Resources/Images").glob("*")}
for recipe in recipes:
    if recipe["imageName"]:
        assert recipe["imageName"] in resource_names, recipe["imageName"]

with (ROOT / "Info.plist").open("rb") as stream:
    info = plistlib.load(stream)
assert info["CFBundleIdentifier"] == "$(PRODUCT_BUNDLE_IDENTIFIER)"
with (ROOT / "Resources/PrivacyInfo.xcprivacy").open("rb") as stream:
    privacy = plistlib.load(stream)
assert privacy["NSPrivacyTracking"] is False
assert privacy["NSPrivacyCollectedDataTypes"] == []

project = (ROOT / "project.yml").read_text(encoding="utf-8")
assert "br.com.receitasairfyer" in project
assert "6813681707" in project
assert 'TARGETED_DEVICE_FAMILY: "1,2"' in project
assert "BUNDLE_LOADER: $(TEST_HOST)" in project
assert project.count("path: Resources/Images") == 2
assert (ROOT / "Resources/Assets.xcassets/LaunchBackground.colorset/Contents.json").is_file()

ci = (ROOT.parent / ".github/workflows/ios.yml").read_text(encoding="utf-8")
release = (ROOT.parent / ".github/workflows/ios-release.yml").read_text(encoding="utf-8")
assert "xcodebuild test" in ci
assert 'CURRENT_PROJECT_VERSION="$GITHUB_RUN_NUMBER"' in release
marketing_version = re.search(r"MARKETING_VERSION: ([0-9.]+)", project).group(1)
assert 'MARKETING_VERSION="${{ inputs.app_version }}"' in release
assert f'description: App Store version to inspect or submit\n        required: true\n        type: string\n        default: "{marketing_version}"' in release
assert re.search(r"CURRENT_PROJECT_VERSION: (\d+)", project)
assert "workflow_dispatch:" in ci and "run_xcode_cloud" in ci
xcode_cloud = (ROOT / "Scripts/trigger_xcode_cloud_build.py").read_text(encoding="utf-8")
assert 'APP_STORE_CONNECT_APP_ID = "6813681707"' in xcode_cloud
assert 'BUNDLE_ID = "br.com.receitasairfyer"' in xcode_cloud
assert "MARKETING_VERSION, BUILD_NUMBER = project_release_identity()" in xcode_cloud
post_clone = ROOT.parent / "ci_scripts/ci_post_clone.sh"
assert post_clone.stat().st_mode & 0o111
assert 'team_id="${CI_TEAM_ID:' in post_clone.read_text(encoding="utf-8")
assert 'run: python iosApp/Scripts/trigger_xcode_cloud_build.py' in ci

for path in ROOT.rglob("*"):
    if path.is_file() and path.name != "validate_ios.py" and path.suffix not in {".png", ".json"}:
        text = path.read_text(encoding="utf-8", errors="ignore")
        assert not re.search(r"(?i)(api[_-]?key|secret|password|private[_-]?key|BEGIN [A-Z ]+ KEY)", text), path

print(f"validated 300 unique recipes, {len(resource_names)} image resources, UI claims, CI, plists, and secret safety")
