# Lightweight Weather & Skies

**One mod for seven games.** Install LWS once on a compatible API 3 host. Switch games and LWS loads the matching weather system automatically.

| Region | Games |
| --- | --- |
| Kanto | FireRed · LeafGreen |
| Hoenn | Ruby · Sapphire · Emerald |
| Johto and Kanto | HeartGold · SoulSilver |

[Install and use](#install-and-use) · [Weather gallery](previews/) · [Renderer API](docs/RENDERER_API.md) · [HGSS guide](docs/HGSS.md)

**[Download LWS 1.6.0 — unified ZIP](https://github.com/HimioneGranger/Lightweight-Weather-and-Skies/releases/download/v1.6.0/Lightweight-Weather-and-Skies-1.6.0.zip)** · [Release notes](https://github.com/HimioneGranger/Lightweight-Weather-and-Skies/releases/tag/v1.6.0)

## Weather and showcase controls

Choose **Auto** for local weather, **Cycle** to rotate through presets, or pick a storm yourself. All seven games share **20 weather choices and 15 showcase actions**, including Thunder Blizzard, Sandstorm, approaching storms, anvil crawlers, meteor showers and auroras.

- Open **Mod Options → LWS** in Gen 3 or **Weather → Showcase** in HGSS on a compatible host.
- Try **Full LWS Sky** for sun, moon and night events. **Native Sky** keeps the host backdrop with LWS clouds, weather and lightning.
- For auroras, go outdoors at night. For lightning, wait for rain or a storm. After a showcase, return Weather to **Auto** if you want local weather again.

Scripted desktop runs exercised the menu actions and save reloads in all seven games. We checked selected effects on screen. Physical Quest and iPhone verification of the unified build is pending.

## Gen 3 World Clock

In **Mod Options → LWS → World Clock**, choose 30, 60, 90, 120 or 180 minutes per day, or Real Time. The default is 60 minutes. Changing speed preserves the hour. The host stores the setting in mod options and the visual hour with the game save. Existing Real Time selections remain active.

The clock drives weather and compatible renderer lighting. Native game timers and encounters keep their own schedules. Real Time uses the local game clock in Hoenn and the device or RTC provider in Kanto. A forced Hoenn lighting preview temporarily takes precedence. Return that preview to automatic to see the moving sky.

We tested all six choices in FireRed, LeafGreen, Ruby, Sapphire and Emerald on desktop. Each game also restored a 90-minute day and the saved hour after restarting. Hardware testing is pending.

## HGSS World Clock

- Choose 30, 60, 90, 120 or 180-minute days, or Real Time. The default is 60 minutes.
- Switch between accelerated speeds without skipping ahead. Weather animation keeps its normal speed.
- Compatible hosts can save the clock and share it with Vivid Worlds, Modern Spawns and National Dex.

**Optional HGSS mods** — [Modern Spawns](https://github.com/poooooby/g1r_modern_spawns), [National Dex Gen 3](https://github.com/poooooby/national_dex_gen3), [Gen 9 Battle Sprites](https://github.com/poooooby/g9-battle-sprites-gen3) and [Gen 3 HD Sprites / WoobleView](https://github.com/poooooby/gen3-hd-sprites). Install separately. HGSS handles Timed Spawns, battle sprites and camera options. LWS does not install or enable these mods.

See the [clock integration guide](docs/HGSS.md#one-clock-for-both-eyes). The four optional mods were checked in both games on a Windows development host with its own adapter. The public adapter has automated coverage. iPhone builds 395 and 396 offer 60 minutes and Real Time only. Expanded Quest controls remain unverified.

Gen 3 snow on tall and long grass requires a renderer with winter grass support. It uses the same snow depth as 1.5.0.

## Inside Mt. Moon

Watch the warm specks drift past the sign and across the darker rock. In supported Gen 3 caves, both eyes see the same dust motes. Walls hide them from view, and the effect shuts off when you enter an ordinary building.

![Dust drifting below the limestone ceiling in FireRed’s Mt. Moon](media/mt-moon-dust.gif)

[Look up at the stalactites in the second GIF](https://github.com/HimioneGranger/Lightweight-Weather-and-Skies/blob/main/previews/Mt-Moon-Ceiling.gif) · [Browse all 23 previews](https://github.com/HimioneGranger/Lightweight-Weather-and-Skies/tree/main/previews)

LWS draws the dust. The FireRed preview renderer supplies the enclosed cave, including a fix for missing ceilings. Updating LWS alone cannot restore a missing ceiling in an older renderer.

## Storms across Kanto, Hoenn and Johto

**Lightning warning** — the thunderstorm and Thunder Blizzard clips contain flashes.

| FireRed · Pewter City | LeafGreen · Pewter City |
| --- | --- |
| ![Thunderstorm gusts tilt the rain in Pewter City](media/fr-gusts.gif) | ![Blizzard winds drive snow across Pewter City](https://raw.githubusercontent.com/HimioneGranger/Lightweight-Weather-and-Skies/main/previews/LeafGreen-Blizzard.gif) |

| Emerald · Route 113 | Sapphire · Route 113 |
| --- | --- |
| ![Lightning illuminates windblown snow on Route 113](https://raw.githubusercontent.com/HimioneGranger/Lightweight-Weather-and-Skies/main/previews/Emerald-Thunder-Blizzard.gif) | ![Gusting rain reduces visibility on Route 113](https://raw.githubusercontent.com/HimioneGranger/Lightweight-Weather-and-Skies/main/previews/Sapphire-Rainstorm.gif) |

Gen 3 thunderstorms push rain sideways in pulses. The [weather gallery](https://github.com/HimioneGranger/Lightweight-Weather-and-Skies/tree/main/previews) lets you compare rain, blizzards and Thunder Blizzard in all five Gen 3 games and both Johto remakes. These are controlled desktop captures from one eye. The Gen 3 snow presets depend on the renderer.

## Winter in 1.5

With a compatible renderer, snow builds into raised drifts and footsteps leave paired sneaker prints. At full intensity, a blizzard or thunder blizzard builds cover twice as fast as ordinary snow. A verified route connection can carry the trail into the next map.

- [Gen 3 renderers](docs/SNOW_SURFACES.md) can coat roofs, tree crowns, fence rails and signs. Real landing and takeoff events can shake snow loose. A bird taking off from snowy ground kicks up powder.
- [HeartGold and SoulSilver](docs/HGSS.md) have an optional raised ground mesh and tracks. Existing hosts need the new renderer hooks.
- [Frozen ponds](docs/WINTER.md) require the host to enable the ice surface and native sliding together. Without that support, water remains open.

| HeartGold · Viridian Forest | SoulSilver · Snow on a cuttable sapling |
| --- | --- |
| ![Walk between snowy crowns in tall grass](previews/HeartGold-Viridian.gif) | ![Snow rests on the leaves of a small tree beside the stairs](previews/SoulSilver-Sapling.gif) |
| **HeartGold · New Bark Town roofs** | **SoulSilver · Fence rails and posts** |
| ![Snow follows the sloping roofs in New Bark Town](previews/HeartGold-Roofs.gif) | ![Snow on fence rails and posts beside a flower bed](previews/SoulSilver-Fences.gif) |

These desktop previews start with deep snow in a development renderer. The host supplies the models and draws snow on scenery. The GIFs show one eye with hands hidden.

## HeartGold and SoulSilver

Use the same LWS package as Gen 3. See the [HGSS integration guide](docs/HGSS.md) for renderer requirements.

| HeartGold · Thunder Blizzard | SoulSilver · Thunderstorm |
| --- | --- |
| ![Wind drives snow through Violet City during a thunder blizzard](media/hg-thunder-blizzard.gif) | ![Rain sweeps across Violet City in gusts](media/ss-rainstorm.gif) |

HGSS follows native rain, thunderstorms, snow and blizzards. A host can also select Thunder Blizzard and draw dust in caves it identifies. One clock drives sky color, cloud lighting and the day-to-night blend. The renderer supplies visibility, lightning, terrain lighting and stereo projection. Headset validation of this release is pending.

## Rain on water and land

![Rain rings spreading across the channel south of Pallet Town under a storm front](media/pallet-storm.gif)

**Pallet Town, looking south toward Route 21.** Watch the near end of the channel. Each splash leaves a ring, even when water reflections are off.

| Heavy rain | Thunderstorm |
| --- | --- |
| ![Pale rain clouds above the channel](media/pallet-rain.png) | ![Dark storm clouds at the same camera position](media/pallet-front.png) |

Storms use darker cloud undersides, brighter rain streaks and a stronger rain loop on Quest. The storm particle budget and lightning frequency are unchanged. Storm fronts follow the exit you take across connected Gen 3 routes, including when two exits share a map edge. Save and resume along the way and the front keeps its position.

| Puddles in Pallet Town | Looking out from upstairs |
| --- | --- |
| ![A trainer reflected in a puddle beside a house](media/pallet-puddles.png) | ![Rain on the window with Route 21 beyond the fence](media/pallet-window.png) |
| Walk across a puddle and the reflection stays inside its edges. | The window can sample the storm outside while the room stays dry. |

![Rain striking a pond at night on Emerald Route 117](media/route117-night.gif)

**Route 117, Hoenn, after dark.** The same impact effect follows the pond surface. On land, wet patches shrink after the rain stops.

These are desktop renders with the shared Gen 3 host. The mod includes an [optional rain surface adapter](docs/RAIN_SURFACES.md). The host supplies the world, sprite and window views, map data and optional splash artwork. Older renderers need integration to show these effects. The clips use controlled weather and show one eye.

## What it adds

- Drifting clouds, regional weather, lightning, delayed thunder and occasional rainbows.
- Day and night colors, stars, lunar phases, auroras and meteor showers.
- Rain, snow, frost, blowing sand, dust, fireflies and nature sounds.
- **Full LWS Sky** or **Native Sky** for players who prefer their host’s sun, moon and sky.

![Cloud formation renderer preview](media/cloud-formation-preview.gif)

*Accelerated cloud formation and breakup in an isolated renderer preview.*

## A sky that changes as you play

### Day and night

The sky moves through warm dawn, morning, blue daytime, late-afternoon warmth, sunset and deep-blue night. Colors blend between times instead of switching in hard bands. The sun and moon change position with the clock, while the clouds pick up warmer sunlight or cooler nighttime colors.

Use the main **DAYTIME** control to let the clock run or hold a particular time for exploring and screenshots. The tested host setup includes morning, late afternoon and dusk choices as well as day and night; the exact choices and cycle speed come from your host/bridge. A pinned NIGHT is useful for previews, but it is not the same as letting days pass naturally.

For the full experience, use a running clock such as **CYCLE**, **WEATHER → AUTO**, and **LITE WEATHER FX → REGIONAL WEATHER → ON**. You do not need to manually trigger every event.

### Northern lights

Aurora is one evolving sky effect built from **two moving curtain layers**, not a collection of separate sky textures. Its **three special flourishes** are a curtain that splits and reconnects, rose-pink fringes, and an overhead crown. The normal curtains also develop brighter moving bands. Green and teal glow along the lower folds while violet and rose drift through the higher folds; the colors and shapes change gradually instead of playing one fixed animation.

The display has a saved, world-anchored direction, so turning your head does not drag it around. Most natural displays appear toward the north; occasional ones take a different bearing, and any outdoor region can see them at night. The chosen night and bearing vary between saved 15-day blocks. Within a display, slow waves and moving light packets keep the folds from looking identical from one moment to the next. The spicy showcase brings the three flourishes forward sooner; it does not create a different natural aurora frequency.

Natural aurora nights are picked from each **15-day block** of the saved in-game day counter. That means a randomly chosen night, not a guarantee every fifteenth night or a new roll each time you enter a map. You still need to be outdoors at night with the clock advancing to catch one.

![Northern lights in Quest development footage](media/aurora-development.gif)

*Real Quest development footage. This is a showcase, not a promise that every natural aurora reaches the same intensity.*

Want to see one now? Set **DAYTIME → NIGHT**, go outdoors, and open **LITE WEATHER FX → SHOWCASE CONTROLS** for the aurora preview. The spicy option brings out the bigger flourishes for clips 🌶️. Close all menus after triggering it. Showcase controls do not make natural auroras permanently more common.

### The lunar cycle

The moon has a **30-in-game-day cycle**: new moon, waxing phases, full moon, waning phases, then back to new. Its cratered surface stays the same while the illuminated portion changes. A new moon can be very faint; a full moon is the easiest phase to spot.

The phase follows the saved natural-day counter—not 30 real-world days. Holding the time on NIGHT does not advance a whole lunar month. **LITE WEATHER FX → LUNAR CYCLE** shows the current day; **SHOWCASE CONTROLS → MOON PHASE PREVIEW** lets you try waxing, full, waning, crescent and new phases, then return to NATURAL. Previewing a phase does not rewrite the natural day count.

![Lunar cycle renderer preview](media/lunar-cycle-preview.gif)

*Actual lunar texture and phase renderer, enlarged for visibility. Thirty in-game days are compressed into this 12-second preview; this is not gameplay footage or the moon's normal screen size.*

### Regional weather

Kanto and beta Johto do not use identical weather odds everywhere. With **WEATHER → AUTO** and **REGIONAL WEATHER → ON**, each outdoor area has a **climate profile**—a weather biome that weights clear skies, rain, storms and wind, and can change a front's size, speed or duration. This changes the sky and weather, not the terrain or Pokémon encounters. These are tendencies, not guaranteed forecasts or instant weather changes at a town border. Nearby maps share larger weather regions, and fronts can carry a spell toward neighboring regions instead of rerolling the whole sky on every boundary.

Kanto examples:

| Area | Weather personality |
| --- | --- |
| Pallet and Route 1 | More clear spells, fewer storms. |
| Viridian and Route 2 | Rain-favoring woodland weather. |
| Viridian Forest | Its own wetter forest climate, persisted separately from Route 2. |
| Pewter and Routes 3–4 | Breezier foothills, with shorter wet spells. |
| Vermilion and nearby coastal routes | Windier, stormier weather and quicker-moving fronts. |
| Celadon and Saffron | A calmer, clearer central-Kanto balance. |
| Lavender and the eastern coast | More rain and longer wet spells. |
| Fuchsia and the lowland routes | Wetter conditions and slower, longer-lasting storms. |
| Safari Zone outdoor areas | A shared savannah climate: sunnier and windier, with faster lightning during storms. |
| Cinnabar and the southern sea routes | Windier island weather with stronger storm tendencies. |

Gen 2 beta adds Johto climate profiles too:

| Area | Weather personality |
| --- | --- |
| New Bark and Cherrygrove side | More clear spells and gentler storms. |
| Ilex Forest and Azalea side | Wetter, slower-moving woodland weather. |
| Violet, Goldenrod, Ecruteak and National Park | A comparatively balanced plains/central mix. |
| Olivine, Cianwood and western sea routes | Windier coast with faster, stronger storm fronts. |
| Mahogany and Lake of Rage | Wetter lake country with longer rain and more storm tendency. |
| Blackthorn, Mt. Silver and highland routes | Breezier highland fronts. |

Viridian Forest and the outdoor Safari Zone are deliberately their own persisted weather regions rather than copies of neighboring Route 2 or Fuchsia. The Safari's sunnier, windier savannah also runs storm lightning faster. Johto behavior is still beta and needs the same on-device verification noted below.

There is also a special combination to watch for around **Pewter and the outdoor Mt. Moon approaches on Routes 3–4**: a natural aurora night can bring light snow with partly cloudy skies. It needs AUTO weather and regional weather enabled; it does not make snow fall inside the cave.

Turning regional weather off removes these local preferences. Manually choosing rain, snow or another weather is still useful when you want a particular scene rather than the natural selection.

## Storms that roll in

Storms form, travel through connected outdoor maps, and eventually dissipate. Ahead of a storm, wind and haze can build; clouds grow denser before the remaining gaps close into overcast. Lightning can glow inside distant clouds, with quieter delayed thunder. The storm is not meant to restart from scratch at every route boundary.

![Approaching storm cloud renderer preview](media/approaching-storm-preview.gif)

*Actual moving-front simulation and cloud renderer, accelerated 20× in an isolated scene. The background is a simple preview backdrop; terrain, rain, thunder and distant lightning are not shown here. This is a cloud-approach demonstration, not headset gameplay footage.*

To record your own: go outdoors, face the horizon you want, then select **LITE WEATHER FX → SHOWCASE CONTROLS → APPROACHING STORM**. This selects STORM and MOVING automatically. Close all menus and give the front time to reach you. It leaves STORM selected afterward; return WEATHER to AUTO when you want natural weather again.

As rain clears, precipitation tapers, clouds break up and daylight returns. A faint rainbow can occasionally appear when the sun is low enough. **RAIN CLEARING TEST** previews that recovery while it is raining; it leaves WEATHER on CLEAR.

## Lightning

Flashing-light warning. There are **three visible lightning styles**: forked sky-to-ground strikes, anvil crawlers that spread across the cloud underside, and rolling light that travels through the cloud deck. A **fourth, distant-cloud style** lights the horizon without drawing a close bolt. All four families have **20 shape/timing profiles each (80 total)**, varying branching, sweep, width, glow spread and flash dispersion. These are variations within four styles, not 80 separate effects.

Each family shuffles twenty profiles without an immediate cycle-boundary repeat or identical consecutive cycle order. Individual events also vary their paths and placement. Anvil crawlers have longer, thinner winding channels with three to five branches and secondary forks growing from their junctions. Half the ground-strike profiles have clearer descending forks; the others retain subtle branching. Natural storms are more active, ground strikes are the majority of nearby events, and **FULL** has stronger storm illumination. **SOFT** retains gentle brightness and timing, and **OFF** disables lightning. Each event uses one static stereo-shared mesh, capped at 1,944 anvil or 864 ground vertices. Larger screen coverage and increased activity are not free; no zero-cost or headset FPS claim is made.

Expand a preview to play its GIF. The anvil and ground previews were captured from 1.1.0 at normal speed and natural FULL brightness using the actual lightning/cloud renderer in an isolated scene—not headset gameplay footage. The rolling preview is retained from 1.0. Each shows an example, not every profile.

<details><summary>Forked lightning</summary>

![Forked lightning renderer preview](media/lightning-forked.gif)

</details>

<details><summary>Anvil crawlers</summary>

![Anvil crawler renderer preview](media/lightning-anvil.gif)

</details>

<details><summary>Rolling cloud lightning</summary>

![Rolling cloud illumination renderer preview](media/lightning-rolling.gif)

</details>

## Install and use

1. Back up your save and settings. Check that your renderer supports LWS on G1R API 3 (0.4.27 or newer, below 1.0).
2. If LWS comes with your app, update the app. Otherwise, import the [unified ZIP](https://github.com/HimioneGranger/Lightweight-Weather-and-Skies/releases/download/v1.6.0/Lightweight-Weather-and-Skies-1.6.0.zip) in the mod manager. To build from source, run `python tools/package_release.py --output-dir dist`.
3. Replace the old copy, enable **LWS** and restart. Keep only one weather provider enabled. The unified build retains the existing mod ID. Hosts that previously bundled a separate HGSS provider must migrate its settings.
4. Check for one **LWS** entry. If the menu or weather effects are missing, check your renderer version before reinstalling.

**Older API 2 hosts** including Gen 1 and Gen 2 can use [1.5.2](https://github.com/HimioneGranger/Lightweight-Weather-and-Skies/releases/tag/v1.5.2) or build with `python tools/package_release.py --legacy --output-dir dist`. The legacy build shares the same ID. Install only the package matching your host.

### Renderer integration

The host must provide the game renderer, menu integration and save handling. Load the root manifest once per game session. Use the [Gen 3 renderer API](docs/RENDERER_API.md) or [HGSS exports](docs/HGSS.md). Expose the normal option schema and register `weatherRows(game, setOption)` actions separately from saved choices. The setter takes a key and value and must persist changes through the active game’s options. Never replay a showcase on load. Keep one precipitation and surface renderer per view.

### Compatibility and release status

The compatibility reports below refer to specific host versions. The 1.4.0 desktop checks do not establish a headset frame rate.

| Game and platform | Required host pieces | Status |
| --- | --- | --- |
| Gen 1 on Windows / PC | Battle Art 1.10.9 or later includes the merged [companion-integrity fix (PR #57)](https://github.com/absol89/DramaticShapeVoxelMod/pull/57) | Tested by the owner on Gen1Recomp 0.2.24 with Battle Art 1.11.0: moving clouds, stars, sun and rain modes passed. Broader performance is not claimed; unfixed stock 1.10.8 is not claimed. |
| Gen 1 on standalone Quest | Compatible Battle Art plus `BATTLE_ART_QUEST_COMPAT` | Main 1.0 track. The owner accepted the private RC Lab visual and audio checks. The final cloud-spacing adjustment was tested on PC, not separately viewed on Quest; the public ZIP is a separate artifact. |
| Gen 2 on standalone Quest | Compatible Gen 2 Battle Art plus its Quest bridge | Beta. Clouds and general weather were reported working in private Lab 34; weather and lightning need more on-device feedback. Gen 2 performance was not measured for this release. |
| Gen 3 on FireRed, LeafGreen, Ruby, Sapphire and Emerald | Compatible Gen 3 renderer and weather bridge | The rain adapter was exercised in FireRed and Emerald on desktop. World Clock passed desktop tests in all five games. Physical devices need separate verification. |
| Gen 4 on HeartGold and SoulSilver | Compatible HGSS renderer and [unified API 3 build](docs/HGSS.md) | Both games passed desktop menu and reload tests. Other DS games are unverified. |
| Android phone/tablet, non-VR | Compatible Battle Art with the companion-integrity fix | Alpha. Earlier S24 testing uncovered compatibility issues; report device/version and a clip if something does not render. |

Quest routing activates only when the standalone bridge is detected. Android by itself does not select the Quest path. PCVR and unrelated renderers are not claimed.

An earlier combined build was reported to show clouds without weather and to slow dialogue/map entry through the Poké Ball throw. The owner reports those checks passed on the latest private Gen 1 Quest Lab; the latest PC rain comparison also passed. These checks do not establish Gen 2 or Android performance. Please report a recurrence with a before/after clip. Permission for a light Quest derivative was supplied in conversation; the project has no blanket license for upstream material.

The main options page keeps **WEATHER**, **DAYTIME**, and **LIGHTNING** (FULL/SOFT/OFF) within easy reach. Open **LITE WEATHER FX** for storm pace/motion, constellations, regional weather, nature ambience, local cries and lunar information.

**LITE WEATHER FX → SHOWCASE CONTROLS** holds the storm, lightning, aurora, meteor and lunar previews. They are opt-in; ordinary CALM/RARE/ACTIVE lightning pace remains in the regular weather options. **LIGHTNING: MAKE IT SPICY** is a two-minute verification mode with forward-facing forked strikes and anvil crawlers about every six seconds. Close every menu and keep looking forward. FULL shows the sharp bolts; SOFT suppresses them. The showcase does not change the natural event schedule. Some previews intentionally select STORM, CLEAR or light snow; switch WEATHER back to AUTO afterward to resume natural weather.

If weather options or the Showcase tab are missing, report your platform, LWS and Battle Art versions, whether the Quest bridge is installed, and your mod list. Include a short clip. A missing Showcase tab is an LWS/menu-load problem; installing the Android layer on PC is not the fix.

“Lightweight” is the design goal, not a zero-performance-cost promise. Dialogue, map-entry, or area-transition slowdown should be reported separately from visual correctness, with the same mod list and a before/after clip.

## Sky source (1.3.0; fresh headset qualification pending)

**SKY SOURCE → FULL LWS SKY** is the default, including for existing saves with no preference. **NATIVE SKY** keeps the active renderer's own skybox, sun/moon and stars where provided, while retaining **LWS clouds, lightning, precipitation, ground weather and weather visibility fog**. Clouds and lightning still respect their own ON/OFF and accessibility controls. Native mode does not invent celestial bodies absent from the host sky.

The option is available in weather controls and the mod's settings. It can be changed live. LWS stops its separate night-sky colour replacement, celestial overlays and celestial shadow steering in native mode; storm dimming and lightning flashes remain weather effects. Switching back restores full LWS sky. Hosts can query the live `usesNativeSky()` export, and packet hosts receive `replaceCelestials=false` in native mode. Fresh exact-1.3.0 headset and real third-party backend qualification remain pending.

## Optional cries

For an optional cry pack, see [Stadium Cries by Lockerz102](https://github.com/Lockerz102/Stadium-Cries/releases) and follow its own installation instructions and credits. The linked release currently lists Stadium/game-era packs; do not assume it includes the separately supplied Dynamic Cries anime pack.

No anime clips are bundled here. Local calls use the same-species engine cry fallback when an anime clip is unavailable. The recommendation is not a promise of automatic pack import or verified integration with every cry pack.

## Credits and release status

Derived from [The World](https://github.com/MrKrisSatan/The_World), with thanks to MrKrisSatan, THCrazy and Bo. The project owner reports permission to make this light-performance derivative, initially for Quest and intended for broader compatibility. This is not an upstream release or a blanket license over third-party material.

See [third-party notices](THIRD_PARTY_NOTICES.md), [weather-audio credits](assets/sounds/WEATHER_AUDIO_CREDITS.md), [nature-audio credits](assets/sounds/nature/SOUND_CREDITS.md), and the retained [MIT notice](lib/voxel_atmos/NOTICE.md). Technical compatibility identifiers are kept for existing saves and host integration.

Weather audio rotates between multiple rain, wind and thunder recordings to make loops less noticeable. Automated playback checks passed, and the owner accepted the latest Gen 1 Quest thunder pass. Experimental cloud shadows are not included.

See the [GitHub releases](https://github.com/HimioneGranger/Lightweight-Weather-and-Skies/releases) for current notes. Source permission and individual recording licenses are not interchangeable.
