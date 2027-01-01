# Ultimate Light Rail Creator Hub

The [GitHub Pages site](https://mrnickert.github.io/ultimate-light-rail/landing/) introduces ULR for Transport Fever 3 and guides creators through Station API v1 and v2. ULR 2.5 adds freight tracks to fixed v2 layouts. Configurable v1 stations continue to serve passengers.

## Build locally

From the repository root, install the Markdown renderer and build the site. The generated API references can be read offline.

```powershell
python -m pip install --target dist/creator-hub-tools -r scripts/creator-hub-requirements.txt
python scripts/build_creator_hub.py
python -m http.server 8000 --bind 127.0.0.1 --directory dist/creator-hub
```

Open [the local Creator Hub](http://127.0.0.1:8000/landing/). You can also open `dist/creator-hub/landing/index.html` directly. Keep the adjacent media and downloads directories with the site. Rebuild after changing source files.

## Check the local build

Run `python scripts/export_station_profiles.py --check` to compare the Layout Explorer catalogue with Core. This check requires a local Transport Fever 3 installation and Teal 0.24.8. Use `--game` for the game directory and `--teal` for the path to `tl.exe` if installed elsewhere.

After building the site, run `node scripts/test_creator_hub.cjs`. This requires Node.js, the `playwright` package available locally or through `NODE_PATH`, and Playwright's Chromium browser. To use an installed copy of Microsoft Edge, set `$env:PLAYWRIGHT_CHANNEL = "msedge"` in PowerShell first.

## Maintain the site

For v2, select Underground (−1), Ground (0) and Elevated (+1) together.
Check the combined plan, 3D view and Lua layers after editing each level.
Select freight tracks on two levels and check the exported `cargoTracks`
numbers against each level. Clear all freight selections and verify that
the passenger-only export omits the field.
Verify that both the fixed tracks archive and the developer kit include
`fixed_tracks` and `mixed_tracks`, including the latter's `structure.mdl`.
The explorer exports geometry. Creators supply models and connected access.

- Edit English page copy in `content.js` and the developer kit introduction in `kit.md`. The latter becomes the README at the root of the kit.
- The [Hub media directory](../media/hub/) contains gameplay screenshots supplied by the ULR author. The original technical illustration `underground-cutaway.svg` shows two levels 18 m and 36 m below ground. Match alternative text to each image when replacing it.
- Keep the explorer and examples aligned with [Station API v1](../../docs/station-api-v1.md) and [Station API v2](../../docs/station-api-v2.md). Verify both paths and their downloads in the local build.
- Update the source documents and examples in `docs/` and `examples/`. The builder assembles the downloadable archives. Treat `dist/creator-hub/` as generated output.

The [Pages workflow](../../.github/workflows/pages.yml) handles site publication. The mod.io description and game distribution have separate publication steps in the [publication guide](../README.md).
