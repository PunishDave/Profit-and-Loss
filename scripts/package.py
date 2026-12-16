"""Build a dependency-free WoW addon ZIP from the TOC manifest."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]
addon = root / "ProfitAndLoss"
toc = addon / "ProfitAndLoss.toc"
lines = toc.read_text().splitlines()
version = next(line.split(":", 1)[1].strip() for line in lines if line.startswith("## Version:"))
files = [toc] + [addon / line.strip() for line in lines if line.strip() and not line.startswith("#")]
for path in files:
    if not path.is_file():
        raise FileNotFoundError(path)
destination = root / "dist" / f"ProfitAndLoss-{version}.zip"
destination.parent.mkdir(exist_ok=True)
with ZipFile(destination, "w", ZIP_DEFLATED) as archive:
    for path in files:
        archive.write(path, f"ProfitAndLoss/{path.name}")
with ZipFile(destination) as archive:
    assert archive.testzip() is None
    assert len(archive.namelist()) == len(files)
print(f"Built {destination.relative_to(root)} ({len(files)} addon files)")
