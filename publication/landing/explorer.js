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

  function files(s, kit) {
    if (s.version === 2) {
      const profile = s.level < 0
        ? `platformWalkY = {${getProfile(s).tracks.map(track => track[1]).join(", ")}},`
        : `layout = {
      tracks = ${s.tracks}, platforms = "${s.platforms}",
      connections = ${s.connections},
    },`;
      return {"layout.lua": `-- Use as spec.layers in station.buildFixedStation(spec, capture, params).
-- Supply spec.apiVersion = 2, models and connected access separately.
local station = require "${core}station_api_v2.lua"
local layers = {
  {
    level = ${s.level}, center = {0, 0}, yaw = 0,
    operation = "${s.operation}", platformLength = ${s.length},
    ${profile}
  },
}

local geometry = station.describeLayout(layers)[1]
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
  function drawing(s, d) {
    const plan = s.view === "plan";
    const a = plan ? 0 : s.angle * Math.PI / 180;
    const c = Math.cos(a), t = Math.sin(a);
    const [x0, y0, x1, y1] = d.bounds;
    const [z, deck] = d.z;
    const half = s.length / 2;
    const project = (x, y, h = z) => [c*x - t*y, plan ? -y : -(t*x + c*y)*.62 - h*.785];
    const corners = (l, b, r, u, h) => [[l,b,h], [r,b,h], [r,u,h], [l,u,h]];
    const extent = [Math.min(0,z), deck].flatMap(h => corners(x0,y0,x1,y1,h).map(p => project(...p)));
    const xs = extent.map(p => p[0]), ys = extent.map(p => p[1]);
    const left = Math.min(...xs), top = Math.min(...ys);
    const width = Math.max(...xs) - left, height = Math.max(...ys) - top;
    const unit = Math.max(width/780, height/315);
    const point = (...p) => project(...p).map(fmt).join(",");
    const poly = (arr, fill, stroke = "none", weight = .1) =>
      `<polygon points="${arr.map(p => point(...p)).join(" ")}" fill="${fill}" stroke="${stroke}" stroke-width="${weight}"/>`;
    const rect = (l, b, r, u, h, ...color) => poly(corners(l,b,r,u,h), ...color);
    const line = (p, q, color, weight) =>
      `<path d="M${point(...p)}L${point(...q)}" stroke="${color}" stroke-width="${weight}" fill="none"/>`;
    const text = (x, y, msg, color = "#183948") =>
      `<text x="${fmt(x)}" y="${fmt(y)}" text-anchor="middle" dominant-baseline="central" fill="${color}" font-family="ui-monospace, monospace" font-size="${unit*14}" font-weight="600">${msg}</text>`;
    const badge = (x, y, label, fill) => {
      const [u,v] = project(x,y);
      return `<circle cx="${u}" cy="${v}" r="${unit*10}" fill="${fill}" stroke="white" stroke-width="${unit*1.6}"/>` +
        text(u,v,label,"white");
    };
    let art = "";
    if (!plan) {
      art += rect(x0+1,y0-1,x1+1,y1-1,Math.min(0,z),"#15354118");
      if (z > 0) {
        art += rect(x0,y0,x1,y1,0,"#b2c2c433","#b8c5c6");
        for (let x=x0+6; x<x1; x+=16) {
          for (const y of [y0+2,y1-2]) {
            art += line([x,y,0],[x,y,z],"#91a7af",1.4);
            art += line([x-.25,y,0],[x-.25,y,z],"#c8d6d7",.7);
          }
        }
      }
      art += poly([[x0,y0,z-1],[x1,y0,z-1],[x1,y0,z],[x0,y0,z]],"#607986");
      art += poly([[x0,y0,z-1],[x0,y1,z-1],[x0,y1,z],[x0,y0,z]],"#8199a1");
    }
    art += rect(x0,y0,x1,y1,z,plan ? "#f8fbfc" : "#dfebeb","#698993",.2);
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
      art += rect(-half,lo,half,hi,deck,"#79e5c4","#076452",.22);
      if (!plan) art += poly([[-half,lo,z],[half,lo,z],[half,lo,deck],[-half,lo,deck]],"#086552");
      for (let x=-half+20; x<half; x+=20) art += line([x,lo,deck],[x,hi,deck],"#2a9e85",.13);
    }
    for (const [x,y,join,group] of d.ports) {
      art += line([x,y],[join,y],"#b76512",.38);
      art += badge(x,y,group,"#99470c");
    }
    const crowded = d.tracks.some(([y],i) => i &&
      Math.hypot(...project(0,y-d.tracks[i-1][0],0)) < 22*unit);
    d.tracks.forEach(([y,,,,,x],i) => {
      const labelX = crowded ? x + (i%2 ? 1 : -1)*16*unit : x;
      if (crowded) art += line([x,y],[labelX,y],"#112f41",2*unit);
      art += badge(labelX,y,i+1,"#112f41");
    });
    const mid = left + width/2;
    if (plan) {
      const ruler = top-18*unit;
      art += `<path d="M${x0} ${ruler}h${width} M${x0} ${ruler-3*unit}v${6*unit} M${x1} ${ruler-3*unit}v${6*unit}" fill="none" stroke="#698993" stroke-width="${unit}"/>`;
      art += text(mid,ruler-11*unit,`${fmt(width)} m`);
      art += `<g transform="translate(${x1+29*unit} ${top+height/2}) rotate(-90)">${text(0,0,`${fmt(height)} m`)}</g>`;
      art += text(mid,top+height+20*unit,`${s.length} m platform`);
    }
    const box = [left-48*unit,top-46*unit,width+96*unit,height+92*unit];
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${box.join(" ")}" role="img" aria-label="${plan ? "Plan" : "Oblique view"} of ${s.tracks} tracks and ${d.platforms.length} platforms, ${d.ports.length} connection ports">${art}</svg>`;
  }

  function table(title, cols, rows) {
    return `<div class="lx-sheet"><table><caption>${title}</caption>
      <thead><tr>${cols.map(c => `<th scope="col">${c}</th>`).join("")}</tr></thead>
      <tbody>${rows.map(r => `<tr>${r.map(v => `<td>${v}</td>`).join("")}</tr>`).join("")}</tbody>
    </table></div>`;
  }

  function measurements(s,d) {
    const [z, floor, wire] = d.z;
    const capacity = 35 * s.length / 20;
    // Core's v1 builder uses platform start at X=0. v2 uses its midpoint.
    const shift = s.version === 1 ? s.length/2 : 0;
    const [l,b,r,u] = d.bounds;
    return `<div class="lx-data">
      <p>Metres in local station space. +X runs from start to end, +Y points up in plan view.
      X = 0 at the platform ${shift ? "start" : "midpoint"}. The operational footprint spans
      X ${l+shift} to ${r+shift}, Y ${b} to ${u}. Allow extra space for architecture and access.</p>
      <p>Rail Z ${z} m &nbsp; · &nbsp; Platform Z ${floor} m &nbsp; · &nbsp; Wire Z ${wire} m</p>
      <p><strong>Waiting capacity</strong> · ${capacity} passengers per terminal · ${capacity * d.tracks.length} total</p>
      ${table("Terminals", ["Track","Stop X","Y","Direction","Platform","Side at +X",...(shift ? [] : ["Walk Y"]),"Group"],
        d.tracks.map(([y,walk,p,g,dir,x],i) =>
          [i+1, x+shift, y, dir===0 ? "Both" : dir>0 ? "+X" : "−X", p, walk>y ? "Left" : "Right", ...(shift ? [] : [walk]), g]))}
      ${table("Platform bands", ["Platform","Min Y","Max Y","Tracks"],
        d.platforms.map(([lo,hi],i) => [i+1,lo,hi,d.tracks.flatMap((t,j) => t[2]===i+1 ? [j+1] : []).join(", ")]))}
      ${table("Connection ports", ["Group","Side","Snap X","Snap Y","Join X","Switch reserve X"],
        d.ports.map(([x,y,join,g]) => {
          const zone = d.zones.find(([start,,group]) => start===join && group===g);
          return [g,x<join ? "Start" : "End",x+shift,y,join+shift,zone ? `${zone[0]+shift} to ${zone[1]+shift}` : "None"];
        }))}
    </div>`;
  }

  function segment(key, label, values) {
    const items = Array.isArray(values) ? values.map(n => [n,n]) : Object.entries(values);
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
    const s = {version:version || 1, level:0, tracks:4, platforms:"standard", connections:1,
      operation:"through", length:80, view:"iso", angle:28, file:0};
    const kit = {mod:"my_light_rail_mod", id:"my_station", max:6, islands:true, multiple:true};
    const select = q => root.querySelector(q);
    const all = q => root.querySelectorAll(q);
    const field = (k,title) => `<div><div class="lx-name">${title}</div>${segment(k,title,choices[k])}</div>`;
    root.classList.add("ulr-explorer");
    root.innerHTML = `<div class="lx-head">
      ${segment("version","Station API",{1:"v1 · Modular",2:"v2 · Fixed"})}
      <p class="lx-intro"></p>
    </div>
    <div class="lx-box">
      <div class="lx-sidebar">
        <div class="lx-title"></div>
        ${field("level","Placement · level and track height")}
        ${field("tracks","Tracks")}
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
        </div>
        <div class="lx-stats" aria-live="polite"></div>
      </div>
    </div>
    <p class="lx-note"></p>
    ${components()}
    <details class="lx-measure"><summary>Dimensions &amp; coordinates</summary><div></div></details>
    <p class="lx-foot">This explorer previews one level at a time. Core supports levels −4 through +1.
      Underground and multi-level stations use the original two-track profiles.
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
      const valid = s.version===2 || validKit();
      const outputs = valid ? files(s,kit) : {};
      const names = Object.keys(outputs);
      file.innerHTML = names.map(name => `<option>${name}</option>`).join("");
      if (valid) file.selectedIndex = s.file;
      file.disabled = names.length < 2;
      code.textContent = valid ? outputs[names[s.file]] : "Correct the IDs in Creator settings & modules below to enable export.";
      select("[data-clip]").disabled = select("[data-save]").disabled = !valid;
      select(".lx-hint").textContent = s.version===1
        ? "Download each file separately. Set your mod ID and modules below. Add the Core dependency before testing both files in your mod."
        : "This layer module needs your models, entrances and paths to every track. Connect it to your fixed station script and add the Core dependency.";
    }

    let surface;
    function render() {
      const modular = s.version === 1;
      const underground = !modular && s.level === -1;
      if (underground && !surface) {
        surface = {tracks:s.tracks, platforms:s.platforms, connections:s.connections};
        Object.assign(s, {tracks:2, platforms:"standard", connections:1});
      } else if (!underground && surface) {
        Object.assign(s,surface);
        surface = undefined;
        if (s.level < 0) s.level = 0;
      }
      const limit = modular ? kit.max : 6;
      s.tracks = Math.min(s.tracks,limit);
      const island = !underground && s.tracks>1 && (!modular || kit.islands);
      if (!island) s.platforms="standard";
      const available = choices.connections.filter(n =>
        (!modular || kit.multiple || n===1) && window.ulrProfiles.profiles[
          [s.level,s.tracks,s.platforms,n,s.operation,s.length].join("/")
        ]);
      if (!available.includes(s.connections)) s.connections = available.at(-1);
      const d = getProfile(s);
      for (const btn of all("[data-option]")) {
        const {option:k,value:v} = btn.dataset;
        btn.setAttribute("aria-pressed", String(String(s[k])===v));
        if (k==="level" && v==="-1") btn.hidden = modular;
        btn.disabled = btn.hidden || (k==="tracks" && (underground ? +v!==2 : +v>limit)) ||
          (k==="platforms" && v==="island" && !island) ||
          (k==="connections" && !available.includes(+v));
      }
      select(".lx-title").textContent = modular ? "Player preview" : underground ? "Classic two-track profile" : "Fixed layout";
      select(".lx-intro").textContent = modular
        ? "You supply the modules. Preview what players can build, then export the kit and its limits."
        : "Choose the exact layout for your building. Export the layer and use its coordinates to plan access.";
      select(".lx-kit").hidden = !modular;
      const lua = s.view==="lua";
      select(".lx-code").hidden = !lua;
      select(".lx-canvas").hidden = select(".lx-legend").hidden = lua;
      select(".lx-orbit").hidden = s.view!=="iso";
      if (lua) renderCode();
      else {
        feedback.textContent = "";
        select(".lx-canvas").innerHTML = drawing(s,d);
        select(".lx-legend span:last-child").hidden = !d.zones.length;
      }
      const [x0,y0,x1,y1] = d.bounds;
      const facts = {"Footprint":`${x1-x0} × ${y1-y0} m`,"Platforms":d.platforms.length,"Ports":d.ports.length,"Track Z":`${d.z[0]} m`};
      select(".lx-stats").innerHTML = Object.entries(facts).map(([k,v])=>`<div>${k}<strong>${v}</strong></div>`).join("");
      select(".lx-note").innerHTML = (modular
        ? 'Preview choices stay with the player. Only creator settings and module IDs change the exported files. <a href="#api-v1/logical-levels">Classic v1 underground stations</a>'
        : underground
        ? "Level −1 has two tracks and two outside platforms. The exported layer uses platformWalkY to position the waiting lines."
        : "The exported layer fixes these choices at the station origin with zero rotation.") +
        (s.tracks===1 && s.operation==="through" ? " A single through track is one-way." : "") +
        (s.operation==="throughTurnback" ? " Turnback enables reversals on a through layout." : "") +
        ` <a href="#api-v${s.version}">Read the v${s.version} guide →</a>`;
      select(".lx-measure > div").innerHTML = measurements(s,d);
    }

    root.addEventListener("click", async event => {
      const btn = event.target.closest("button");
      if (!btn || btn.disabled) return;
      if (btn.hasAttribute("data-option")) {
        const {option,value} = btn.dataset;
        if (option==="version") s.file=0;
        s[option] = typeof s[option]==="number" ? Number(value) : value;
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
    orbit.oninput = () => {
      s.angle = Number(orbit.value);
      select(".lx-canvas").innerHTML = drawing(s,getProfile(s));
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
