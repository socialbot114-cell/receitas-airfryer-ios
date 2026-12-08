#!/usr/bin/env python3
"""Create or refresh the draft App Store version: texts and screenshots.

This never submits anything to App Review and never touches a released version.
"""

from __future__ import annotations

import hashlib
import json
import os
import sys
from pathlib import Path
from urllib.request import Request, urlopen

from submit_app_store_review import (
    APP_ID,
    BUNDLE_ID,
    RELEASE_NOTES,
    api_request,
    app_store_version,
    app_store_versions,
    create_app_store_version,
    latest_ready_version,
    list_pages,
    make_token,
    version_localizations,
    write_summary,
)

ROOT = Path(__file__).resolve().parents[2]
LISTING_PATH = ROOT / "iosApp/Scripts/app_store_listing.json"
SCREENSHOT_ROOT = ROOT / "store-kit"
EDITABLE_STATES = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"}
# folder name -> (App Store display type, accepted pixel sizes)
SCREENSHOT_TYPES = {
    "iphone": ("APP_IPHONE_67", {(1290, 2796), (1320, 2868)}),
    "ipad": ("APP_IPAD_PRO_3GEN_129", {(2048, 2732), (2064, 2752)}),
}


def jpeg_size(data: bytes) -> tuple[int, int]:
    index = 2
    while index + 9 < len(data):
        marker = data[index + 1]
        length = int.from_bytes(data[index + 2:index + 4], "big")
        if 0xC0 <= marker <= 0xC3:
            height = int.from_bytes(data[index + 5:index + 7], "big")
            width = int.from_bytes(data[index + 7:index + 9], "big")
            return width, height
        index += 2 + length
    raise RuntimeError("Could not read the JPEG dimensions.")


def local_screenshots(version_string: str) -> dict[str, list[Path]]:
    """Validate every file before anything is changed remotely."""
    folder = SCREENSHOT_ROOT / f"screenshots-{version_string}"
    result: dict[str, list[Path]] = {}
    for name, (display_type, sizes) in SCREENSHOT_TYPES.items():
        files = sorted((folder / name).glob("*.jpg"))
        if not 1 <= len(files) <= 10:
            raise RuntimeError(f"{folder / name} must hold 1 to 10 JPEG screenshots.")
        for path in files:
            size = jpeg_size(path.read_bytes())
            if size not in sizes:
                raise RuntimeError(f"{path.name} is {size[0]}x{size[1]}, not valid for {display_type}.")
        result[display_type] = files
    return result


def upload_screenshot(token: str, set_id: str, path: Path) -> str:
    data = path.read_bytes()
    created = api_request(
        token,
        "/appScreenshots",
        method="POST",
        body={
            "data": {
                "type": "appScreenshots",
                "attributes": {"fileName": path.name, "fileSize": len(data)},
                "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": set_id}}},
            }
        },
    )["data"]
    for operation in created["attributes"]["uploadOperations"]:
        chunk = data[operation["offset"]:operation["offset"] + operation["length"]]
        headers = {header["name"]: header["value"] for header in operation.get("requestHeaders", [])}
        with urlopen(Request(operation["url"], data=chunk, method=operation["method"], headers=headers), timeout=120):
            pass
    api_request(
        token,
        f"/appScreenshots/{created['id']}",
        method="PATCH",
        body={
            "data": {
                "type": "appScreenshots",
                "id": created["id"],
                "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()},
            }
        },
    )
    return created["id"]


def replace_screenshots(token: str, localization_id: str, screenshots: dict[str, list[Path]]) -> None:
    sets = list_pages(token, f"/appStoreVersionLocalizations/{localization_id}/appScreenshotSets?limit=50")
    by_type = {item["attributes"]["screenshotDisplayType"]: item for item in sets}
    # Older sizes would keep showing the previous design on some devices.
    for display_type, item in by_type.items():
        if display_type not in screenshots and display_type.startswith(("APP_IPHONE", "APP_IPAD")):
            api_request(token, f"/appScreenshotSets/{item['id']}", method="DELETE")
    for display_type, files in screenshots.items():
        item = by_type.get(display_type)
        if item is None:
            item = api_request(
                token,
                "/appScreenshotSets",
                method="POST",
                body={
                    "data": {
                        "type": "appScreenshotSets",
                        "attributes": {"screenshotDisplayType": display_type},
                        "relationships": {
                            "appStoreVersionLocalization": {
                                "data": {"type": "appStoreVersionLocalizations", "id": localization_id}
                            }
                        },
                    }
                },
            )["data"]
        for old in list_pages(token, f"/appScreenshotSets/{item['id']}/appScreenshots?limit=50"):
            api_request(token, f"/appScreenshots/{old['id']}", method="DELETE")
        uploaded = [upload_screenshot(token, item["id"], path) for path in files]
        api_request(
            token,
            f"/appScreenshotSets/{item['id']}/relationships/appScreenshots",
            method="PATCH",
            body={"data": [{"type": "appScreenshots", "id": screenshot_id} for screenshot_id in uploaded]},
        )


def main() -> None:
    version_string = os.environ.get("APP_STORE_VERSION", "2.0.0")
    screenshots = local_screenshots(version_string)
    listing = json.loads(LISTING_PATH.read_text(encoding="utf-8"))

    token = make_token()
    app = api_request(token, f"/apps/{APP_ID}").get("data", {})
    if app.get("attributes", {}).get("bundleId") != BUNDLE_ID:
        raise RuntimeError(f"App Store Connect app {APP_ID} does not match bundle ID {BUNDLE_ID}.")

    versions = app_store_versions(token)
    version = app_store_version(versions, version_string)
    if version is None:
        source = latest_ready_version(versions, version_string)
        version = create_app_store_version(token, version_string, source)
        write_summary([f"Created draft App Store version {version_string}."])
    state = version.get("attributes", {}).get("appStoreState", "PREPARE_FOR_SUBMISSION")
    if state not in EDITABLE_STATES:
        raise RuntimeError(f"Version {version_string} is {state} and cannot be edited. Nothing was changed.")

    localizations = version_localizations(token, version["id"])
    if not localizations:
        raise RuntimeError(f"Version {version_string} has no localizations. Add one in App Store Connect.")
    for localization in localizations:
        locale = localization.get("attributes", {}).get("locale")
        attributes = dict(listing.get(locale, {}))
        if locale in RELEASE_NOTES:
            attributes["whatsNew"] = RELEASE_NOTES[locale]
        if attributes:
            api_request(
                token,
                f"/appStoreVersionLocalizations/{localization['id']}",
                method="PATCH",
                body={"data": {"type": "appStoreVersionLocalizations", "id": localization["id"], "attributes": attributes}},
            )
        replace_screenshots(token, localization["id"], screenshots)
        counts = ", ".join(f"{len(files)} {display_type}" for display_type, files in screenshots.items())
        write_summary([f"{locale}: updated texts ({', '.join(sorted(attributes)) or 'none'}) and screenshots ({counts})."])

    write_summary([f"Draft {version_string} is ready for review in App Store Connect. Nothing was submitted."])


if __name__ == "__main__":
    try:
        main()
    except Exception as error:  # GitHub Actions should show a concise failure.
        print(f"::error::{error}", file=sys.stderr)
        raise
