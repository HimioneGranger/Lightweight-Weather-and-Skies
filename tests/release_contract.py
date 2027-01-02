#!/usr/bin/env python3
"""Static release-contract checks that do not require the game runtime."""

from __future__ import annotations

import json
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def text(relative: str) -> str:
    return (ROOT / relative).read_text(encoding="utf-8")


def require(relative: str, *needles: str) -> None:
    body = text(relative)
    for needle in needles:
        assert needle in body, f"{relative}: missing {needle!r}"


manifest = json.loads(text("manifest.json"))
assert manifest['version'] == '1.6.0' and manifest['api'] == 3
assert manifest['games'] == ['firered','leafgreen','ruby','sapphire','emerald','heartgold','soulsilver']
assert not (ROOT/'compat/gen4/manifest.json').exists()
require('main.lua','compat/gen4/Surface.lua','bootstrap/Regional.lua')
require('compat/Bootstrap.lua', 'lwsRendererAPI=public.api')
require('lib/Settings.lua', 'skySource')
require('docs/RENDERER_API.md', 'Renderer API v1')
require("weather_main.lua", 'local ok, bridge = pcall(V.require, "VoxelAtmosBridge")')
assert "pcall(bridge.init)" not in text("weather_main.lua")
require("compat/BattleArtClient.lua", "bindCloudCeiling", "atmosphere_effects_draft==1")
require("compat/CloudPackets.lua", "function self:ceilingAt", "altitude-65*front-110*shelf")
require("compat/Controls.lua", "about every 6 seconds", "Showcase timing is separate")
require(
    "lib/QuestStorm.lua",
    "spicy.wait=6",
    "verification=verification==true",
    "lightningRate",
    "ACTIVITY_MULTIPLIER=1.85",
    "GROUND_STRIKE_CHANCE=.58",
    "ANVIL_CLOUD_SHARE=.72",
)
require("lib/QuestStormBolt.lua", "SPICY_WIDTH_BOOST=2.25", "function Bolt.widthScale")
require("lib/Audio.lua", "Audio._thunderDuck=2.5", "gain=math.min(.90,gain*2)")
require("README.md", "Rain Puddles", "Puddle Reflections", "G1R API 3", "ATTRIBUTION.md", "previews/lws-sky.svg")
for game in manifest["games"]:
    assert game in text("README.md").lower()
require("ATTRIBUTION.md", "7(b)", "THIRD_PARTY_NOTICES.md")
require("LICENSE", "Version 3, 29 June 2007")
import hashlib
clouds = hashlib.sha256(text('compat/CloudsSource.lua').encode()).hexdigest()
require('compat/gen3/Gen3CloudAsset.lua', "Asset.SRC_SHA256 = '" + clouds + "'")
require('compat/gen3/Gen3Host.lua', 'function mod.exports.gen3.newRainSurface(host)')
require('compat/gen3/RainSurface.lua', 'float puddleMask(', 'view.diveColor', 'function M.release(view)')
require('compat/gen3/Gen3Host.lua', 'gen3.newWinter()', 'gen3.newWinterRenderer(host)')
require('compat/gen4/main.lua', 'api.newWinter=', 'api.newSnowMesh=')
require('compat/gen4/Surface.lua','api.resolve','api.newSky')
print("release contract: PASS")
