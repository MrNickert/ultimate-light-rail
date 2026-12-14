(() => {
  "use strict";
  const hub = window.HUB;
  const main = document.querySelector("main");
  const viewer = document.querySelector("#viewer");
  const menu = document.querySelector("#menu");
  const mod = "https://mod.io/g/transportfever3/m/ultimate-light-rail";
  const files = ["developer-kit", "modular-tracks", "fixed-tracks", "contract-example-1.3.0"];
  const download = i => "../downloads/ultimate-light-rail-" + files[i] + ".zip";
  const imageURL = name => "../media/hub/" + name + (name === "underground-cutaway" ? ".svg" : ".png");
  const network = ["ground", "elevated", "underground-lines", "hero", "track", "tools", "management"];
  const stations = ["arcspan", "skyfold"];
  const gallery = [...stations, ...network, "underground-settings", "entrance", "underground-cutaway"];
  const images = Object.fromEntries(gallery.map((key, index) => [key, [
    ...hub.showcase, ...hub.network,
    {title: "Underground settings", alt: "The settings panel shows two 80 m levels, rotated 90 degrees apart."},
    {title: "Station entrance", alt: "Passengers approach the stairs of a landscaped underground entrance."},
    hub.cutaway,
  ][index]]));
  const tag = title => `<div class="tag">${title}</div>`;
  const link = (url, text) => `<a class="action" href="${url}">${text} <span aria-hidden="true">→</span></a>`;
  const release = () => `<aside class="notice">${hub.release}</aside>`;
  const photo = name => `<button class="photo ${name}" data-photo="${name}" aria-label="Enlarge ${images[name].title}">
    <img loading="lazy" src="${imageURL(name)}" alt="${images[name].alt}"><span aria-hidden="true">⤢</span></button>`;
  const apiLabel = i => `<div class="label">Station API v${i + 1} <span>/</span> ${i ? "Fixed" : "Modular"}</div>`;
  const paths = () => `<div class="pair paths">${hub.paths.map((path, i) => `
    <a class="panel" href="#api-v${i + 1}">${apiLabel(i)}<h3>${path.title}</h3>
      <p>${path.body}</p><strong>Explore API v${i + 1} <span>→</span></strong>
    </a>`).join("")}</div>`;
  const steps = items => `<ol class="steps">${items.map(step => `<li><h3>${step.title}</h3><p>${step.body}</p></li>`).join("")}</ol>`;
  const heading = (section, title, body = "") => `<div class="page-heading">${tag(section)}<h1>${title}</h1>${body ? `<p>${body}</p>` : ""}</div>`;
  const showcase = () => `<section class="block wrap" id="showcase">${tag("Creator showcase")}<h2>Stations in service</h2>
    <div class="pair">${hub.showcase.map((station, i) => `<article>${photo(stations[i])}
      <h3>${station.title}</h3><p>${station.body}</p></article>`).join("")}</div></section>`;
  const faq = () => `<section class="block wrap" id="faq">${tag("FAQ")}<h2>Common questions</h2>
    ${hub.faq.map(q => `<details><summary>${q.title}</summary><p>${q.body}</p></details>`).join("")}</section>`;

  function home() {
    return `<section class="hero"><div class="wrap">${tag("Ultimate Light Rail / Transport Fever 3")}
      <h1>${hub.hero.title.replace("your own ", "your own<br>")}</h1>
      <p>${hub.hero.body}</p>
      <div class="actions">${link("#start", "Start creating")}<a class="secondary" href="${mod}">Play on mod.io ↗</a></div>
    </div></section>
    <section class="block wrap" id="makers">${tag("Choose your API")}<h2>Who decides the layout?</h2>${paths()}
      <div class="explore-banner">
        <svg viewBox="0 0 240 80" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2">
          <path d="M0 26H240M0 54H240M10 26C35 26 40 6 68 6H185C216 6 215 26 240 26M10 54C35 54 40 74 68 74H185C216 74 215 54 240 54"/>
          <path d="M54 26L84 54M54 54L84 26"/>
          <path d="M81 16H178M100 40H178M81 64H178" stroke="white" stroke-width="8" stroke-linecap="round"/>
        </svg>
        <h3>Layout Explorer</h3>${link("#explorer", "Plan a station")}
      </div>
    </section>
    ${showcase()}
    <section class="dark" id="network"><div class="block wrap">${tag("In the game")}<h2>Explore the network</h2>
      <div class="switches" role="group" aria-label="Network features">${hub.network.map((item, i) =>
        `<button data-feature="${i}">${item.title}</button>`).join("")}</div>
      <div id="feature" aria-live="polite"></div></div></section>
    ${faq()}`;
  }

  function feature(i) {
    document.querySelectorAll("[data-feature]").forEach((button, j) => button.setAttribute("aria-pressed", i === j));
    const {title, body} = hub.network[i];
    document.getElementById("feature").innerHTML = `<div class="feature">${photo(network[i])}
      <div><h3>${title}</h3><p>${body}</p><a href="${mod}">Play on mod.io ↗</a></div></div>` +
      (i === 2 ? `<div class="underground">${["underground-cutaway", "underground-settings", "entrance"].map(key =>
        `<div>${photo(key)}<h4>${images[key].title}</h4></div>`).join("")}</div><p>${hub.cutaway.body}</p>` : "");
  }

  function guide(i) {
    const api = hub.api[i];
    const version = "v" + (i + 1);
    const inline = document.getElementById("doc-api-" + version);
    return `<div class="wrap block">
      <nav class="switches" aria-label="API version">${hub.api.map((a, j) =>
        `<a href="#api-v${j + 1}" ${j === i ? 'aria-current="page"' : ""}>v${j + 1} · ${a.title}</a>`).join("")}</nav>
      ${heading("Station API " + version, api.title, api.body)}${release()}
      <div class="guide">${steps(api.steps)}
        <aside>${photo(stations[i])}
          ${link("#explorer-" + version, "Open " + version + " explorer")}
          <a download href="${download(i + 1)}">Download example ↓</a>
          ${inline ? `<a href="#api-${version}/reference">Read full reference ↓</a>` : ""}
          <a href="https://github.com/MrNickert/ultimate-light-rail/blob/main/docs/station-api-${version}.md">View on GitHub ↗</a>
          <a href="../docs/station-api-${version}.md" download>Download reference (.md) ↓</a>
          <a href="#downloads">All downloads →</a>
        </aside>
      </div>
      ${inline ? inline.innerHTML : ""}
    </div>`;
  }

  function downloads() {
    return `<section class="wrap block">${heading("Resources", "Downloads")}${release()}
      <div class="pair">${hub.downloads.map((item, i) => `
        <article class="panel"><div class="label">${["Station API v1 + v2", "Station API v1", "Station API v2", "Classic · v1"][i]}</div>
          <h3>${item.title}</h3><p>${item.body}</p>
          <a href="${download(i)}" download aria-label="Download ${item.title} ZIP">Download ZIP ↓</a></article>`).join("")}
      </div>
      <div class="actions"><a href="${mod}">Get Ultimate Light Rail on mod.io ↗</a>
        <a href="../downloads/ultimate-light-rail-developer-kit-1.3.0.zip" download>Legacy developer kit 1.3.0 ↓</a></div>
    </section>`;
  }

  function show(name) {
    viewer.querySelector("img").src = imageURL(name);
    viewer.querySelector("img").alt = images[name].alt;
    viewer.querySelector("#caption").textContent = images[name].title;
    viewer.dataset.current = name;
    if (!viewer.open) viewer.showModal();
  }
  function advance(step) {
    show(gallery[(gallery.indexOf(viewer.dataset.current) + step + gallery.length) % gallery.length]);
  }
  function toggleMenu(open) {
    menu.setAttribute("aria-expanded", open);
    document.querySelector("#primary").classList.toggle("open", open);
  }
  document.addEventListener("click", event => {
    const target = event.target.closest("a, button");
    if (event.target === viewer || target?.id === "close") viewer.close();
    if (target?.dataset.photo) show(target.dataset.photo);
    if (target?.dataset.step) advance(Number(target.dataset.step));
    if (target?.dataset.feature) feature(Number(target.dataset.feature));
    toggleMenu(target === menu && menu.getAttribute("aria-expanded") !== "true");
    if (target?.getAttribute("href") === "#main") {
      event.preventDefault();
      main.focus();
    }
  });
  document.addEventListener("keydown", event => {
    if (viewer.open && ["ArrowRight", "ArrowLeft"].includes(event.key)) advance(event.key === "ArrowRight" ? 1 : -1);
    if (event.key === "Escape" && menu.getAttribute("aria-expanded") === "true") {
      toggleMenu(false);
      menu.focus();
    }
  });

  function navigate() {
    const fragment = location.hash.slice(1);
    const hash = fragment.split("/")[0];
    const extraDoc = hash === "docs" && document.getElementById("doc-" + fragment.split("/").slice(0, 2).join("/"));
    const version = hash.endsWith("-v1") ? 1 : hash.endsWith("-v2") ? 2 : undefined;
    // Older links to the module grid now open the configurable layout view.
    const grid = ["modules", "grid-caption"].includes(hash);
    const route = grid ? "explorer" : hash.replace(/-v[12]$/, "");
    const pages = {
      start: () => `<div class="wrap block">${heading("Get started", "Your first station")}${release()}
        <div class="guide">${steps(hub.start)}<aside>${photo("ground")}${link("#explorer", "Open Layout Explorer")}
          <a href="#downloads">Get the developer kit ↓</a><a href="#api">Compare Station APIs →</a></aside></div></div>`,
      api: () => version ? guide(version - 1) : `<div class="wrap block">${heading("API reference", "Who decides the layout?")}${release()}${paths()}</div>`,
      docs: () => extraDoc ? `<div class="wrap block">
        <nav class="switches" aria-label="Station API guides"><a href="#api-v1">Station API v1</a><a href="#api-v2">Station API v2</a></nav>
        ${extraDoc.innerHTML}</div>` : home(),
      explorer: () => `<div class="wrap workspace">${heading("Station design", "Layout Explorer")}<section id="explorer"></section></div>`,
      downloads
    };
    if (viewer.open) viewer.close();
    main.innerHTML = Object.hasOwn(pages, route) ? pages[route]() : home();
    if (route === "explorer") window.mountExplorer(document.querySelector("#explorer"), grid ? 1 : version);
    const legacyFeatures = new Map([["stations", 0], ["interchange", 2], ["line-filter", 6]]);
    if (document.querySelector("#feature")) feature(legacyFeatures.get(hash) ?? 0);
    if (hash === "compatibility") document.querySelector("#faq details").open = true;
    document.title = main.querySelector("h1").innerText.replace(/\s+/g, " ") + " · ULR Creator Hub";
    document.querySelectorAll("#primary a").forEach(a => {
      if (a.hash && a.hash === "#" + (extraDoc ? "api" : route)) a.setAttribute("aria-current", "page");
      else a.removeAttribute("aria-current");
    });
    const section = legacyFeatures.has(hash) ? "network" : hash === "compatibility" ? "faq" : hash;
    main.focus({preventScroll: true});
    const target = document.getElementById(fragment);
    if (target?.matches(".reference article [id]")) {
      target.focus({preventScroll: true});
      target.scrollIntoView();
      const current = [...main.querySelectorAll(".reference nav a")].find(a => a.hash === location.hash);
      current?.setAttribute("aria-current", "location");
    } else if (["network", "showcase", "makers", "faq"].includes(section) && document.getElementById(section)) {
      document.getElementById(section).scrollIntoView();
    } else window.scrollTo(0, 0);
  }
  window.addEventListener("hashchange", navigate);
  navigate();
})();
