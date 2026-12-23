## Lightweight Weather & Skies 1.4.0

A storm now has a darker, more textured cloud base, more visible rain streaks and a stronger rain loop on Quest. The rain particle budget and lightning schedule stay the same.

### Rain on water and land

- Compatible Gen 3 renderers can draw impacts on water, puddles that grow and dry, and sprite reflections clipped to the puddles. Turning off reflections keeps the impacts visible.
- Window renderers can sample the storm at the exterior map location. The host supplies the street view and clock.
- This release includes the connected-route and save fixes from 1.3.2, plus the hook for lightning in water reflections.

### Installation

Download **Lightweight-Weather-and-Skies-1.4.0.zip** below. Back up your save, replace the old mod in your mod manager, enable one copy and restart. The renderer and platform bridge are separate. Hosts that already bundle LWS should use their matching app update.

[See the renders and host requirements](https://github.com/HimioneGranger/Lightweight-Weather-and-Skies/tree/v1.4.0#rain-on-water-and-land)

The desktop replay exercised the new surface adapter with both eyes, 16 FireRed water configurations and an Emerald pond. This checks the rendering paths. It does not establish a headset frame rate.
