# Ultimate Light Rail 2.1.2 · revision 88

The Compact, Plaza and Central Hall entrances now use two shared 64 × 64 glass textures. This resolves six Mod Hub validation errors while keeping the glass material settings unchanged. Station layouts, pedestrian routes and both Station APIs are unchanged.

Mod Hub reported zero errors and eight warnings. Five refer to texture formats in the base game, two concern the mesh size at the lowest level of detail for Plaza and Central Hall, and one flags the deprecated `line_util.filterLine` function.

## Downloads

- **Players:** `ultimate-light-rail-2.1.2.zip` — the complete main mod, including its construction UI.
- **Integrity:** `SHA256SUMS.txt` accompanies the core archive.

The [Creator Hub](https://mrnickert.github.io/ultimate-light-rail/landing/) provides both API guides, the developer kit and separate examples. Set `revisionMin=83` for v1 configurable stations and v2 layers using `layout`. The separate 2–4–4 SDK example provides a starting point for connecting platforms across three levels. Current in-game testing uses Windows/Steam. The core and third-party asset mods must remain installed while their objects are used in a save.

[API compatibility policy](https://github.com/MrNickert/ultimate-light-rail/blob/main/docs/compatibility.md)
