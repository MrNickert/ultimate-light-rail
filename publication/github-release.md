# Ultimate Light Rail 2.1.3 · revision 89

Plaza and Central Hall now use simpler models when viewed from a distance. The close-up models are unchanged. Light Rail filtering uses the native `filterLineCarriers` function and no longer calls the deprecated `line_util.filterLine` function.

The owner confirmed the Light Rail and Tram filters and the entrance model transitions in TF3 on revision 89. Mod Hub reported zero errors and five warnings, all related to base-game texture references.

## Downloads

- **Players:** `ultimate-light-rail-2.1.3.zip` — the complete main mod, including its construction UI.
- **Integrity:** `SHA256SUMS.txt` accompanies the core archive.

The [Creator Hub](https://mrnickert.github.io/ultimate-light-rail/landing/) provides both API guides, the developer kit and separate examples. Set `revisionMin=83` for v1 configurable stations and v2 layers using `layout`. The separate 2–4–4 SDK example provides a starting point for connecting platforms across three levels. Current in-game testing uses Windows/Steam. The core and third-party asset mods must remain installed while their objects are used in a save.

[API compatibility policy](https://github.com/MrNickert/ultimate-light-rail/blob/main/docs/compatibility.md)
