## Lightweight Weather & Skies 1.3.1

- A storm selected in the weather menu now cancels any unfinished automatic weather change. This keeps the approaching cloud from disappearing when the old timer expires.
- Compatible Gen 3 renderers can reuse rain geometry across eyes and draw stars, auroras and snow with less repeated work. Rain falls back to the existing path if instancing is unavailable.
- Quest hosts can reuse sound templates and prepared nature streams. The included recordings still work without an external PCM cache.

Native sky selection and Renderer API v1 remain available. Install the ZIP using the same mod manager as 1.3.0. The renderer and Quest host are separate downloads. This standalone package has desktop regression coverage. The Quest 3 storm walk used the integrated FireRed build, so its FPS numbers do not apply to every host.
