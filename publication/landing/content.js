window.HUB = {
  hero: {
    title: "Design your own station.",
    body: "Build a modular platform kit or a complete interchange for Transport Fever 3, with Ultimate Light Rail handling tracks, stops and passenger connections."
  },
  paths: [
    { title: "The player", body: "You design the modules. Players choose the track count, platform arrangement and length when they build." },
    { title: "The creator", body: "You choose a Core layout and design the whole station around it. Players place and rotate the finished building." }
  ],
  showcase: [
    { title: "Arcspan", body: "Curved glass roofs repeat along the platforms. Each section follows the same rhythm, so the canopy grows with the station.", alt: "A blue and yellow tram between two platforms with curved glass canopies in an open field." },
    { title: "Skyfold", body: "A single roof spans two crossing lines. Stairs link the elevated platforms to the concourse and the tracks at ground level.", alt: "Trams pass on two levels beneath Skyfold’s broad glass roof, with connecting stairs visible through the walls." }
  ],
  network: [
    { title: "Ground", body: "Fan out from a double track into a busy terminus. Core fits the approach switches to the platform layout.", alt: "Three trams at a ground-level terminus with a fan of switches in the foreground." },
    { title: "Elevated", body: "Take the line above street traffic. Elevated platforms sit 12 m above ground, with space below for roads and pedestrian access.", alt: "A tram approaches a raised station between high-rise buildings above a road junction." },
    { title: "Underground", body: "Stack up to four two-track levels at 18 m intervals. The built-in Underground Interchange offers Compact, Plaza and Central Hall entrances.", alt: "Two underground lines cross at different depths beneath a shared station entrance." },
    { title: "Interchange", body: "Connect lines at different heights in one station. Passengers can change platforms without leaving the station.", alt: "An elevated line crosses a ground-level line at Skyfold on the edge of the city." },
    { title: "Light Rail Track", body: "In Single or Double, start at each open Tram Track end and join on Light Rail Track. Finishing on Tram Track may miss the snap.", alt: "A tram follows a fenced double track past a green signal on a curve outside the city." },
    { title: "Light Rail Tools", body: "Add or remove fences, place railway signals and find compatible signals from other mods in the same menu.", alt: "The Light Rail Tools menu shows a fence, a railway signal and additional signal designs." },
    { title: "Management", body: "Filter lines by the ULR stations they serve. Assigned vehicles follow their line, so ordinary tram services stay separate.", alt: "The Light Rail filter is selected in the Lines overview beneath two highlighted routes at Skyfold." }
  ],
  cutaway: {
    title: "Two levels below the street",
    body: "The first pair of tracks sits 18 m below ground. Rotate the next pair by 90° at a depth of 36 m to create a crossing beneath the same entrance.",
    alt: "Cutaway of a street entrance above two perpendicular underground platforms at depths of 18 m and 36 m."
  },
  start: [
    { title: "Choose who sets the layout", body: "Pick v1 for reusable modules or v2 for a fixed building. In v2, you can combine different track layouts in one building." },
    { title: "Plan the platforms", body: "Try a layout in the explorer. Check the waiting and loading areas and leave room for switches beyond the platforms." },
    { title: "Start from an example", body: "Copy the matching source files into your mod, give the construction a unique ID and declare Ultimate Light Rail as a required dependency." },
    { title: "Test a working line", body: "Connect the station to a street and the track network. Check boarding or freight transfers, then reload the save and check the stops again." }
  ],
  api: [
    {
      title: "Modular stations",
      body: "Supply a family of parts. Core assembles the station, adds supports and connects passengers to each stop.",
      steps: [
        { title: "Build a platform section", body: "Start with a 20 m section. Check the edges and roof joints with two copies placed end to end." },
        { title: "Plan for shared platforms", body: "Supply island modules where the design differs on each side. Check that shelters leave both boarding edges clear." },
        { title: "Expose player choices", body: "Use getConfigurableStationParams() in the construction description. Keep the generated edit flags so players can reconfigure eligible stations after placement." },
        { title: "Generate the station", body: "Call buildConfigurableStation() with the same capabilities as the menu. Test the shortest and longest layouts your kit supports." }
      ]
    },
    {
      title: "Fixed stations",
      body: "Choose a Core layout for each level. Fit your building to the track centres, platform edges and connection points.",
      steps: [
        { title: "Combine levels", body: "Select −1, 0 or +1 together or separately. Adjust each level’s position, rotation, operation and length. Set track counts on Ground and Elevated. Choose freight tracks separately on each level." },
        { title: "Measure before modelling", body: "Check the combined plan and 3D view. Copy the Lua layers into describeLayout() to locate platforms, walking lines and switches." },
        { title: "Connect the building", body: "Supply the models, entrances and passenger paths. Connect every track landing to the entrance, including freight tracks." },
        { title: "Keep the layout fixed", body: "Pass the same layers to buildFixedStation(). Leave the construction parameters empty and give each design its own construction ID." }
      ]
    }
  ],
  downloads: [
    { title: "Developer kit", body: "Both Station API guides, compatibility notes, examples and reference model declarations for the platform and canopy." },
    { title: "Modular tracks", body: "A v1 construction description and update script with setup notes for a player-configurable station." },
    { title: "Fixed tracks", body: "Start with a four-track terminus or see how a 2–4–4 interchange connects ten stops to one street entrance." },
    { title: "Classic station", body: "An example add-on using the original two-track v1 contract. Inspect how a separate mod registers its station with Core." }
  ],
  release: "Use revisionMin = 83 for ULR 2.0 configurable v1 stations and v2 layers with layout. Use revisionMin = 140 for v2 cargoTracks. Existing profiles keep their earlier requirements.",
  faq: [
    { title: "Do existing stations need an update?", body: "Existing v1 and v2 designs can keep their current contracts. Use a new construction ID for the new layout options, even when starting with two tracks." },
    { title: "Can I build a cargo station with the Station APIs?", body: "Yes. In the v2 explorer, choose freight tracks on each level. The Lua export uses cargoTracks and requires Core revision 140. Select all tracks for freight or leave some for passengers. Track numbers restart at 1 on each level. API v1 serves passengers." },
    { title: "Where can I use one to six tracks?", body: "In v1, choose a single Ground or Elevated level. In v2, choose the track count independently on both levels in the same station. Underground levels keep two tracks each." },
    { title: "Can I plan an underground station?", body: "The v2 explorer shows level −1 with two tracks. Supply platformWalkY and omit layout. The full API supports levels −4 through +1. In v1, use buildStation() or buildInterchange() for underground designs." },
    { title: "Can I draw a custom track plan in v2?", body: "Choose one of the Core layouts. You control the building and passenger paths. Core determines rail spacing, switches and terminal positions." },
    { title: "What makes a line appear under Light Rail?", body: "It must serve a built-in or API-registered ULR station. A line that only uses Light Rail Track between ordinary stations stays in its native category." }
  ]
};
