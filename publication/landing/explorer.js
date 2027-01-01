// Static Layout Explorer. All route and terminal geometry comes from ULR Core.
(() => {
  "use strict";
  const core = "mrnickert_ultimate_metro::/";
  const modelRoles = {
    platform: "Side floor", islandPlatform: "Island floor",
    canopy: "Side canopy", islandCanopy: "Island canopy",
    shelter: "Side shelter", islandShelter: "Island shelter"
  };
  const tracks = [1, 2, 3, 4, 5, 6];
  const levels = [-1, 0, 1];
  const coreOrder = [0, 1, -1];
  const titles = {0:"Ground", 1:"Elevated", "-1":"Underground"};
  const shades = {0:"#79e5c4", 1:"#8fc2f8", "-1":"#d4b8ff"};
  const choices = {
    level: {
      0: "Ground<small>0 · 0 m</small>",
      1: "Elevated<small>+1 · 12 m</small>",
      "-1": "Underground<small>−1 · −18 m</small>"
    },
    tracks, platforms: {standard: "Standard", island: "Island"},
    connections: [1, 2, 3],
    operation: {through: "Through", throughTurnback: "Turnback", terminus: "Terminus"},
    length: [40, 60, 80, 100, 120]
  };

  function getProfile(s) {
    const data = window.ulrProfiles;
    const key = Object.keys(choices).map(k => s[k]).join("/");
    return Object.fromEntries(Object.entries(data.profiles[key]).map(([k, i]) => [k, data[k][i]]));
  }

  // The Core profile describes geometry. A service assignment always
  // refers to a local, one-based track, even in a stacked construction.
  const cargo = s => s.version===2 ? s.cargoTracks : [];
  function cargoSetup(layers) {
    if (!layers.some(s=>cargo(s).length)) return "";
    const mixed = layers.some(s=>cargo(s).length<s.tracks);
    return `-- Set revisionMin = 140 on the ULR Core dependency in mod.json.
-- In the construction description, set cargoTypeSet.cargoClassesIncluded = {${mixed ? '"PASSENGERS", ' : ''}"UNIVERSAL"}.
-- Supply a connected access.landings entry for every track, including cargo.
`;
  }

  function layerLua(s) {
    const profile = s.level < 0
        ? `platformWalkY = {${getProfile(s).tracks.map(track => track[1]).join(", ")}},`
        : `layout = {
      tracks = ${s.tracks}, platforms = "${s.platforms}",
      connections = ${s.connections},
    },`;
    return `  {
    level = ${s.level}, center = {${s.x}, ${s.y}}, yaw = ${s.yaw},
    operation = "${s.operation}", platformLength = ${s.length},
    ${profile}${cargo(s).length ? `\n    cargoTracks = {${cargo(s).join(", ")}},` : ""}
  },`;
  }

  function files(s, kit, layers) {
    if (s.version === 2) {
      return {"layout.lua": `-- Use as spec.layers in station.buildFixedStation(spec, capture, params).
-- Supply spec.apiVersion = 2, models and connected access separately.
${cargoSetup(layers)}local station = require "${core}station_api_v2.lua"
local layers = {
${layers.map(layerLua).join("\n")}
}

local geometry = station.describeLayout(layers)
return layers
`};
    }
    const caps = `local capabilities = {
  maxTracks = ${kit.max}, islandPlatforms = ${kit.islands},
  multipleConnections = ${kit.multiple},
}`;
    const parts = [];
    for (const role of Object.keys(modelRoles)) {
      const model = kit[role];
      if (!model) continue;
      const length = role.toLowerCase().endsWith("shelter") ? "" : ", moduleLength = 20";
      parts.push(`      ${role} = {model = "${model}"${length}},`);
    }
    return {
      "station.con.lua": `-- Keep both files together in the root of your mod's content folder.
local menu = require "${core}station_menu.lua"
${caps}

function data()
  return {
    availability = {yearFrom = 1925, yearTo = 0},
    description = {
      name = "${kit.id}", description = "Configurable Light Rail station",
      icon = "${core}ui/light_rail_station.tga", previewIcon = "",
      attributes = {cost = {60000, 648000}, maintenanceCost = {10000, 72000}},
      cargoTypeSet = {cargoClassesIncluded = {"PASSENGERS"}, cargoClassesExcluded = {},
        cargoTypesIncluded = {}, cargoTypesExcluded = {}},
    },
    menuCategory = menu.getMenuCategory(1101),
    params = menu.getConfigurableStationParams(capabilities),
    updateScript = {fileName = "${kit.mod}::/station.script@updateFn"},
    configureLayerScript = {
      fileName = "::/gui/construction/construction_desc_layers.script@configureDefaultLayerFn",
      params = {heightmapContours = true},
    },
    configureHudIconsScript = {
      fileName = "::/gui/construction/construction_desc_hud_icons.script@configureStationHudIconsFn",
      params = {cargo = false},
    },
  }
end
`,
      "station.script.lua": `local station = require "${core}station_api_v1.lua"
${caps}

function data()
  local spec = {
    apiVersion = 1, capabilities = capabilities,
    design = {apiVersion = 1, id = "${kit.id}", components = {
${parts.join("\n") || "      -- Use the standard ULR kit."}
    }},
  }
  return {updateFn = function(capture, params)
    return station.buildConfigurableStation(spec, capture, params)
  end}
end
`
    };
  }

  const fmt = n => Number(n.toFixed(3));
  const corners = (l, b, r, u, h) => [[l,b,h], [r,b,h], [r,u,h], [l,u,h]];
  function envelope(points) {
    const xs = points.map(p => p[0]), ys = points.map(p => p[1]);
    return [Math.min(...xs),Math.min(...ys),Math.max(...xs),Math.max(...ys)];
  }

  // Core uses a counterclockwise rotation about the platform midpoint.
  // Keep the layer transform separate from the independent camera rotation.
  function placement(s) {
    const d = getProfile(s);
    const radians = (s.yaw % 360)*Math.PI/180;
    const c = Math.cos(radians), t = Math.sin(radians);
    const world = (x,y) => [s.x + c*x - t*y, s.y + t*x + c*y];
    const footprint = corners(...d.bounds).map(p=>world(...p));
    return {s,d,world,footprint};
  }

  function drawing(view, layers) {
    const plan = view.view === "plan";
    const a = plan ? 0 : view.angle * Math.PI / 180;
    const c = Math.cos(a), t = Math.sin(a);
    const camera = (x,y,z) => [c*x - t*y, plan ? -y : -(t*x + c*y)*.62 - z*.785];
    const visible = layers.filter(l=>l.s.visible).sort((a,b)=>a.s.level-b.s.level);
    const extent = visible.flatMap(({d,footprint}) =>
      [Math.min(0,d.z[0]),d.z[1]].flatMap(h=>footprint.map(([x,y])=>camera(x,y,h))));
    const [left,top,right,bottom] = envelope(extent);
    const width = right-left, height = bottom-top;
    const unit = Math.max(width/780, height/315);
    const text = (x, y, msg, color = "#183948") =>
      `<text x="${fmt(x)}" y="${fmt(y)}" text-anchor="middle" dominant-baseline="central" fill="${color}" font-family="ui-monospace, monospace" font-size="${unit*14}" font-weight="600">${msg}</text>`;
    const active = visible.find(l=>l.s.level===view.level) || visible[0];
    if (plan) visible.sort((a,b)=>Number(a===active)-Number(b===active));
    let art = visible.map(layer=>{
      const focus = layer===active;
      const paint = drawLevel(layer,plan,camera,unit,text,focus,visible.length>1);
      const opacity = focus ? (plan && visible.length>1 ? .86 : 1) : .55;
      return `<g data-level="${layer.s.level}" opacity="${opacity}">${paint}</g>`;
    }).join("");
    if (plan) {
      const mid = left + width/2;
      const ruler = top-18*unit;
      art += `<path d="M${left} ${ruler}h${width} M${left} ${ruler-3*unit}v${6*unit} M${right} ${ruler-3*unit}v${6*unit}" fill="none" stroke="#698993" stroke-width="${unit}"/>`;
      art += text(mid,ruler-11*unit,`${fmt(width)} m`);
      art += `<g transform="translate(${right+29*unit} ${top+height/2}) rotate(-90)">${text(0,0,`${fmt(height)} m`)}</g>`;
      art += text(mid,top+height+20*unit,visible.length===1 ? `${active.s.length} m platform` : "Visible levels");
    }
    const box = [left-48*unit,top-46*unit,width+96*unit,height+92*unit];
    const summary = visible.map(({s,d})=>`${titles[s.level]} with ${s.tracks} tracks and ${d.platforms.length} platforms, ${d.ports.length} connection ports`+
      (cargo(s).length ? `, cargo on tracks ${cargo(s).join(", ")}` : ""));
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${box.join(" ")}" role="img" aria-label="${plan ? "Plan" : "Oblique view"} of ${summary.join(", ")}">${art}</svg>`;
  }

  function drawLevel({s,d,world},plan,camera,unit,text,focus,stacked) {
    const [x0, y0, x1, y1] = d.bounds;
    const [z, deck] = d.z;
    const half = s.length / 2;
    const project = (x, y, h = z) => camera(...world(x,y),h);
    const point = (...p) => project(...p).map(fmt).join(",");
    const poly = (arr, fill, stroke = "none", weight = .1) =>
      `<polygon points="${arr.map(p => point(...p)).join(" ")}" fill="${fill}" stroke="${stroke}" stroke-width="${weight}"/>`;
    const rect = (l, b, r, u, h, ...color) => poly(corners(l,b,r,u,h), ...color);
    const line = (p, q, color, weight) =>
      `<path d="M${point(...p)}L${point(...q)}" stroke="${color}" stroke-width="${weight}" fill="none"/>`;
    const badge = (x, y, label, fill) => {
      const [u,v] = project(x,y);
      return `<circle cx="${u}" cy="${v}" r="${unit*10}" fill="${fill}" stroke="white" stroke-width="${unit*1.6}"/>` +
        text(u,v,label,"white");
    };
    let art = "";
    if (!plan) {
      art += rect(x0+1,y0-1,x1+1,y1-1,Math.min(0,z),"#15354118");
      if (z > 0 && !stacked) {
        art += rect(x0,y0,x1,y1,0,"#b2c2c433","#b8c5c6");
        for (let x=x0+6; x<x1; x+=16) {
          for (const y of [y0+2,y1-2]) {
            art += line([x,y,0],[x,y,z],"#91a7af",1.4);
            art += line([x-.25,y,0],[x-.25,y,z],"#c8d6d7",.7);
          }
        }
      }
      const frontY = project(0,y0)[1] > project(0,y1)[1] ? y0 : y1;
      const frontX = project(x0,0)[1] > project(x1,0)[1] ? x0 : x1;
      art += poly([[x0,frontY,z-1],[x1,frontY,z-1],[x1,frontY,z],[x0,frontY,z]],"#607986");
      art += poly([[frontX,y0,z-1],[frontX,y1,z-1],[frontX,y1,z],[frontX,y0,z]],"#8199a1");
    }
    art += rect(x0,y0,x1,y1,z,stacked ? "#edf4f66b" : plan ? "#f8fbfc" : "#dfebeb","#698993",.2);
    const zones = new Set();
    for (const [start,end] of d.zones) {
      if (zones.has(start)) continue;
      zones.add(start);
      art += rect(start,y0,end,y1,z,"#f7d8a3a6");
    }
    // Project the cubic Hermite data to SVG cubic Beziers. Multiply the
    // tangent vectors by 1/3 before the affine view transformation.
    const path = [...d.approaches, ...d.center].map(([side,x,y,dx,dy,u,v,du,dv]) => {
      x += side*half;
      u += side*half;
      return `M${point(x,y)}C${point(x+dx/3,y+dy/3)} ${point(u-du/3,v-dv/3)} ${point(u,v)}`;
    }).join("");
    for (const [stroke,weight] of [["#bacbcd",2.4],["#324e5e",1.45],["#eff4f5",.87]]) {
      art += `<path d="${path}" fill="none" stroke="${stroke}" stroke-width="${weight}"/>`;
    }
    for (const [lo,hi] of d.platforms) {
      art += rect(-half,lo,half,hi,deck,stacked ? shades[s.level] : shades[0],"#076452",.22);
      if (!plan) art += poly([[-half,lo,z],[half,lo,z],[half,lo,deck],[-half,lo,deck]],"#086552");
      for (let x=-half+20; x<half; x+=20) art += line([x,lo,deck],[x,hi,deck],"#2a9e85",.13);
    }
    for (const [x,y,join,group] of d.ports) {
      art += line([x,y],[join,y],"#b76512",.38);
      if (focus) art += badge(x,y,group,"#99470c");
    }
    if (!focus) return art;
    const [ox,oy] = project(0,0);
    const crowded = d.tracks.some(([y],i) => {
      if (!i) return false;
      const [x2,y2] = project(0,y-d.tracks[i-1][0]);
      return Math.hypot(x2-ox,y2-oy)<22*unit;
    });
    d.tracks.forEach(([y,,,,,x],i) => {
      const labelX = crowded ? x + (i%2 ? 1 : -1)*16*unit : x;
      if (crowded) art += line([x,y],[labelX,y],"#112f41",2*unit);
      if (cargo(s).includes(i+1)) {
        const [u,v] = project(labelX,y);
        art += `<rect x="${u-10*unit}" y="${v-10*unit}" width="${20*unit}" height="${20*unit}" rx="${2*unit}" fill="#9d3359" stroke="white" stroke-width="${unit*1.6}"/>` +
          text(u,v,i+1,"white");
      } else art += badge(labelX,y,i+1,"#112f41");
    });
    return art;
  }

  function table(title, cols, rows) {
    return `<div class="lx-sheet"><table><caption>${title}</caption>
      <thead><tr>${cols.map(c => `<th scope="col">${c}</th>`).join("")}</tr></thead>
      <tbody>${rows.map(r => `<tr>${r.map(v => `<td>${v}</td>`).join("")}</tr>`).join("")}</tbody>
    </table></div>`;
  }

  const size = ([x0,y0,x1,y1]) => `${fmt(x1-x0)} × ${fmt(y1-y0)} m`;
  const pair = p => p.map(fmt).join(", ");
  function totals(layers) {
    const bounds = envelope(layers.flatMap(l=>l.footprint));
    const sum = fn => layers.reduce((sum,layer)=>sum+fn(layer),0);
    return {
      bounds, tracks:sum(l=>l.s.tracks), platforms:sum(l=>l.d.platforms.length),
      ports:sum(l=>l.d.ports.length),
      capacity:sum(({s})=>35*s.length/20*(s.tracks-cargo(s).length)),
      cargoCapacity:sum(({s})=>s.length*cargo(s).length)
    };
  }

  function measurements(layers, stats) {
    const [l,b,r,u] = stats.bounds;
    const waiting = [stats.capacity && `${stats.capacity} waiting places`,
      stats.cargoCapacity && `${stats.cargoCapacity} cargo units`].filter(Boolean).join(" · ");
    const summary = layers.length>1 ? `<p><strong>All levels · ${size(stats.bounds)}</strong> · ${stats.tracks} terminals · ${stats.platforms} platforms · ${stats.ports} ports · ${waiting}</p>
      <p>Station bounds in metres, including hidden levels. X ${fmt(l)} to ${fmt(r)}, Y ${fmt(b)} to ${fmt(u)}.</p>` : "";
    // Core assigns terminal numbers independently of display and export order.
    return summary+layers.map(layer=>{
      const offset = layers.filter(other=>coreOrder.indexOf(other.s.level)<coreOrder.indexOf(layer.s.level))
        .reduce((count,other)=>count+other.s.tracks,0);
      return levelData(layer,layers.length>1,offset);
    }).join("");
  }

  function levelData({s,d,world,footprint},stacked,offset) {
    const [z, floor, wire] = d.z;
    const capacity = 35 * s.length / 20;
    // Core's v1 builder uses platform start at X=0. v2 uses its midpoint.
    const shift = s.version === 1 ? s.length/2 : 0;
    const [l,b,r,u] = d.bounds;
    const fixed = s.version===2;
    const goods = cargo(s).length, passenger = s.tracks-goods;
    const waiting = [
      passenger && `${capacity} passengers per ${goods ? "passenger " : ""}terminal · ${capacity*passenger} total`,
      goods && `${s.length} cargo units per cargo terminal · ${s.length*goods} total`
    ].filter(Boolean).join(" / ");
    const station = fixed ? `
      <p>Centre (${s.x}, ${s.y}) m · Yaw ${s.yaw}° · Station bounds ${size(envelope(footprint))}.</p>
      <p>Footprint corners in station XY · ${footprint.map(p=>"("+pair(p)+")").join("  ")}</p>` : "";
    return `<div class="lx-data lx-level-data" data-level="${s.level}">
      <h3>${titles[s.level]} · ${size(d.bounds)}</h3>
      ${station}
      <p>Local metres. +X runs from start to end. X = 0 at the platform ${shift ? "start" : "midpoint"}.
      The local footprint spans X ${l+shift} to ${r+shift}, Y ${b} to ${u}. Allow extra space for architecture and access.</p>
      <p>Rail Z ${z} m &nbsp; · &nbsp; Platform Z ${floor} m &nbsp; · &nbsp; Wire Z ${wire} m</p>
      <p><strong>Waiting capacity</strong> · ${waiting}</p>
      ${table("Terminals", ["Track",...(stacked ? ["Station terminal"] : []),...(fixed ? ["Service"] : []),"Stop X","Y","Direction","Platform","Side at +X",...(fixed ? ["Walk Y","Station stop XY","Station walk XY at X = 0"] : []),"Group"],
        d.tracks.map(([y,walk,p,g,dir,x],i) =>
          [i+1, ...(stacked ? [offset+i+1] : []), ...(fixed ? [cargo(s).includes(i+1) ? "Cargo" : "Passenger"] : []),
            x+shift, y, dir===0 ? "Both" : dir>0 ? "+X" : "−X", p, walk>y ? "Left" : "Right",
            ...(fixed ? [walk,pair(world(x,y)),pair(world(0,walk))] : []), g]))}
      ${table("Platform bands", ["Platform","Min Y","Max Y","Tracks",...(fixed ? ["Station XY corners"] : [])],
        d.platforms.map(([lo,hi],i) => [i+1,lo,hi,d.tracks.flatMap((t,j) => t[2]===i+1 ? [j+1] : []).join(", "),
          ...(fixed ? [corners(-s.length/2,lo,s.length/2,hi).map(p=>"("+pair(world(...p))+")").join("  ")] : [])]))}
      ${table("Connection ports", ["Group","Side","Snap X","Snap Y","Join X","Switch reserve X",...(fixed ? ["Station snap XY","Station join XY"] : [])],
        d.ports.map(([x,y,join,g]) => {
          const zone = d.zones.find(([start,,group]) => start===join && group===g);
          return [g,x<join ? "Start" : "End",x+shift,y,join+shift,zone ? `${zone[0]+shift} to ${zone[1]+shift}` : "None",
            ...(fixed ? [pair(world(x,y)),pair(world(join,y))] : [])];
        }))}
    </div>`;
  }

  function segment(key, label, values) {
    const items = key==="level" ? levels.map(n=>[n,values[n]]) :
      Array.isArray(values) ? values.map(n => [n,n]) : Object.entries(values);
    return `<div class="lx-options" role="group" aria-label="${label}">
      ${items.map(([v,name]) => `<button type="button" data-option="${key}" data-value="${v}">${name}</button>`).join("")}
    </div>`;
  }

  function components() {
    return `<details class="lx-kit">
      <summary>Creator settings &amp; modules</summary>
      <div class="lx-fields">
        <label>Mod ID<input data-id="mod" required></label>
        <label>Design ID<input data-id="id" required></label>
        <label>Maximum tracks<select data-id="max">${tracks.map(n=>`<option>${n}</option>`).join("")}</select></label>
        <label><input type="checkbox" data-id="islands"> Island layout</label>
        <label><input type="checkbox" data-id="multiple"> Multiple connections</label>
      </div>
      <p>Use lowercase IDs with letters, digits, underscores or hyphens. Leave modules blank for Core defaults.
      Floors and canopies need 20 m modules. Standard layouts can also include shared platforms.</p>
      <div class="lx-fields lx-models">
        ${Object.entries(modelRoles).map(([k,name]) => `<label>${name}
          <input data-id="${k}" placeholder="my_mod::/${k.toLowerCase()}.mdl" spellcheck="false">
        </label>`).join("")}
      </div>
      <p class="lx-validation" role="status"></p>
    </details>`;
  }

  window.mountExplorer = function(root, version) {
    const s = {version:version || 1, level:0, tracks:4, cargoTracks:[], platforms:"standard", connections:1,
      operation:"through", length:80, view:"iso", angle:28, file:0, x:0, y:0, yaw:0, visible:true};
    // A single level can still switch placement. Adding levels creates
    // independent profiles, stored even if a layer leaves the export.
    const enabled = new Set([0]);
    const drafts = new Map();
    const profileKeys = [...Object.keys(choices), "cargoTracks", "x", "y", "yaw", "visible"];
    const snapshot = () => Object.fromEntries(profileKeys.map(k=>[k,s[k]]));
    const blank = snapshot();
    let active = 0;
    let lastSurface = blank;
    function remember() {
      if (s.version!==2) return;
      active = s.level;
      drafts.set(active,snapshot());
      if (active>=0) lastSurface = snapshot();
    }
    function included() {
      if (s.version===1) return [s];
      return levels.filter(n=>enabled.has(n)).map(n=>({...drafts.get(n),version:2}));
    }
    function edit(level) {
      if (!drafts.has(level)) {
        const profile = {...blank,level};
        if (level<0) profile.tracks=2;
        drafts.set(level,profile);
      }
      Object.assign(s,drafts.get(level));
    }
    function single(level) {
      // Retain the existing one-level placement switch and restore the
      // previous track grouping after leaving the two-track underground mode.
      enabled.clear();
      enabled.add(level);
      Object.assign(s,{level,tracks:level<0 ? 2 : lastSurface.tracks,
        cargoTracks:drafts.get(level)?.cargoTracks ?? [],
        platforms:level<0 ? "standard" : lastSurface.platforms,
        connections:level<0 ? 1 : lastSurface.connections,visible:true});
    }
    const kit = {mod:"my_light_rail_mod", id:"my_station", max:6, islands:true, multiple:true};
    const select = q => root.querySelector(q);
    const all = q => root.querySelectorAll(q);
    const field = (k,title) => `<div><div class="lx-name">${title}</div>${segment(k,title,choices[k])}</div>`;
    root.classList.add("ulr-explorer");
    root.innerHTML = `<div class="lx-head">
      ${segment("version","Station API",{1:"v1 · Modular",2:"v2 · Fixed"})}
      <p class="lx-intro"></p>
    </div>
    <div class="lx-stack">
      <div><strong>Include in station</strong><p>Keep at least one level. Edit each below.</p></div>
      ${levels.map(n=>`<label><input type="checkbox" data-layer-toggle="${n}">${titles[n]}</label>`).join("")}
    </div>
    <div class="lx-box">
      <div class="lx-sidebar">
        <div class="lx-title"></div>
        ${field("level","Placement · level and track height")}
        <div class="lx-transform">
          ${[["x","Centre X (m)"],["y","Centre Y (m)"],["yaw","Yaw (°)"]].map(([key,title])=>`<label>${title}
            <input data-transform="${key}" type="number" step="any" min="-100000" max="100000" required>
          </label>`).join("")}
          <span role="status"></span>
        </div>
        ${field("tracks","Tracks")}
        <fieldset class="lx-cargo" hidden>
          <legend class="lx-name"></legend>
          <div>${tracks.map(n=>`<label><input type="checkbox" data-cargo-track="${n}">${n}</label>`).join("")}</div>
          <small>Unchecked tracks serve passengers.</small>
        </fieldset>
        ${field("platforms","Platform arrangement")}
        ${field("connections","Connections per open end")}
        ${field("operation","Operation")}
        ${field("length","Platform length (m)")}
      </div>
      <div class="lx-board">
        <div class="lx-tools">
          ${segment("view","View",{iso:"3D view",plan:"Plan",lua:"Lua"})}
          <label class="lx-orbit">Rotate<input type="range" min="0" max="60" step="1" value="28"></label>
          <div class="lx-feedback" role="status"></div>
        </div>
        <div class="lx-visible">
          <strong>Show</strong>
          ${levels.map(n=>`<label style="--level-color:${shades[n]}"><input type="checkbox" data-visible="${n}">${titles[n]}</label>`).join("")}
          <small>Hidden levels stay in the export.</small>
        </div>
        <div class="lx-canvas"></div>
        <div class="lx-code" hidden>
          <div class="lx-actions">
            <select aria-label="Lua file"></select>
            <button type="button" data-clip>Copy</button>
            <button type="button" data-save>Download</button>
          </div>
          <pre tabindex="0"><code></code></pre>
          <p class="lx-hint"></p>
        </div>
        <div class="lx-legend">
          <span>Terminal</span><span>Platform</span><span>Port group</span><span>Switch reserve</span>
          <span class="lx-goods-key" hidden>Cargo track</span>
        </div>
        <div class="lx-stats" aria-live="polite"></div>
      </div>
    </div>
    <p class="lx-note"></p>
    ${components()}
    <details class="lx-measure"><summary>Dimensions &amp; coordinates</summary><div></div></details>
    <p class="lx-foot">Core supports levels −4 through +1. The v2 explorer includes −1, 0 and +1.
      Underground levels always use two tracks.
      The drawing shows operational geometry. Buildings, access, platform detailing and structural supports are schematic or omitted.</p>`;
    const feedback = select(".lx-feedback");
    const code = select("code");
    const file = select(".lx-actions select");
    const orbit = select(".lx-orbit input");
    const controls = all("[data-id]");
    for (const elem of controls) {
      if (elem.type === "checkbox") elem.checked = kit[elem.dataset.id];
      else elem.value = kit[elem.dataset.id] || "";
    }

    function validKit() {
      let valid = true;
      for (const elem of controls) {
        const k = elem.dataset.id;
        if (elem.tagName !== "INPUT" || elem.type === "checkbox") continue;
        const value = elem.value.trim();
        const ok = k in modelRoles
          ? !value || (/^[a-z0-9_-]*::\/[a-z0-9_./-]+\.mdl$/.test(value) && !value.split("/").includes(".."))
          : /^[a-z0-9_-]+$/.test(value);
        elem.setAttribute("aria-invalid", String(!ok));
        if (!ok) valid = false;
      }
      select(".lx-validation").textContent = valid ? "" : "Check the highlighted IDs. Models use my_mod::/path/model.mdl.";
      return valid;
    }

    function renderCode() {
      feedback.textContent = "";
      const valid = s.version===2 ? validPlacement() : validKit();
      const outputs = valid ? files(s,kit,included()) : {};
      const names = Object.keys(outputs);
      file.innerHTML = names.map(name => `<option>${name}</option>`).join("");
      if (valid) file.selectedIndex = s.file;
      file.disabled = names.length < 2;
      code.textContent = valid ? outputs[names[s.file]] : s.version===2
        ? "Correct the placement values to enable export."
        : "Correct the IDs in Creator settings & modules below to enable export.";
      select("[data-clip]").disabled = select("[data-save]").disabled = !valid;
      select(".lx-hint").textContent = s.version===1
        ? "Download each file separately. Set your mod ID and modules below. Add the Core dependency before testing both files in your mod."
        : included().some(layer=>cargo(layer).length)
        ? "Cargo requires ULR Core revision 140 or later. Connect every track landing to your entrances, including cargo tracks."
        : "This layer module needs your models, entrances and paths to every track. Connect it to your fixed station script and add the Core dependency.";
    }

    const transforms = all("[data-transform]");
    function validPlacement() {
      return Array.from(transforms).every(el=>el.validity.valid);
    }
    function render(rebind = true) {
      const modular = s.version === 1;
      const underground = !modular && s.level === -1;
      if (rebind) {
        for (const el of transforms) el.value = s[el.dataset.transform];
      }
      const invalid = !modular && !validPlacement();
      select(".lx-transform span").textContent = invalid ? "Enter numbers between −100000 and 100000. Showing the last valid position." : "";
      select(".lx-stack").hidden = select(".lx-transform").hidden = modular;
      const limit = modular ? kit.max : 6;
      s.tracks = Math.min(s.tracks,limit);
      select(".lx-cargo").hidden = modular;
      s.cargoTracks = cargo(s).filter(n=>n<=s.tracks);
      select(".lx-cargo legend").textContent = `Cargo tracks · ${titles[s.level]}`;
      for (const el of all("[data-cargo-track]")) {
        const n = Number(el.dataset.cargoTrack);
        el.parentElement.hidden = el.disabled = modular || n>s.tracks;
        el.checked = s.cargoTracks.includes(n);
        el.setAttribute("aria-label",`${titles[s.level]} track ${n} for cargo`);
      }
      const island = !underground && s.tracks>1 && (!modular || kit.islands);
      if (!island) s.platforms="standard";
      const available = choices.connections.filter(n =>
        (!modular || kit.multiple || n===1) && window.ulrProfiles.profiles[
          [s.level,s.tracks,s.platforms,n,s.operation,s.length].join("/")
        ]);
      if (!available.includes(s.connections)) s.connections = available.at(-1);
      remember();
      const layers = included().map(placement);
      const stacked = layers.length>1;
      const shown = layers.filter(l=>l.s.visible);
      const stats = totals(layers);
      for (const el of all("[data-layer-toggle]")) {
        const n = Number(el.dataset.layerToggle);
        el.checked = enabled.has(n);
        el.disabled = el.checked && !stacked;
      }
      for (const el of all("[data-visible]")) {
        const n = Number(el.dataset.visible);
        el.parentElement.hidden = !enabled.has(n);
        el.checked = drafts.get(n)?.visible ?? true;
        el.disabled = el.checked && shown.length===1;
      }
      for (const btn of all("[data-option]")) {
        const {option:k,value:v} = btn.dataset;
        btn.setAttribute("aria-pressed", String(String(s[k])===v));
        if (k==="level" && v==="-1") btn.hidden = modular;
        btn.disabled = btn.hidden || (k==="level" && stacked && !enabled.has(+v)) ||
          (k==="tracks" && (underground ? +v!==2 : +v>limit)) ||
          (k==="platforms" && v==="island" && !island) ||
          (k==="connections" && !available.includes(+v));
      }
      select(".lx-title").textContent = modular ? "Player preview" : stacked ? `Editing ${titles[s.level]}` :
        underground ? "Classic two-track profile" : "Fixed layout";
      select(".lx-intro").textContent = modular
        ? "You supply the modules. Preview what players can build, then export the kit and its limits."
        : "Combine levels, position each layout and export one Lua file. Choose the active level to edit its settings.";
      select(".lx-kit").hidden = !modular;
      const lua = s.view==="lua";
      select(".lx-code").hidden = !lua;
      select(".lx-canvas").hidden = select(".lx-legend").hidden = lua;
      select(".lx-orbit").hidden = s.view!=="iso";
      select(".lx-visible").hidden = lua || !stacked;
      if (lua) renderCode();
      else {
        feedback.textContent = "";
        select(".lx-canvas").innerHTML = drawing(s,layers);
        const focus = shown.find(l=>l.s.level===s.level) || shown[0];
        const goods = cargo(focus.s).length;
        select(".lx-goods-key").hidden = !goods;
        select(".lx-legend span:first-child").hidden = goods===focus.s.tracks;
        select(".lx-legend span:first-child").textContent = goods ? "Passenger track" : stacked ? "Track on level" : "Terminal";
        select(".lx-legend span:nth-child(4)").hidden = !shown.some(l=>l.d.zones.length);
        select(".lx-legend span:nth-child(2)").hidden = shown.length>1;
      }
      const facts = {[stacked ? "All levels" : "Footprint"]:size(stats.bounds),"Platforms":stats.platforms,
        "Ports":stats.ports,...(stacked ? {"Tracks":stats.tracks} : {"Track Z":`${layers[0].d.z[0]} m`})};
      select(".lx-stats").innerHTML = Object.entries(facts).map(([k,v])=>`<div>${k}<strong>${v}</strong></div>`).join("");
      select(".lx-note").innerHTML = (modular
        ? 'Preview choices stay with the player. Only creator settings and module IDs change the exported files. <a href="#api-v1/logical-levels">Classic v1 underground stations</a>'
        : underground
        ? "Level −1 has two tracks and two outside platforms. The exported layer uses platformWalkY to position the waiting lines."
        : "Positions are in station metres. Positive yaw rotates counterclockwise. Dimensions include every selected level.") +
        (stats.cargoCapacity ? " Cargo needs Core revision 140 or later and a connected landing on every track." : "") +
        (s.tracks===1 && s.operation==="through" ? " A single through track is one-way." : "") +
        (s.operation==="throughTurnback" ? " Turnback enables reversals on a through layout." : "") +
        ` <a href="#api-v${s.version}">Read the v${s.version} guide →</a>`;
      select(".lx-measure > div").innerHTML = measurements(layers,stats);
    }

    root.addEventListener("click", async event => {
      const btn = event.target.closest("button");
      if (!btn || btn.disabled) return;
      if (btn.hasAttribute("data-option")) {
        const {option,value} = btn.dataset;
        const n = Number(value);
        if (option==="version" && n!==s.version) {
          s.version=n;
          s.file=0;
          if (n===1) {
            Object.assign(s,s.level<0 ? {...lastSurface,level:0} : snapshot(), {x:0,y:0,yaw:0,visible:true});
          } else if (drafts.size) edit(active);
          else single(s.level);
        } else if (option==="level" && s.version===2) {
          if (enabled.size===1) single(n);
          else edit(n);
        } else s[option] = typeof s[option]==="number" ? n : value;
        render();
      } else if (btn.hasAttribute("data-save")) {
        const link = document.createElement("a");
        link.href = URL.createObjectURL(new Blob([code.textContent], {type:"text/plain;charset=utf-8"}));
        link.download = file.value;
        link.click();
        setTimeout(() => URL.revokeObjectURL(link.href),1000);
      } else if (btn.hasAttribute("data-clip")) {
        try {
          await navigator.clipboard.writeText(code.textContent);
          feedback.textContent = "Copied";
        } catch {
          const range = document.createRange();
          range.selectNodeContents(code);
          window.getSelection().removeAllRanges();
          window.getSelection().addRange(range);
          feedback.textContent = "Use Ctrl/Cmd + C";
        }
      }
    });
    for (const el of all("[data-cargo-track]")) {
      el.onchange = () => {
        s.cargoTracks = Array.from(all("[data-cargo-track]:checked"),box=>Number(box.dataset.cargoTrack));
        render(false);
      };
    }
    for (const el of all("[data-layer-toggle]")) {
      el.onchange = () => {
        const n = Number(el.dataset.layerToggle);
        if (el.checked) {
          enabled.add(n);
          edit(n);
          s.visible=true;
        } else {
          enabled.delete(n);
          if (s.level===n) edit(coreOrder.find(k=>enabled.has(k)));
          if (![...enabled].some(k=>drafts.get(k).visible)) s.visible=true;
        }
        render();
      };
    }
    for (const el of all("[data-visible]")) {
      el.onchange = () => {
        const n = Number(el.dataset.visible);
        drafts.get(n).visible=el.checked;
        if (s.level===n) s.visible=el.checked;
        render();
      };
    }
    for (const el of transforms) {
      el.oninput = () => {
        if (validPlacement()) {
          for (const field of transforms) s[field.dataset.transform]=field.valueAsNumber;
        }
        render(false);
      };
    }
    orbit.oninput = () => {
      s.angle = Number(orbit.value);
      select(".lx-canvas").innerHTML = drawing(s,included().map(placement));
    };
    file.onchange = () => {
      s.file = file.selectedIndex;
      renderCode();
    };
    for (const elem of controls) {
      elem.oninput = () => {
        kit[elem.dataset.id] = elem.type==="checkbox" ? elem.checked :
          elem.dataset.id==="max" ? Number(elem.value) : elem.value.trim();
        if (elem.type==="text") renderCode();
        else render();
      };
    }
    render();
  };
})();
