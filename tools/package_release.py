#!/usr/bin/env python3
"""Build a deterministic LWS candidate ZIP and a machine-readable receipt."""

from __future__ import annotations

import argparse
import hashlib
import json
import zipfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
ROOT_FILES = {
    "LICENSE",
    "ATTRIBUTION.md",
    "CHANGELOG.md",
    "README.md",
    "SOURCE_PROVENANCE.json",
    "THIRD_PARTY_NOTICES.md",
    "main.lua",
    "manifest.json",
    "weather_main.lua",
    "release-review/AUDIO-SOURCES.json",
    "release-review/AUDIO-PROVENANCE.json",
    "release-review/GEN3-INTEGRATION-1.2.0.md",
    "release-review/RELEASE-1.3.0.md",
    "release-review/RELEASE-1.3.1.md",
    "release-review/RELEASE-1.3.2.md",
    "release-review/RELEASE-1.4.0.md",
    "release-review/RELEASE-1.5.0.md",
    "release-review/RELEASE-1.5.1.md",
    "release-review/RELEASE-1.5.2.md",
    "release-review/RELEASE-1.6.0.md",
}
ROOT_DIRS = ("assets", "bootstrap", "compat", "lib", "media", "docs", "examples")
ZIP_TIME = (2026, 9, 12, 0, 0, 0)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def release_files() -> list[Path]:
    files = [ROOT / name for name in ROOT_FILES]
    for directory in ROOT_DIRS:
        files.extend(path for path in (ROOT / directory).rglob("*") if path.is_file())
    files = sorted(set(files), key=lambda path: path.relative_to(ROOT).as_posix())
    missing = [str(path.relative_to(ROOT)) for path in files if not path.exists()]
    if missing:
        raise SystemExit("missing release inputs: " + ", ".join(missing))
    return files


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output-dir", required=True, type=Path)
    parser.add_argument("--legacy", action="store_true", help="Build for older Gen 1–3 API 2 hosts")
    args = parser.parse_args()

    manifest = json.loads((ROOT / "manifest.json").read_text(encoding="utf-8"))
    version = manifest["version"]
    args.output_dir.mkdir(parents=True, exist_ok=True)
    archive = args.output_dir / f"Lightweight-Weather-and-Skies-{version}.zip"
    files = release_files()
    if args.legacy:
        archive = archive.with_name(f"LWS-API2-{version}.zip")
        files = [p for p in files if ROOT / "compat/gen4" not in p.parents]
        manifest.update(api=2, games=["gen1","gen2","firered","leafgreen","emerald","ruby","sapphire"],
                        game_version=">=0.1.37 <2.0.0", gen2compat=True,
                        description="Legacy API 2 weather for Gen 1, Gen 2 and Gen 3.")

    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as bundle:
        for path in files:
            relative = path.relative_to(ROOT).as_posix()
            info = zipfile.ZipInfo(relative, ZIP_TIME)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            data = path.read_bytes()
            if args.legacy and relative == "manifest.json":
                data = (json.dumps(manifest, indent=2) + "\n").encode()
            elif args.legacy and relative == "main.lua":
                data = (ROOT / "tools/legacy_entry.lua").read_bytes()
            bundle.writestr(info, data, compresslevel=9)

    with zipfile.ZipFile(archive) as bundle:
        bad = bundle.testzip()
        names = bundle.namelist()
    if bad:
        raise SystemExit(f"ZIP CRC failed at {bad}")
    if names != [path.relative_to(ROOT).as_posix() for path in files]:
        raise SystemExit("ZIP inventory differs from the selected release inputs")

    receipt = {
        "artifact": archive.name,
        "version": version,
        "sha256": sha256(archive),
        "fileCount": len(files),
        "status": "PACKAGE CREATED; EXACT-ARTIFACT AUDIT AND PUBLICATION READBACK REQUIRED",
        "openChecks": [
            "Gen 3 cave air, storms and surface adapter, native-sky and public Renderer API pass source/mock regressions; fresh exact-candidate GPU/stereo/headset and real third-party backend qualification pending",
            "Winter features depend on compatible renderers. Live bird, lake and route behavior is host-specific.",
            "Gen1/2 source regressions are separate from physical headset testing",
            "sun/moon synchronized shadows require matching host-renderer integration, not just this weather ZIP",
            "dust visibility, slower firefly glow and new snow-only frost still need fresh exact-candidate visual checks",
            "showcase controls intentionally leave some manual weather selected; return WEATHER to AUTO is documented",
            "permission is owner-reported and credited, without a blanket upstream license claim",
            "this generated ZIP still needs an exact-artifact inventory, provenance, naming and media audit before publication",
        ],
        "excludedDevelopmentFiles": [
            ".git/",
            "DISCORD-POST.txt",
            "FOREST_SAVANNAH_CLIMATES.md",
            "tests/",
            "tools/",
            "previews/",
        ],
        "files": names,
    }
    receipt_path = args.output_dir / ("LEGACY-RECEIPT.json" if args.legacy else "RELEASE-RECEIPT.json")
    receipt_path.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"archive": str(archive), "sha256": receipt["sha256"], "files": len(files)}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
