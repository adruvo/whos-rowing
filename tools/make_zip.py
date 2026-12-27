"""Packs build/windows into a real zip with the version in its name and reads every byte back.

    python tools/make_zip.py            next to build/windows, never over a file that is there

A tar that is only called .zip opens on some machines and not on others: 0.21.0 went out like that.
"""

import pathlib
import re
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent


def main() -> int:
    project = (ROOT / "project.godot").read_text(encoding="utf-8")
    version = re.search(r'config/version="([^"]+)"', project).group(1)
    source = ROOT / "build" / "windows"
    target = ROOT / "build" / f"WhosRowing-{version}-windows.zip"
    files = sorted(path for path in source.rglob("*") if path.is_file())
    if not files:
        print(f"nothing in {source}")
        return 1
    if target.exists():
        print(f"{target} is there already")
        return 1
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as pack:
        for path in files:
            pack.write(path, f"windows/{path.relative_to(source).as_posix()}")
    with zipfile.ZipFile(target) as pack:
        broken = pack.testzip()
        names = len(pack.namelist())
    if broken is not None or names != len(files):
        print(f"broken: {broken}, {names} of {len(files)} files")
        return 1
    print(f"{target.name}: {names} files, {target.stat().st_size / 1e6:.1f} MB, testzip ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
