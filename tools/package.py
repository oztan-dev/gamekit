"""Build a reproducible add-on archive from a clean checkout."""
import hashlib
from pathlib import Path
import re
from zipfile import ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "addons/oztan_gamekit"


def build():
    cfg = (ADDON / "plugin.cfg").read_text(encoding="utf8")
    version = re.search(r'^version="(\d+\.\d+\.\d+)"$', cfg, re.M)[1]
    path = ROOT / "dist" / f"oztan-gamekit-{version}.zip"
    path.parent.mkdir(exist_ok=True)
    with ZipFile(path, "w") as archive:
        for file in sorted(ADDON.rglob("*")):
            if file.is_symlink():
                raise ValueError("Symlinks are not supported")
            if file.is_file() and (file.name == "plugin.cfg" or file.name.endswith((".gd", ".gd.uid"))):
                archive.writestr(ZipInfo(file.relative_to(ROOT).as_posix()), file.read_bytes())
        archive.writestr(ZipInfo("addons/oztan_gamekit/LICENSE"), (ROOT / "LICENSE").read_bytes())
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    path.with_suffix(".zip.sha256").write_bytes(f"{digest}  {path.name}\n".encode())
    return path


if __name__ == "__main__":
    print(build())
