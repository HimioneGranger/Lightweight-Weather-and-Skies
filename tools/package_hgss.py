"""Create the HGSS API 3 variant from a small allowlist of shared sources."""
import argparse
import hashlib
import json
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
FILES = (
    "lib/Types.lua", "lib/Particles.lua", "lib/TimeOfDay.lua",
    "lib/CelestialSim.lua", "lib/CaveDust.lua", "lib/Winter.lua", "compat/gen4/Catalog.lua", "compat/gen4/SnowMesh.lua", "compat/gen4/TreeSnow.lua",
    "compat/CloudLightSource.lua", "compat/CloudSpace.lua", "compat/CloudsSource.lua",
    "compat/CloudShader.glsl", "compat/gen3/assets/cloud_field_512.rgba8",
    "docs/HGSS.md", "docs/WINTER.md", "THIRD_PARTY_NOTICES.md",
    "lib/voxel_atmos/LICENSE-kanto-dynamic-weather", "lib/voxel_atmos/NOTICE.md",
)


def payload():
    files = {name: (ROOT / name).read_bytes() for name in FILES}
    for name in ("main.lua", "manifest.json"):
        files[name] = (ROOT / "compat/gen4" / name).read_bytes()
    manifest = json.loads(files["manifest.json"])
    assert manifest["api"] == 3 and manifest["games"] == ["heartgold", "soulsilver"]
    assert len(files["compat/gen3/assets/cloud_field_512.rgba8"]) == 512 * 512 * 4
    return files


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output-dir", required=True, type=Path)
    out = parser.parse_args().output_dir
    files = payload()
    version = json.loads(files["manifest.json"])["version"]
    out.mkdir(exist_ok=True, parents=True)
    target = out / f"LWS-HGSS-{version}.zip"
    with ZipFile(target, "w") as archive:
        for name, data in sorted(files.items()):
            info = ZipInfo(name, (2026, 12, 31, 0, 0, 0))
            info.external_attr = 0o100644 << 16
            archive.writestr(info, data, compress_type=ZIP_DEFLATED, compresslevel=9)
    with ZipFile(target) as archive:
        assert archive.namelist() == sorted(files)
        assert all(archive.read(k) == data for k, data in files.items())
    print(target.name, hashlib.sha256(target.read_bytes()).hexdigest())


if __name__ == "__main__":
    main()
