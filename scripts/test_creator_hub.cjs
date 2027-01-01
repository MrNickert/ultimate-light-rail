// After build_creator_hub.py, run with Node and Playwright on NODE_PATH.
// Set PLAYWRIGHT_CHANNEL=msedge to use installed Edge instead of Chromium.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const {fileURLToPath, pathToFileURL} = require("node:url");
const {chromium} = require("playwright");

const landing = path.resolve(__dirname, "../dist/creator-hub/landing");
const url = pathToFileURL(path.join(landing, "index.html")).href;

async function check(browser, width) {
  const page = await browser.newPage({viewport: {width, height: 900}});
  const errors = [];
  page.on("pageerror", e => errors.push(e.message));
  page.on("requestfailed", req => errors.push(req.url()));
  page.setDefaultTimeout(4000);
  const fit = async () => assert.equal(await page.evaluate(() => document.documentElement.scrollWidth),
    width, "Page overflows at " + width + "px on " + page.url());
  const option = (k, v) => page.locator('[data-option="' + k + '"][data-value="' + v + '"]');
  const selected = async (k, v) => assert.equal(await option(k, v).getAttribute("aria-pressed"), "true");
  const code = () => page.locator(".lx-code code").textContent();
  const download = async name => {
    const pending = page.waitForEvent("download");
    await page.click("[data-save]");
    const file = await pending;
    assert.equal(file.suggestedFilename(), name);
    assert.equal(fs.readFileSync(await file.path(), "utf8"), await code());
  };
  await page.goto(url);
  const profiles = await page.evaluate(() => Object.keys(window.ulrProfiles.profiles));
  assert.equal(profiles.length, 645);
  for (const operation of ["through", "throughTurnback", "terminus"]) {
    for (const length of [40, 60, 80, 100, 120]) {
      assert.ok(profiles.includes(`-1/2/standard/1/${operation}/${length}`));
    }
  }
  await fit();
  await page.click('[data-feature="2"]');
  await page.click('[data-photo="underground-cutaway"]');
  const images = new Set();
  for (let i = 0; i < 12; i++) {
    images.add(await page.locator("#viewer img").evaluate(async img => {
      await img.decode();
      return img.src;
    }));
    await page.keyboard.press("ArrowRight");
  }
  assert.equal(images.size, 12);
  await page.keyboard.press("Escape");
  const downloads = new Set();
  for (const route of ["start", "api", "api-v1", "api-v2", "downloads", "explorer-v1"]) {
    await page.goto(url + "#" + route);
    if (route.startsWith("api-v")) {
      const article = page.locator("main .reference article");
      await article.locator('[id="' + route + '/reference"]').waitFor();
      const source = fs.readFileSync(path.resolve(__dirname, "../docs/station-" + route + ".md"), "utf8")
        .replaceAll("\r\n", "\n");
      assert.deepEqual(await article.locator("h2, h3, h4").allTextContents(),
        [...source.matchAll(/^#+ (.+)$/gm)].map(match => match[1]));
      assert.equal(await article.locator("table").count(), source.match(/^\| ---/gm).length);
      assert.deepEqual(await article.locator("pre code").allTextContents(),
        [...source.matchAll(/^```\w+\n([\s\S]*?)^```/gm)].map(match => match[1]));
      await fit();
      const anchor = route === "api-v1" ? "logical-levels" : "fixed-layouts-with-one-to-six-tracks";
      const target = route + "/" + anchor;
      await page.click('.reference nav a[href="#' + target + '"]');
      await page.waitForFunction(id => {
        const bounds = document.getElementById(id)?.getBoundingClientRect();
        return location.hash === "#" + id && bounds?.top >= 0 && bounds.bottom <= innerHeight;
      }, target);
      if (route === "api-v1") {
        await article.locator('a[href="#docs/asset-kit-v1/configurable-station-modules"]').click();
        await page.locator('main [id="docs/asset-kit-v1/configurable-station-modules"]').waitFor();
        await fit();
        await page.goto(url + "#api-v1/reference");
        await article.locator('[id="api-v1/reference"]').waitFor();
      }
    } else {
      await page.waitForFunction(route => location.hash === "#" + route &&
        document.querySelector("#primary a[aria-current]")?.hash === "#" + route.split("-")[0], route);
    }
    await fit();
    assert.doesNotMatch(await page.innerText("main"), /options are in preview|will be confirmed at release|\bundefined\b/i);
    for (const link of await page.locator("a[download]").evaluateAll(links => links.map(a => a.href))) {
      assert.ok(fs.existsSync(fileURLToPath(link)), link);
      downloads.add(link);
    }
  }
  const expected = ["developer-kit", "modular-tracks", "fixed-tracks", "developer-kit-1.3.0", "contract-example-1.3.0"]
    .map(name => "ultimate-light-rail-" + name + ".zip");
  assert.deepEqual([...downloads].filter(link => link.endsWith(".zip")).map(link => path.basename(link)).sort(),
    expected.sort());
  for (const version of [1, 2]) {
    assert.ok([...downloads].some(link => link.endsWith("/station-api-v" + version + ".md")));
  }
  assert.ok(await option("level", -1).isHidden());
  assert.match(await option("level", 0).innerText(), /0 · 0 m/);
  assert.match(await option("level", 1).innerText(), /\+1 · 12 m/);
  await option("view", "lua").click();
  const initial = await code();
  await option("level", 1).click();
  await selected("level", 1);
  await option("tracks", 6).click();
  await option("connections", 3).click();
  await option("platforms", "island").click();
  assert.equal(await code(), initial);
  await page.click(".lx-kit summary");
  await page.selectOption('[data-id="max"]', "4");
  await page.uncheck('[data-id="islands"]');
  await page.uncheck('[data-id="multiple"]');
  assert.ok(await option("tracks", 5).isDisabled());
  assert.ok(await option("platforms", "island").isDisabled());
  assert.ok(await option("connections", 2).isDisabled());
  assert.match(await code(), /maxTracks = 4, islandPlatforms = false,\s+multipleConnections = false/);
  await download("station.con.lua");
  await page.selectOption(".lx-actions select", "station.script.lua");
  await page.fill('[data-id="platform"]', "bad");
  assert.ok(await page.isDisabled("[data-save]"));
  await page.fill('[data-id="platform"]', "qa_mod::/floor.mdl");
  assert.match(await code(), /qa_mod::\/floor.mdl/);
  await download("station.script.lua");
  await page.click(".lx-measure summary");
  await fit();
  const cargo = n => page.locator('[data-cargo-track="' + n + '"]');
  assert.ok(await page.locator(".lx-cargo").isHidden());
  assert.doesNotMatch(await code(), /cargoTracks/);
  await option("version", 2).click();
  for (const [k,v] of Object.entries({tracks:6, connections:3, platforms:"island",
    operation:"terminus", level:1, length:120})) await option(k,v).click();
  assert.match(await code(), /level = 1.*operation = "terminus", platformLength = 120.*tracks = 6, platforms = "island".*connections = 3/s);
  await download("layout.lua");
  await page.click("[data-clip]");
  await page.waitForFunction(() => /Copied|Ctrl\/Cmd/.test(document.querySelector(".lx-feedback").textContent));
  assert.match(await option("level", -1).innerText(), /−1 · −18 m/);
  for (const level of [0, 1]) {
    await option("level", -1).click();
    await selected("tracks", 2);
    await selected("platforms", "standard");
    await selected("connections", 1);
    for (const n of [1, 3, 4, 5, 6]) assert.ok(await option("tracks", n).isDisabled());
    assert.ok(await option("platforms", "island").isDisabled());
    assert.ok(await option("connections", 2).isDisabled());
    assert.match(await code(), /level = -1.*platformWalkY = \{-6\.5, 6\.5\}/s);
    assert.doesNotMatch(await code(), /\blayout\s*=/);
    assert.match(await page.innerText(".lx-measure"), /Rail Z -18 m/);
    await download("layout.lua");
    await fit();
    await option("level", level).click();
    await selected("level", level);
    assert.match(await code(), /tracks = 6, platforms = "island".*connections = 3/s);
    assert.doesNotMatch(await code(), /platformWalkY/);
  }
  for (const view of ["plan", "iso"]) {
    await option("view", view).click();
    assert.doesNotMatch(await page.innerHTML(".lx-canvas"), /NaN|undefined/);
    await fit();
  }
  const layer = n => page.locator('[data-layer-toggle="' + n + '"]');
  const visible = n => page.locator('[data-visible="' + n + '"]');
  const transform = k => page.locator('[data-transform="' + k + '"]');
  const drawn = () => page.locator(".lx-canvas svg g[data-level]").count();
  await option("tracks", 4).click();
  await transform("yaw").fill("90");
  await transform("x").fill("10");
  await transform("y").fill("-7");
  await layer(0).check();
  await selected("level", 0);
  await option("tracks", 4).click();
  await option("connections", 2).click();
  await option("platforms", "standard").click();
  await option("operation", "through").click();
  await option("length", 80).click();
  await layer(-1).check();
  await selected("level", -1);
  await option("length", 60).click();
  await option("operation", "throughTurnback").click();
  await option("level", 1).click();
  await selected("operation", "terminus");
  await selected("length", 120);
  assert.equal(await transform("yaw").inputValue(), "90");
  assert.equal(await drawn(), 3);
  assert.equal(await page.locator(".lx-level-data").count(), 3);
  // The interface and Lua list levels bottom-up. Core numbers terminals in
  // Ground, Elevated, Underground order regardless of the input order.
  const displayOrder = ["-1", "0", "1"];
  for (const [selector, attribute] of [
    ["[data-layer-toggle]", "data-layer-toggle"],
    ['[data-option="level"]', "data-value"],
    ["[data-visible]", "data-visible"],
    [".lx-level-data", "data-level"],
  ]) {
    const values = await page.locator(selector + ":visible").evaluateAll(
      (elements, name) => elements.map(el => el.getAttribute(name)), attribute);
    assert.deepEqual(values, displayOrder, selector);
  }
  assert.match(await page.innerText(".lx-measure"), /10 terminals.*1610 waiting places/);
  assert.equal(await page.locator(".lx-legend span").first().innerText(), "Track on level");
  for (const [level, numbers] of [[0, [1,2,3,4]], [1, [5,6,7,8]], [-1, [9,10]]]) {
    const table = page.locator('.lx-level-data[data-level="' + level + '"] table').first();
    const headings = await table.locator("th").allTextContents();
    const rows = await table.locator("tbody tr").evaluateAll(rows =>
      rows.map(row => Array.from(row.cells, cell => cell.textContent)));
    const column = name => rows.map(row => row[headings.indexOf(name)]);
    assert.deepEqual(column("Track"), numbers.map((_, i) => String(i + 1)));
    assert.deepEqual(column("Station terminal"), numbers.map(String));
    // Four island tracks have local Y = -10.5, -2.5, 2.5, 10.5.
    if (level === 1) assert.equal(column("Station stop XY")[0], "20.5, -7");
  }
  await fit();
  if (width === 1440) {
    await page.locator(".lx-box").screenshot({path: path.resolve(landing, "../../creator-hub-combined.png")});
  }
  const stats = await page.innerText(".lx-stats");
  await visible(1).uncheck();
  await visible(0).uncheck();
  assert.ok(await visible(-1).isDisabled());
  await option("view", "plan").click();
  assert.equal(await drawn(), 1);
  assert.equal(await page.innerText(".lx-stats"), stats);
  await option("view", "lua").click();
  const stacked = await code();
  assert.match(stacked, /level = 0, center = \{0, 0\}, yaw = 0,\s+operation = "through", platformLength = 80,\s+layout = \{\s+tracks = 4, platforms = "standard"/);
  assert.match(stacked, /level = 1, center = \{10, -7\}, yaw = 90,\s+operation = "terminus", platformLength = 120,\s+layout = \{\s+tracks = 4, platforms = "island"/);
  assert.match(stacked, /level = -1,.*operation = "throughTurnback", platformLength = 60,\s+platformWalkY = \{-6\.5, 6\.5\}/s);
  assert.deepEqual(stacked.match(/level = -?\d/g), displayOrder.map(level => "level = " + level));
  await download("layout.lua");
  assert.doesNotMatch(stacked, /cargoTracks|UNIVERSAL/);
  await cargo(4).check();
  await cargo(2).check();
  await option("level", -1).click();
  assert.ok(await cargo(3).isDisabled());
  await cargo(1).check();
  const freight = await code();
  assert.match(freight, /revisionMin = 140/);
  assert.match(freight, /"PASSENGERS", "UNIVERSAL"/);
  assert.match(freight, /level = -1,[^]*?cargoTracks = \{1\}/);
  assert.match(freight, /level = 1,[^]*?cargoTracks = \{2, 4\}/);
  assert.equal(freight.match(/cargoTracks =/g).length, 2);
  assert.match(await page.innerText(".lx-measure"), /1085 waiting places.*300 cargo units/);
  const service = page.locator('.lx-level-data[data-level="1"] table').first();
  const index = (await service.locator("th").allTextContents()).indexOf("Service");
  assert.deepEqual(await service.locator("tbody tr").evaluateAll((rows, i) =>
    rows.map(row => row.cells[i].textContent), index), ["Passenger", "Cargo", "Passenger", "Cargo"]);
  await download("layout.lua");
  await fit();
  await cargo(1).uncheck();
  await option("level", 1).click();
  assert.ok(await cargo(4).isChecked());
  await cargo(4).uncheck();
  await cargo(2).uncheck();
  assert.equal(await code(), stacked);
  await transform("x").fill("100001");
  assert.ok(await page.isDisabled("[data-save]"));
  await transform("x").fill("10");
  assert.equal(await code(), stacked);
  await layer(-1).uncheck();
  assert.doesNotMatch(await code(), /platformWalkY/);
  await layer(0).uncheck();
  assert.ok(await layer(1).isDisabled());
  await option("view", "iso").click();
  assert.equal(await drawn(), 1);
  await cargo(4).check();
  await cargo(1).check();
  await option("tracks", 1).click();
  assert.ok(await cargo(4).isDisabled());
  await option("view", "lua").click();
  assert.match(await code(), /cargoTracks = \{1\}/);
  assert.match(await code(), /cargoClassesIncluded = \{"UNIVERSAL"\}/);
  await option("tracks", 4).click();
  assert.ok(!await cargo(4).isChecked());
  await option("tracks", 1).click();
  await option("view", "iso").click();
  assert.ok(await option("platforms", "island").isDisabled());
  assert.equal(await option("connections", 1).getAttribute("aria-pressed"), "true");
  await option("level", -1).click();
  assert.match(await page.locator(".lx-canvas svg").getAttribute("aria-label"), /2 tracks and 2 platforms/);
  await option("version", 1).click();
  await selected("level", 0);
  assert.ok(await option("level", -1).isHidden());
  assert.ok(await option("tracks", 4).isEnabled());
  assert.ok(await option("tracks", 5).isDisabled());
  assert.ok(await page.locator(".lx-cargo").isHidden());
  await option("view", "lua").click();
  assert.doesNotMatch(await code(), /cargoTracks|UNIVERSAL/);
  await page.close();
  assert.deepEqual(errors, []);
  console.log("Creator Hub passed at " + width + "px");
}

(async () => {
  const browser = await chromium.launch({channel: process.env.PLAYWRIGHT_CHANNEL});
  try {
    for (const width of [1440, 360]) await check(browser, width);
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
