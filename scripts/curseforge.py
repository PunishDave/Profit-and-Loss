"""List compatible CurseForge versions or upload a packaged GitHub release."""
import argparse
import json
import os
import uuid
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen
from zipfile import BadZipFile, ZipFile

from package import ADDON_NAME, ROOT, TOC_NAME, game_version, metadata, positive_id

API = "https://wow.curseforge.com/api"
# Forever's type in the current BigWigs packager: github.com/BigWigsMods/packager
FOREVER_VERSION_TYPE = 88568
VERSIONS_PATH = "/game/wow/versions"
CONFIG_KEYS = ("CURSEFORGE_PROJECT_ID", "CURSEFORGE_GAME_VERSION_ID", "CF_API_TOKEN")


def configuration(env):
    values = [env.get(key, "").strip() for key in CONFIG_KEYS]
    if not any(values):
        return None
    missing = [key for key, value in zip(CONFIG_KEYS, values) if not value]
    if missing:
        raise ValueError(f"Incomplete CurseForge setup; missing: {', '.join(missing)}")
    project, version, token = values
    return positive_id(project), positive_id(version), token


def api_request(path, token, data=None, content_type=None):
    headers = {"X-Api-Token": token, "Accept": "application/json"}
    if content_type:
        headers["Content-Type"] = content_type
    request = Request(f"{API}{path}", data=data, headers=headers)
    try:
        with urlopen(request, timeout=60) as response:
            return json.load(response)
    except HTTPError as error:
        status = error.code
        error.close()
        raise ValueError(f"CurseForge returned HTTP {status}; check project access and upload settings") from None
    except (URLError, TimeoutError):
        raise ValueError("Could not reach CurseForge; check the file list before retrying an upload") from None


def release_metadata(archive_path, event, project_id, version_id, versions):
    if event.get("action") != "published":
        raise ValueError("Expected a published GitHub release event")
    release = event["release"]
    if release.get("draft"):
        raise ValueError("Cannot upload a draft release")
    with ZipFile(archive_path) as archive:
        if archive.testzip() is not None:
            raise ValueError("Archive verification failed")
        info = metadata(archive.read(TOC_NAME).decode("utf-8"))
        if any(not name.startswith(f"{ADDON_NAME}/") or ".." in Path(name).parts
               for name in archive.namelist()):
            raise ValueError("Archive must contain only the addon folder")
    if release["tag_name"] != f"v{info['Version']}":
        raise ValueError("GitHub tag does not match the packaged addon version")
    if info.get("X-Curse-Project-ID") != str(project_id):
        raise ValueError("Packaged TOC does not match the configured CurseForge project")
    expected = game_version(info["Interface"])
    selected = next((item for item in versions if item["id"] == version_id), None)
    if (selected is None or selected["name"] != expected
            or selected.get("gameVersionTypeID") != FOREVER_VERSION_TYPE):
        raise ValueError(f"CURSEFORGE_GAME_VERSION_ID must identify WoW Forever {expected}; run the versions command")
    return {
        "displayName": f"Profit & Loss {info['Version']}",
        "changelog": release.get("body") or f"Profit & Loss {info['Version']}",
        "changelogType": "markdown",
        "gameVersions": [version_id],
        "releaseType": "beta" if release.get("prerelease") else "release",
    }


def multipart(archive_path, details):
    boundary = f"pnl-{uuid.uuid4().hex}"
    parts = [
        (f'--{boundary}\r\nContent-Disposition: form-data; name="metadata"\r\n'
         'Content-Type: application/json\r\n\r\n').encode() + json.dumps(details).encode(),
        (f'--{boundary}\r\nContent-Disposition: form-data; name="file"; '
         f'filename="{ADDON_NAME}.zip"\r\nContent-Type: application/zip\r\n\r\n').encode()
        + archive_path.read_bytes(),
        f"--{boundary}--".encode(),
    ]
    return b"\r\n".join(parts) + b"\r\n", f"multipart/form-data; boundary={boundary}"


def upload(archive_path, event, config, dry_run=False, request=api_request):
    project_id, version_id, token = config
    versions = request(VERSIONS_PATH, token)
    details = release_metadata(archive_path, event, project_id, version_id, versions)
    if dry_run:
        print(f"Validated {archive_path.name} for CurseForge project {project_id} ({details['releaseType']}); no upload sent")
        return None
    body, content_type = multipart(archive_path, details)
    # Never automatically retry POST: a lost response may still mean a successful upload.
    response = request(f"/projects/{project_id}/upload-file", token, body, content_type)
    file_id = positive_id(response["id"])
    print(f"Uploaded CurseForge file {file_id}; approval may still be pending")
    return file_id


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("check", help="Validate configuration, without network access")
    commands.add_parser("versions", help="List API version IDs matching the addon's Interface")
    publish = commands.add_parser("upload")
    publish.add_argument("--archive", type=Path, required=True)
    publish.add_argument("--event", type=Path, required=True)
    publish.add_argument("--dry-run", action="store_true", help="Validate against the API without posting a file")
    args = parser.parse_args()
    try:
        if args.command == "versions":
            token = os.getenv("CF_API_TOKEN", "").strip()
            if not token:
                raise ValueError("Set CF_API_TOKEN first")
            info = metadata((ROOT / TOC_NAME).read_text(encoding="utf-8"))
            expected = game_version(info["Interface"])
            matches = [item for item in api_request(VERSIONS_PATH, token)
                       if item["name"] == expected
                       and item.get("gameVersionTypeID") == FOREVER_VERSION_TYPE]
            if not matches:
                raise ValueError(f"CurseForge has no version named {expected}; check Forever support before publishing")
            for item in matches:
                print(f"{item['id']}\t{item['name']}\tversion type {item['gameVersionTypeID']}")
            return
        config = configuration(os.environ)
        if config is None:
            print("CurseForge is not configured; GitHub ZIP releases remain available")
        elif args.command == "check":
            print("CurseForge configuration is complete")
        else:
            upload(args.archive, json.loads(args.event.read_text(encoding="utf-8")), config,
                   dry_run=args.dry_run)
    except (OSError, ValueError, KeyError, BadZipFile) as error:
        parser.exit(1, f"CurseForge: {error}\n")


if __name__ == "__main__":
    main()
