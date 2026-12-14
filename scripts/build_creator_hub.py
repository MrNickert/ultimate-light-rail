"""Assemble the static Pages artifact and source-only downloads without changing release ZIPs."""
from pathlib import Path
from html import escape
import re
from shutil import copy2
from subprocess import run
from tempfile import TemporaryDirectory
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "dist/creator-hub-tools"))
from markdown_it import MarkdownIt

OUT = ROOT / "dist/creator-hub"
LANDING = """index.html styles.css hub.js content.js explorer.css explorer.js profiles.js
api-components.html api-contract.html boards.css""".split()
MEDIA = """cover api-overview gameplay-elevated-daylight gameplay-fenced-crossing
gameplay-station-settings gameplay-interchange-settings gameplay-component-kit""".split()
SHOTS = """hero ground elevated underground-lines underground-settings entrance
skyfold arcspan track tools management""".split()
DOCS = [f"docs/{name}.md" for name in """station-api-v1 station-api-v2 asset-kit-v1
multi-level-stations compatibility variable-station-core station-reconfiguration""".split()]
REFS = ["platform20.mdl", "platform_roof20.mdl", "station_standard_kit.lua", "station_menu.lua"]
CLASSIC = [f"examples/contract_station/{name}" for name in """README.md mod.json _metadata/modinfo.json
content/example.con.lua content/example.script.lua content/example_platform.mdl
content/kit_example.con.lua content/kit_example.script.lua content/example_platform20.mdl
content/example_roof20.mdl""".split()]
EXAMPLES = {
    folder: [f"examples/{folder}/{file}" for file in ("README.md", "station.con.lua", "station.script.lua")]
    for folder in ("modular_tracks", "fixed_tracks")
}
EXAMPLES["fixed_tracks"].extend(
    "examples/mixed_tracks/" + file for file in ("README.md", "station.con.lua", "station.script.lua", "structure.mdl"))
MULTI = ["examples/multi_level/station.con.lua", "examples/multi_level/station.script.lua"]


def doc_route(filename):
    stem = Path(filename).stem
    return stem[8:] if stem in ("station-api-v1", "station-api-v2") else "docs/" + stem


def render_docs():
    """Render inert templates so the viewer needs neither fetch nor a CDN."""
    md = MarkdownIt("commonmark", {"html": False}).enable("table").disable("image")
    md.renderer.rules["table_open"] = lambda *_: '<div class="table-scroll" tabindex="0"><table>'
    md.renderer.rules["table_close"] = lambda *_: '</table></div>'
    targets, links, templates = set(), set(), []
    for path in DOCS:
        route = doc_route(path)
        tokens = md.parse((ROOT / path).read_text(encoding="utf-8"))
        toc = []
        for i, token in enumerate(tokens):
            if token.type == "heading_open":
                title = "".join(t.content for t in tokens[i + 1].children)
                slug = "reference" if token.tag == "h1" else re.sub(r"[^\w -]", "", title.lower()).replace(" ", "-")
                anchor = route + "/" + slug
                if anchor in targets:
                    raise ValueError(f"Duplicate reference anchor: {anchor}")
                targets.add(anchor)
                token.attrSet("id", anchor)
                token.attrSet("tabindex", "-1")
                toc.append(f'<a class="toc-{token.tag}" href="#{escape(anchor)}">{escape(title)}</a>')
            if token.type in ("heading_open", "heading_close") and route.startswith("api-"):
                token.tag = "h" + str(min(6, int(token.tag[1:]) + 1))
            for child in token.children or ():
                if child.type != "link_open":
                    continue
                href = child.attrGet("href")
                if href.startswith("https://"):
                    continue
                name, _, fragment = href.partition("#")
                if not name or "docs/" + name in DOCS:
                    target = (doc_route(name) if name else route) + "/" + (fragment or "reference")
                    child.attrSet("href", "#" + target)
                    links.add(target)
                elif re.fullmatch(r"(?:\.\./)?[\w./-]+(?:#[\w-]+)?", href):
                    source = href[3:] if href.startswith("../") else "docs/" + href
                    child.attrSet("href", "https://github.com/MrNickert/ultimate-light-rail/blob/main/" + source)
                else:
                    raise ValueError(f"Unsupported link in {path}: {href}")
        html = md.renderer.render(tokens, md.options, {})
        templates.append(
            f'<template id="doc-{route}"><section class="reference">'
            f'<nav aria-label="On this page"><strong>On this page</strong>{"".join(toc)}</nav>'
            f'<article>{html}<a href="#{route}/reference">Back to top ↑</a></article></section></template>')
    if links - targets:
        raise ValueError(f"Missing documentation anchors: {links - targets}")
    return "\n".join(templates)


