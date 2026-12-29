# Ultimate Light Rail 2.3.1 — publication package

Ultimate Light Rail 2.3.1 targets mod revision 131. It updates Double connections at compatible station entrances and removes the extra raised ballast bed on Third Rail approaches. Station APIs v1 and v2 remain unchanged. Packaging does not publish the mod.

The upload bundle must contain only the 2.3.1 core. The [Creator Hub](landing/README.md) builds its own SDK and example downloads. Legacy URLs are retained separately. Remote availability still requires a check. The separate 2–4–4 SDK example was tested with local validation revision 1 and Core revision 82. Nick confirmed the R2 deck finish and stairs visually on local Core revision 82. SNAP-R2 confirmed Double placement from both tram ends. Vehicle routing across the joins remains unverified. Keep earlier builds separate from the revision 131 upload.

## Visual direction and gallery

- `media/cover.png`: selected user-supplied illustrated cover, normalised to 1920×1080.
- `media/api-overview.png`: the selected API infographic, with its misleading JSON replaced by documented v1 capabilities; 1920×1080.
- `media/gameplay-elevated.png` and `media/gameplay-fenced-crossing.png`: unchanged gameplay captures.

The cover is `_metadata/0.png`. The detail gallery deliberately starts with that same designed cover (`1.png`), then the API overview (`2.png`), and the two gameplay captures (`3.png`, `4.png`). The cover and API panel are promotional illustrations, not screenshots. Model assemblies in the game are shown by the two gameplay captures. Source and image hashes are recorded in `media-provenance.json`.

## Text and previews

- `modhub-description.html`: concise escaped plain text for the native Mod Hub. No HTML elements are allowed; unsupported tags can crash its RichTextView.
- `modio-description.html`: image-led web description for the mod.io website editor. Copy into its HTML/source editing mode, not a plain-text field. Do not copy this file over the native description.
- `modio-description.md`: matching copy for a Markdown-capable editor.
- `modio-preview.html`: local preview of the web description with local image paths.
- `landing/index.html`: Creator Hub with the Layout Explorer, API references and creator downloads. Build it separately using the [site instructions](landing/README.md). Its CSS/JavaScript is not embedded in mod.io.
- `modio-fields.json`: current title, summary, tags, revision, download destinations and validation status.

The web description's image URLs target the public GitHub repository. They work for visitors only after the repository and assets are public and pushed. The in-game description and galleries are packaged locally and do not depend on those URLs. The local preview is not proof that content has been published to mod.io.

## Tags

Script Mod, Tram, Road Station, Road Construction, Depot. These labels were present in the user's in-game tag picker and describe actual included content. No Official, Curated or unrelated vehicle tags are assigned.

## Validation

The owner accepted the station visuals on Surface (revision 121), Elevated (122) and Underground (123) for the layouts inspected. The revised connections and approach visuals still need in-game checks on revision 131. Mod Hub validation is pending. See the [validation record](../docs/validation.md) for scope and open issues.

- **Connected stations.** TF3 can reject Configure changes after track is connected. Select Power supply before connecting track.
- **Parallel connections.** Check both tracks after Double placement and verify vehicle routing separately. This release does not resolve the parallel connection issue.

The owner tested the 4 m profile on revision 93 before packaging revision 94. The curved bridge decks appeared continuous. The owner also tested a level crossing and switches and confirmed that the native upgrade tool converted older track. These observations cover the layouts tested. Check mast support on other bridge types and run Mod Hub validation on the final package.

In normal and sandbox play, compare the Road/Rail group width before and after adding Light Rail. Click the left and right sides of the bulldozer button, then both edges of Road and Air. Each click should activate only the intended tool. In-game verification is pending.

The owner accepted Plaza and confirmed the routes in the Alt+F overlay. The active build path was not independently verified. No pedestrians were directly observed crossing without using a train. Mod Hub validation for revision 92 is pending.

The owner accepted the Surface passenger station designs, night lighting and revised Configure panel in TF3 during revision 90 testing. The owner also confirmed the construction button fix in build R6. The owner uploaded revision 90 to mod.io.

The owner confirmed the Light Rail and Tram filters and the entrance model transitions in TF3 on revision 89. Mod Hub reported zero errors and five warnings, all related to base-game texture references.

In revision 88, the Compact, Plaza and Central Hall entrances began using two shared 64 × 64 glass textures. This resolves six Mod Hub validation errors while keeping the glass material settings unchanged. Station layouts, pedestrian routes and both Station APIs are unchanged.

In revision 87, the owner confirmed pedestrian access from both parallel streets on four- and six-track Surface stations with underpasses and level crossings. The in-game checks also passed for Terminus, standalone Elevated stations, Arcspan and saving and reloading.

QA simulated 240 Underground Interchange configurations. In game on 86c, the owner confirmed that grass no longer showed through the entrance and that pedestrian connections worked. A slightly jagged sidewalk edge was accepted. This check did not cover every entrance change or save and reload combination.

