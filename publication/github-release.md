# Ultimate Light Rail 2.5.0 · revision 140

Station API v2 now supports passenger, freight and mixed stations. Creators can select freight tracks independently on each level. Every other track continues to serve passengers.

Set `revisionMin=140` when using `layers[].cargoTracks`. Track numbers start at 1 on each level. Omit the field for existing passenger layouts. Station API v1 is unchanged.

The parallel track builder can identify double approaches on fixed v2 stations through a dedicated Core template. The approach keeps the native tram profile.

## Downloads

- `ultimate-light-rail-2.5.0.zip` contains the complete main mod and its construction UI.
- `SHA256SUMS.txt` provides the checksum for the core archive.

The [Creator Hub](https://mrnickert.github.io/ultimate-light-rail/landing/) provides both API guides, the developer kit and separate examples. Configurable v1 stations and v2 layers using `layout` without `cargoTracks` still require revision 83. The separate 2–4–4 SDK example provides a starting point for connecting platforms across three levels. Current in-game testing uses Windows/Steam. The core and third-party asset mods must remain installed while their objects are used in a save.

[API compatibility policy](https://github.com/MrNickert/ultimate-light-rail/blob/main/docs/compatibility.md)
