"""Upload a release zip to CurseForge (used by .github/workflows/release.yml).

Environment: CF_API_TOKEN, CF_PROJECT_ID, ZIP, VERSION, optional CF_FLAVOR (default "forever").
The game version is always resolved from the TOC: "## Interface: 16001" means "1.60.1", taken from the
CurseForge version type whose name or slug contains CF_FLAVOR. A hand-typed ID once picked Retail by mistake.
--dry-run only prints the resolved IDs (as a GitHub notice, readable without login).
"""
import json
import os
import re
import sys
import urllib.request
from pathlib import Path

API = "https://wow.curseforge.com/api"
TOC = Path(__file__).resolve().parents[1] / "addon" / "Weggefaehrten" / "Weggefaehrten.toc"


def get(path, token):
    req = urllib.request.Request(API + path, headers={"X-Api-Token": token, "User-Agent": "fellow-travelers-release"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def interface_to_version(interface):
    """16001 > 1.60.1, 110207 > 11.2.7"""
    s = str(int(interface))
    return f"{int(s[:-4])}.{int(s[-4:-2])}.{int(s[-2:])}"


def resolve_versions(token):
    interface = re.search(r"^## Interface:\s*(\d+)", TOC.read_text(encoding="utf-8"), re.M).group(1)
    name = interface_to_version(interface)
    flavor = os.environ.get("CF_FLAVOR", "forever").lower()
    types = get("/game/version-types", token)
    type_ids = {t["id"]: t for t in types if flavor in (t.get("name", "") + " " + t.get("slug", "")).lower()}
    versions = [v for v in get("/game/versions", token) if v.get("name") == name and v.get("gameVersionTypeID") in type_ids]
    print(f"Interface {interface} > game version {name!r}, flavor {flavor!r}:")
    for v in versions:
        t = type_ids[v["gameVersionTypeID"]]
        print(f"  id {v['id']}  type {t.get('name')} ({t.get('slug')})")
    if not versions:
        names = ", ".join(f"{t.get('id')}={t.get('name')}" for t in types)
        print(f"::error title=CurseForge game version::No {name!r} for flavor {flavor!r}. Version types: {names}")
        sys.exit(1)
    return versions, {k: t.get('name') for k, t in type_ids.items()}, name


def main():
    token = os.environ["CF_API_TOKEN"]
    project = re.sub(r"\D", "", os.environ["CF_PROJECT_ID"])
    versions, type_names, name = resolve_versions(token)
    ids = [v["id"] for v in versions]
    if "--dry-run" in sys.argv:
        found = ", ".join(f"{v['id']} ({type_names[v['gameVersionTypeID']]})" for v in versions)
        print(f"::notice title=CurseForge game version::{name} > {found}")
        return
    notes = Path("release-notes.md")
    meta = {
        "changelog": (notes.read_text(encoding="utf-8") if notes.exists() else "") or "See CHANGELOG.md",
        "changelogType": "markdown",
        "displayName": f"Fellow Travelers {os.environ['VERSION']}",
        "gameVersions": ids,
        "releaseType": "release",
    }
    zip_path = Path(os.environ["ZIP"])
    boundary = "----fellowtravelers"
    body = b"".join([
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"metadata\"\r\n\r\n".encode(),
        json.dumps(meta).encode(), b"\r\n",
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"{zip_path.name}\"\r\n"
        "Content-Type: application/zip\r\n\r\n".encode(),
        zip_path.read_bytes(), b"\r\n",
        f"--{boundary}--\r\n".encode(),
    ])
    req = urllib.request.Request(f"{API}/projects/{project}/upload-file", data=body, method="POST", headers={
        "X-Api-Token": token, "Content-Type": f"multipart/form-data; boundary={boundary}",
        "User-Agent": "fellow-travelers-release"})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            print("uploaded:", r.read().decode())
    except urllib.error.HTTPError as e:
        sys.exit(f"upload failed: {e.code} {e.read().decode()}")


if __name__ == "__main__":
    main()