def copy(source, dest):
    dest.parent.mkdir(parents=True, exist_ok=True)
    copy2(source, dest)


def legacy_downloads(temp, downloads):
    # Both original packagers have fixed output paths. Stage only their declared
    # inputs in an isolated tree, so existing release files in dist/ stay intact.
    extra = """mod.json scripts/package_sdk.py scripts/package_contract_example.py
content/surface_platform.mdl docs/developer-kit-readme.md docs/validation-notes.md docs/maintenance.md
publication/api-presentation-snippets.lua publication/media/api-overview.png
publication/media/api-components.png publication/media/api-contract.png""".split()
    for path in extra + DOCS + CLASSIC + MULTI + ["content/" + name for name in REFS]:
        copy(ROOT / path, temp / path)
    for script, kind in [("package_sdk", "developer-kit"), ("package_contract_example", "contract-example")]:
        run([sys.executable, temp / "scripts" / (script + ".py")], cwd=temp, check=True)
        name = f"ultimate-light-rail-{kind}-1.3.0.zip"
        copy(temp / "dist" / name, downloads / name)


def source_zip(downloads, kind, files):
    name = f"ultimate-light-rail-{kind}"
    output = downloads / (name + ".zip")
    with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as archive:
        for target, source in sorted(files.items()):
            archive.write(ROOT / source, name + "/" + target)
    with zipfile.ZipFile(output) as archive:
        if archive.testzip() is not None or len(archive.namelist()) != len(files):
            raise ValueError(f"Invalid source archive: {name}")


def build():
    with TemporaryDirectory() as work:
        site = Path(work) / "site"
        downloads = site / "downloads"
        for name in LANDING:
            copy(ROOT / "publication/landing" / name, site / "landing" / name)
        page = site / "landing/index.html"
        shell = page.read_text(encoding="utf-8")
        marker = "<!-- documentation templates -->"
        if shell.count(marker) != 1:
            raise ValueError("Missing or duplicate reference mount point")
        page.write_text(shell.replace(marker, render_docs()), encoding="utf-8")
        for name in MEDIA:
            copy(ROOT / f"publication/media/{name}.png", site / f"media/{name}.png")
        for name in [shot + ".png" for shot in SHOTS] + ["underground-cutaway.svg"]:
            copy(ROOT / "publication/media/hub" / name, site / "media/hub" / name)
        for path in DOCS:
            copy(ROOT / path, site / path)
        (site / "index.html").write_text(
            '<!doctype html><html lang="en"><meta charset="utf-8">'
            '<meta http-equiv="refresh" content="0;url=landing/index.html">'
            '<title>Ultimate Light Rail</title><a href="landing/index.html">Open the Creator Hub</a></html>',
            encoding="utf-8")
        legacy_downloads(Path(work) / "legacy", downloads)
        kit = {path: path for path in DOCS + CLASSIC + MULTI}
        kit["README.md"] = "publication/landing/kit.md"
        for name in REFS:
            kit["reference/" + name] = "content/" + name
        for folder, example in EXAMPLES.items():
            # Preserve the relative links in the example READMEs.
            source_zip(downloads, folder.replace("_", "-"), {path: path for path in example + DOCS})
            kit.update({path: path for path in example})
        source_zip(downloads, "developer-kit", kit)
        for path in site.rglob("*"):
            if path.is_file():
                copy(path, OUT / path.relative_to(site))
    print("Creator Hub:", OUT / "landing/index.html")


if __name__ == "__main__":
    build()
