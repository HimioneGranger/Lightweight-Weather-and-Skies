"""Verify the exact release ZIP against its clean, committed source checkout."""
import hashlib
import json
import runpy
import subprocess
import sys
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
archive = Path(sys.argv[1]).resolve()
baseline = 'e4e24ba23de769a4b21316f67133941f37f19549' # public v1.4.0
def git(*args):
    return subprocess.check_output(['git', '-C', str(root), *args]).decode().strip()

assert not git('status', '--porcelain'), 'Release checkout is not clean'
revision = git('rev-parse', 'HEAD')
packager = runpy.run_path(str(root/'tools/package_release.py'))
paths = packager['release_files']()
expected = {p.relative_to(root).as_posix(): p for p in paths}
with zipfile.ZipFile(archive) as bundle:
    assert bundle.testzip() is None, 'CRC failure'
    assert len(bundle.namelist()) == len(set(bundle.namelist())), 'Duplicate ZIP entry'
    assert set(bundle.namelist()) == set(expected), 'Unexpected ZIP inventory'
    for name, path in expected.items():
        assert bundle.read(name) == path.read_bytes(), 'Source mismatch: '+name
        assert not name.startswith(('tools/', 'tests/', '.git/')), 'Development file included'
    manifest = json.loads(bundle.read('manifest.json'))
    assert manifest['version'] == '1.5.2'
    assert manifest['api'] == 2 and not any(k.startswith('compat/gen4/') for k in expected)
    assert manifest['games'] == ['gen1', 'gen2', 'firered', 'leafgreen', 'emerald', 'ruby', 'sapphire']
    assert 'docs/RENDERER_API.md' in expected and 'examples/renderer_api_v1.lua' in expected
    assert {'release-review/RELEASE-1.3.0.md','release-review/RELEASE-1.3.1.md','release-review/RELEASE-1.3.2.md','release-review/RELEASE-1.4.0.md'} <= set(expected)
    assert 'compat/gen3/RseSandstorm.lua' not in expected, 'Unfinished sandstorm experiment included'

runtime = git('diff', '--name-only', baseline, 'HEAD', '--', 'lib', 'compat',
              'bootstrap', 'main.lua', 'weather_main.lua').splitlines()
assert set(runtime) == {
    'compat/gen3/WorldClock.lua',
    'compat/gen3/Gen3Options.lua',
    'compat/gen3/Gen3Tick.lua',
    'compat/gen3/RealTimeClockCompat.lua',
    'compat/gen3/RseClock.lua',
    'compat/gen4/Catalog.lua',
    'compat/gen4/SnowMesh.lua',
    'compat/gen4/TreeSnow.lua',
    'lib/QuestStorm.lua',
    'compat/gen3/RseWeather.lua',
    'compat/gen4/main.lua',
    'compat/gen4/manifest.json',
    'compat/gen3/Gen3Host.lua',
    'compat/gen3/SnowSurface.lua',
    'compat/gen3/SnowObjects.lua',
    'compat/gen3/WinterRenderer.lua',
    'lib/Winter.lua',
    'lib/SnowSurfacePolicy.lua',
    'lib/voxel_atmos/SnowGround.lua',
    'lib/CaveDust.lua',
    'lib/DramalessAtmos.lua',
    'lib/Particles.lua',
    'lib/TimeOfDay.lua',
    'lib/Types.lua',
    'lib/voxel_atmos/CavePass.lua',
    'lib/voxel_atmos/PrecipBuffers.lua',
    'lib/voxel_atmos/RainInstances.lua',
    'lib/voxel_atmos/WorldPrecip.lua',
}, runtime
assert not git('diff', '--name-only', baseline, 'HEAD', '--', 'assets',
               'SOURCE_PROVENANCE.json', 'THIRD_PARTY_NOTICES.md',
               'release-review/AUDIO-SOURCES.json', 'release-review/AUDIO-PROVENANCE.json'), 'Provenance/assets changed'
digest = hashlib.sha256(archive.read_bytes()).hexdigest()
receipt_path = archive.parent/'RELEASE-RECEIPT.json'
receipt = json.loads(receipt_path.read_text())
assert receipt['sha256'] == digest and receipt['fileCount'] == len(expected)
receipt.update(status='EXACT-ARTIFACT AUDIT PASSED; DEVICE LIMITATIONS DISCLOSED',
               sourceCommit=revision, baselineCommit=baseline,
               runtimeChanges=runtime, sourceInventoryVerified=True,
               provenanceAndAssetsUnchanged=True)
receipt_path.write_text(json.dumps(receipt, indent=2)+'\n', encoding='utf-8')
(archive.parent/'SHA256SUMS.txt').write_text(digest+'  '+archive.name+'\n', encoding='utf-8')
print(json.dumps({'audit':'PASS','commit':revision,'files':len(expected),'sha256':digest}))
