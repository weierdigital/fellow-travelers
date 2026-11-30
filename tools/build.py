"""Baut das Release-Zip: dist/Weggefaehrten-<Version>.zip mit dem Ordner Weggefaehrten/ darin.

So erwarten es CurseForge, Wago und die Hand-Installation (Zip in Interface/AddOns entpacken).
Die Version kommt aus der TOC. Aufruf: python tools/build.py   (gibt den Pfad des Zips aus)
"""

import re
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "addon" / "Weggefaehrten"
DIST = ROOT / "dist"


def version() -> str:
    toc = (ADDON / "Weggefaehrten.toc").read_text(encoding="utf-8")
    m = re.search(r"^## Version:\s*(\S+)", toc, re.M)
    if not m:
        sys.exit("Keine '## Version:' in der TOC")
    return m.group(1)


def check_toc_files() -> None:
    """Jede Datei aus der TOC muss existieren, jede .lua im Ordner in der TOC stehen."""
    toc = (ADDON / "Weggefaehrten.toc").read_text(encoding="utf-8")
    listed = [l.strip() for l in toc.splitlines() if l.strip() and not l.startswith("#")]
    missing = [f for f in listed if not (ADDON / f).is_file()]
    unlisted = sorted(p.name for p in ADDON.glob("*.lua") if p.name not in listed)
    if missing or unlisted:
        sys.exit(f"TOC passt nicht: fehlt {missing}, nicht eingetragen {unlisted}")


def build() -> Path:
    check_toc_files()
    DIST.mkdir(exist_ok=True)
    out = DIST / f"Weggefaehrten-{version()}.zip"
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for f in sorted(ADDON.rglob("*")):
            if f.is_file() and f.suffix in {".lua", ".toc", ".xml", ".tga", ".blp", ".md", ".txt"}:
                z.write(f, Path("Weggefaehrten") / f.relative_to(ADDON))
        z.write(ROOT / "LICENSE", "Weggefaehrten/LICENSE.txt")
    return out


if __name__ == "__main__":
    print(build())
