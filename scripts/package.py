"""Build the installable addon ZIP, using only files listed in its TOC."""
import argparse
import os
import re
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
ADDON_NAME = "ProfitAndLoss"
TOC_NAME = f"{ADDON_NAME}/{ADDON_NAME}.toc"


def metadata(text):
    return dict(re.findall(r"^##\s*([^:\n]+):\s*(.*)$", text, re.MULTILINE))


def positive_id(value):
    if not re.fullmatch(r"[1-9][0-9]*", str(value)):
        raise ValueError("CurseForge IDs must be positive integers")
    return int(value)


def game_version(interface):
    if not re.fullmatch(r"[1-9][0-9]{4,5}", str(interface)):
        raise ValueError("Expected one numeric Interface version in the TOC")
    value = int(interface)
    return f"{value // 10000}.{value // 100 % 100}.{value % 100}"


def build(root=ROOT, output_dir=None, tag=None, project_id=None):
    addon = root / ADDON_NAME
    toc = addon / f"{ADDON_NAME}.toc"
    text = toc.read_text(encoding="utf-8")
    info = metadata(text)
    version = info.get("Version", "")
    if not re.fullmatch(r"\d+\.\d+\.\d+(?:-[A-Za-z0-9.-]+)?", version):
        raise ValueError("Expected a version such as 0.4.5 in the TOC")
    game_version(info.get("Interface", ""))
    if tag is not None and tag != f"v{version}":
        raise ValueError(f"Release tag must be v{version} to match the TOC")
    if project_id:
        project_id = str(positive_id(project_id))
        existing = info.get("X-Curse-Project-ID")
        if existing and existing != project_id:
            raise ValueError("Configured CurseForge project differs from the TOC")
        if not existing:
            text = text.replace("\n\n", f"\n## X-Curse-Project-ID: {project_id}\n\n", 1)

    entries = {TOC_NAME: text.encode("utf-8")}
    files = [line.strip().replace("\\", "/") for line in text.splitlines()
             if line.strip() and not line.lstrip().startswith("#")]
    # Texture metadata refers to assets, not files for WoW to execute.
    icon = info.get("IconTexture", "").replace("\\", "/")
    icon_prefix = f"Interface/AddOns/{ADDON_NAME}/"
    if icon.startswith(icon_prefix):
        files.append(icon[len(icon_prefix):])
    for entry in files:
        path = addon / entry
        if (".." in Path(entry).parts or path.is_symlink()
                or not path.resolve().is_relative_to(addon.resolve())):
            raise ValueError(f"TOC entry leaves the addon folder: {entry}")
        name = f"{ADDON_NAME}/{path.relative_to(addon).as_posix()}"
        if name in entries:
            raise ValueError(f"Duplicate TOC entry: {entry}")
        entries[name] = path.read_bytes()

    destination = (output_dir or root / "dist") / f"{ADDON_NAME}-{version}.zip"
    destination.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(destination, "w", ZIP_DEFLATED) as archive:
        for name, data in entries.items():
            # Stable timestamps and permissions keep repeat builds identical.
            entry = ZipInfo(name, date_time=(2020, 1, 1, 0, 0, 0))
            entry.compress_type = ZIP_DEFLATED
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, data)
    with ZipFile(destination) as archive:
        if archive.testzip() is not None:
            raise ValueError("Archive verification failed")
    return destination


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path)
    parser.add_argument("--tag", help="Require a release tag matching the TOC version")
    parser.add_argument("--curse-project-id", default=os.getenv("CURSEFORGE_PROJECT_ID"))
    args = parser.parse_args()
    try:
        destination = build(output_dir=args.output_dir, tag=args.tag,
                            project_id=args.curse_project_id)
    except (OSError, ValueError) as error:
        parser.exit(1, f"Package failed: {error}\n")
    print(f"Built {destination}")


if __name__ == "__main__":
    main()