The owner confirmed visible stairs in Arcspan revision 8 with Core 85-R1. Simulations covered 20 Arcspan configurations and 30 configurable v1 layouts. Surface Through underpasses used the complete native assembly with no extra platform floor over the openings. The simulations found no change to passenger routes. The in-game confirmation covers stair visibility in Arcspan only.

The initial cargo prototype loaded and unloaded goods in TF3 on Surface, Elevated and Underground. In revision 84, the Cargo platform visuals and corrected Combined track count passed in-game checks. Automated checks passed for 359 configurations. The latest furniture placement still needs visual confirmation on Surface and Elevated, including shared island platforms. Check a save and reload with both services before release.

The test candidate uses additive native recipe integration. GameBar and ConstructionListWindow are retained. A small checked bar adapter inserts the button and calls previous wrappers through; a scoped construction-content adapter appends the category and restores native helpers after each callback. See `docs/ui-integration.md`. The earlier integration was tested alongside Undo!. Validate the final candidate in Mod Hub before uploading.

## GitHub releases

[Publish GitHub release](../.github/workflows/release.yml) validates pull requests targeting `main` with read-only permissions. On a push to `main` that changes [modio-fields.json](modio-fields.json), automatic publication requires both a higher stable `X.Y.Z` version and a higher integer `revision`. A revision change alone does not publish a release.

1. Update both fields and keep the revision consistent with [mod.json](../mod.json) and the packaging checks.
2. Start [github-release.md](github-release.md) with the exact heading `# Ultimate Light Rail X.Y.Z · revision N`, substituting the new version and revision. Update the release notes and download names.
3. To validate locally from the repository root, run the following commands in order. Append `--before <previous-commit-sha>` to the last command to check the increase against a previous 40-character commit SHA.

```sh
python scripts/package.py
python scripts/package_publication.py
python scripts/github_release.py check
```

The workflow creates a draft for `vX.Y.Z` at the triggering commit. It uses [github-release.md](github-release.md) as the release notes and attaches only `dist/ultimate-light-rail-X.Y.Z.zip` and `dist/SHA256SUMS.txt`. It downloads and verifies the draft assets before publishing.

To backfill a missing release, open **Actions → Publish GitHub release → Run workflow**, select `main` and run it without inputs. This manual action (`workflow_dispatch`) uses the current metadata on `main` only. If the published tag, target and assets already match, the workflow leaves the release unchanged. A conflict, orphan tag or existing draft requires manual inspection. The workflow never overwrites or deletes an existing tag or published release. For a correction to a published build, prepare a new version and revision.

The [Pages workflow](../.github/workflows/pages.yml) publishes the Creator Hub and its downloads separately. Nick handles final validation and upload to mod.io through Mod Hub.

## Upload workflow

Publication requires owner approval. Keep the existing mod.io listing linked when staging an update.

1. Check that the source manifest, packaging checks, staging script and publication fields target revision 131. Keep the fallback in a separate directory. Build UI and artwork, then the 2.3.1 core and core-only publication bundle with the scripts under `scripts/`. Do not include developer-kit or example ZIPs in this bundle.
2. Compare the staged runtime with the clean 2.3.1 / revision 131 release core. Verify that the archive, publication fields and staging script all target revision 131 before using `Apply-Staging-Update.ps1`. Preserve the existing listing metadata and linkage while replacing runtime files with the clean core. Keep local diagnostic resources out of the upload. Before updating a prototype staging copy, remove its temporary stations from any test save you want to keep. The updater backs up and removes obsolete prototype resources.
3. Refresh the Mod Hub. Check the cover, selected gallery, concise description and five tags. Check the three entrance footprints and the yellow pedestrian guides. Record the new validation result. Revision 89 had zero errors and five base-game texture warnings.
4. Load the staged core. Check Third Rail and Overhead Wires on Light Rail Track, including side selection, 110 and 100 km/h limits and fence retention. Check Power supply on Passenger, Cargo, Combined and Underground Interchange stations. Separate SDK/example validation is outside this core upload preparation.
5. Merge the reviewed release PR into `main`. Check the [GitHub release workflow](#github-releases) and verify that the release links to the expected commit and offers the Core ZIP and its checksum.
6. Nick runs final Mod Hub validation and uploads the staged core through Mod Hub. Confirm the dialog says it will update the existing listing. Use `ulr-2.3.1-changelog.txt` for the single changelog field. Leave Update Metadata off if keeping the current listing copy and artwork. The web description is available separately.

7. The in-game uploader reads the integer revision in `mod.json` and offers a changelog field. It exposes no setting for the separate mod.io file version. Put `2.3.1` in the changelog. The mod.io Version column may still show `1.0`.

The developer kit is documentation and source; it is not a directly installable mod. The example is an optional add-on requiring the core. Updates within the documented API v1 contract remain backward compatible; breaking changes use a new API version alongside v1.
