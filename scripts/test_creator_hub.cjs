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
  const code = () => page.locator(".lx-code code").textContent();
  const download = async name => {
    const pending = page.waitForEvent("download");
    await page.click("[data-save]");
    const file = await pending;
    assert.equal(file.suggestedFilename(), name);
    assert.equal(fs.readFileSync(await file.path(), "utf8"), await code());
  };
  await page.goto(url);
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
    await page.waitForFunction(route => location.hash === "#" + route &&
      document.querySelector("#primary a[aria-current]")?.hash === "#" + route.split("-")[0], route);
    await fit();
    for (const link of await page.locator("a[download]").evaluateAll(links => links.map(a => a.href))) {
      assert.ok(fs.existsSync(fileURLToPath(link)), link);
      downloads.add(link);
    }
  }
  assert.equal(downloads.size, 7);
  await option("view", "lua").click();
  const initial = await code();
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
  await option("version", 2).click();
  for (const [k,v] of Object.entries({tracks:6, connections:3, platforms:"island",
    operation:"terminus", level:1, length:120})) await option(k,v).click();
  assert.match(await code(), /level = 1.*operation = "terminus", platformLength = 120.*tracks = 6, platforms = "island".*connections = 3/s);
  await download("layout.lua");
  await page.click("[data-clip]");
  await page.waitForFunction(() => /Copied|Ctrl\/Cmd/.test(document.querySelector(".lx-feedback").textContent));
  for (const view of ["plan", "iso"]) {
    await option("view", view).click();
    assert.doesNotMatch(await page.innerHTML(".lx-canvas"), /NaN|undefined/);
    await fit();
  }
  await option("tracks", 1).click();
  assert.ok(await option("platforms", "island").isDisabled());
  assert.equal(await option("connections", 1).getAttribute("aria-pressed"), "true");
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
