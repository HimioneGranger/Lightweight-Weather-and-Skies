![LWS • Lightweight Weather & Skies](previews/lws-sky.svg)

<p align="center">
  <strong>One weather mod for seven games</strong><br>
  <a href="https://github.com/HimioneGranger/Lightweight-Weather-and-Skies/releases/download/v1.6.0/Lightweight-Weather-and-Skies-1.6.0.zip"><strong>Download LWS 1.6.0</strong></a> ·
  <a href="#installation">Installation</a> ·
  <a href="#weather-controls">Weather controls</a> ·
  <a href="https://github.com/HimioneGranger/Lightweight-Weather-and-Skies/releases/tag/v1.6.0">Release notes</a>
</p>

Watch a storm move in over Hoenn, walk through a blizzard in Kanto, or catch an aurora over Johto. LWS loads the right weather system for your game from a single ZIP.

| Kanto | Hoenn | Johto & Kanto |
| :---: | :---: | :---: |
| ![FireRed blizzard](previews/FireRed-Blizzard.gif) | ![Emerald rainstorm](previews/Emerald-Rainstorm.gif) | ![SoulSilver thunder blizzard](previews/SoulSilver-Thunder-Blizzard.gif) |
| FireRed · LeafGreen | Ruby · Sapphire · Emerald | HeartGold · SoulSilver |

## Installation

1. Check that your renderer supports **G1R API 3** and LWS. The supported G1R version range starts at 0.4.27 and ends before 1.0.0. If your app bundles LWS, install its matching app update instead.
2. Back up your settings. Replace your previous weather mod with the **Lightweight-Weather-and-Skies-1.6.0.zip** release asset in the mod manager. GitHub’s automatic source archives are for developers.
3. Enable **LWS**, restart, and head outdoors. Keep one weather provider active. All seven games use the same package.

## Weather controls

Open **Mod Options → LWS** in Gen 3. In HeartGold and SoulSilver, open **Weather** and look under **Showcase** for one-time effects. Menu placement depends on your renderer.

| Try this | What happens |
| --- | --- |
| **Weather** | Choose from 20 settings. Auto follows local conditions, Cycle rotates presets, and a manual selection holds your choice. |
| **Approaching Storm** | Watch clouds gather and rain intensify. Try **Anvil Crawler** during the storm, then **Rain Clearing**. |
| **Thunder Blizzard** | Strong winds drive snow across your view while lightning breaks through the whiteout. |
| **Sky Source** | Full LWS Sky draws the sun, moon and stars. Native Sky keeps the renderer’s backdrop with LWS clouds and lightning. |
| **World Clock** | Set a day to 30, 60, 90, 120 or 180 minutes, or follow real time. The default is 60 minutes. |
| **Showcase** | Pick from 15 actions. Try a meteor shower or aurora outdoors at night with Full LWS Sky. Return Weather to Auto afterward. |

## Rain, snow and caves

**Rain Puddles** and **Puddle Reflections** default to on, including in **HeartGold and SoulSilver**. Try a rainstorm on open ground. In HGSS, puddles build during rain and dry gradually afterward. Switch off reflections to keep the puddles without the mirrored scene. The renderer must support wet surfaces and reflections to draw them.

| Snow on rooftops · HeartGold | Snow on fences · SoulSilver | Cave dust · Mt. Moon |
| :---: | :---: | :---: |
| ![Snow on rooftops](previews/HeartGold-Roofs.gif) | ![Snow on fences](previews/SoulSilver-Fences.gif) | ![Dust inside Mt. Moon](previews/Mt-Moon-Ceiling.gif) |

Snow coverage on terrain, buildings and vegetation depends on the renderer’s winter support. [Browse more in-game previews](previews/).

### How local weather works in HGSS

With **Auto** and **Regional Weather** enabled, native rain, storms and snow take priority. On clear maps, a compatible renderer supplies a region identifier. LWS uses it with the day and a four-hour time window to vary cloud cover and light rain. Version 1.6.0 does not apply individual climate profiles for Ilex Forest, the Lake of Rage or the Johto coast.

## Renderer integration

Load the root manifest once per session. The host handles drawing, menus and persistence. Register showcase actions separately from saved choices so they never replay on reload. Keep a single owner for precipitation and surface drawing.

[Gen 3 renderer API](docs/RENDERER_API.md) · [HGSS integration](docs/HGSS.md) · [Rain surfaces](docs/RAIN_SURFACES.md) · [Changelog](CHANGELOG.md)

Build the unified ZIP from source with `python tools/package_release.py --output-dir dist`. Desktop runs covered menu selections, showcase actions and settings reloads across all seven games. Selected effects received visual checks. Physical Quest and iPhone verification of the unified build is pending.

## Credits and license

LWS is derived from [The World](https://github.com/MrKrisSatan/The_World). Thanks to MrKrisSatan, THCrazy and Bo. Optional [Stadium Cries by Lockerz102](https://github.com/Lockerz102/Stadium-Cries/releases) is distributed separately.

Original LWS work is covered by [GPLv3](LICENSE) with [required attribution](ATTRIBUTION.md). Upstream code and assets retain their own terms. See [third-party notices](THIRD_PARTY_NOTICES.md), [weather audio](assets/sounds/WEATHER_AUDIO_CREDITS.md), [nature audio](assets/sounds/nature/SOUND_CREDITS.md) and the [MIT component notice](lib/voxel_atmos/NOTICE.md).
