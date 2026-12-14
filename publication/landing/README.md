# Ultimate Light Rail Creator Hub

The [GitHub Pages site](https://mrnickert.github.io/ultimate-light-rail/landing/) introduces ULR for Transport Fever 3 and guides creators through Station API v1 and v2. The layout extensions are in preview. Confirm the first distributed Core revision that includes them before updating the dependency guidance or removing the preview notice.

## Preview locally

From the repository root, run the following commands.

```powershell
python scripts/build_creator_hub.py
python -m http.server 8000 --bind 127.0.0.1 --directory dist/creator-hub
```

Open [the local Creator Hub](http://127.0.0.1:8000/landing/). You can also open `dist/creator-hub/landing/index.html` directly. Keep the adjacent media and downloads directories with the site. Rebuild after changing source files.

## Check the preview

Run `python scripts/export_station_profiles.py --check` to compare the Layout Explorer catalogue with Core. This check requires a local Transport Fever 3 installation and Teal 0.24.8. Use `--game` for the game directory and `--teal` for the path to `tl.exe` if installed elsewhere.

After building the site, run `node scripts/test_creator_hub.cjs`. This requires Node.js, the `playwright` package available locally or through `NODE_PATH`, and Playwright's Chromium browser. To use an installed copy of Microsoft Edge, set `$env:PLAYWRIGHT_CHANNEL = "msedge"` in PowerShell first.

## Maintain the site

- Edit English page copy in `content.js` and the preview developer kit introduction in `kit.md`. The latter becomes the README at the root of the kit.
- The [Hub media directory](../media/hub/) contains gameplay screenshots supplied by the ULR author. The original technical illustration `underground-cutaway.svg` shows two levels 18 m and 36 m below ground. Match alternative text to each image when replacing it.
- Keep the explorer and examples aligned with [Station API v1](../../docs/station-api-v1.md) and [Station API v2](../../docs/station-api-v2.md). Verify both paths and their downloads in the built preview.
- Update the source documents and examples in `docs/` and `examples/`. The builder assembles the downloadable archives. Treat `dist/creator-hub/` as generated output.

The [Pages workflow](../../.github/workflows/pages.yml) handles site publication. The mod.io description and game distribution have separate publication steps in the [publication guide](../README.md).
