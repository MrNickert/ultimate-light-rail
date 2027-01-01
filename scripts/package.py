"""Validate and package the current mod. Does not modify game files or saves."""
from pathlib import Path
import hashlib
import json
import re
import struct
import zipfile

ROOT = Path(__file__).resolve().parents[1]
VERSION = "2.5.0"
CONTENT = {
    "content/station_menu.lua",
    "content/maintenance_migration.gs.lua",
    "content/maintenance_migration.script.lua",
    "content/station_standard_kit.lua",
    "content/station_components.lua",
    "content/platform20.mdl",
    "content/platform_roof20.mdl",
    "content/station_api_v1.lua",
    "content/station_api_v2.lua",
    "content/station_standard_design.lua",
    "content/station_layout_builder.lua",
    "content/elevated_paving.mdl",
    "content/elevated_paving.msh",
    "content/elevated_paving.msh.blob",
    "content/elevated_platform_roof.mdl",
    "content/elevated_concrete.mdl",
    "content/elevated_deck_finish.mdl",
    "content/elevated_deck_finish.mtl",
    "content/elevated_deck_finish.msh",
    "content/elevated_deck_finish.msh.blob",
    "content/elevated_concrete_visual.mdl",
    "content/elevated_concrete.msh",
    "content/elevated_concrete.msh.blob",
    "content/elevated_entrance.mdl",
    "content/elevated_station_util.lua",
    "content/station_menu.script.lua",
    "content/light_rail_station.con.lua",
    "content/light_rail_station.script.lua",
    "content/station_config_util.lua",
    "content/underground_station_util.lua",
    "content/underground_levels.lua",
    "content/underground_geometry.lua",
    "content/underground_concourse_util.lua",
    "content/underground_switch_section.mdl",
    "content/underground_switch_section.msh",
    "content/underground_switch_section.msh.blob",
    "content/underground_platform_end_fill.mdl",
    "content/underground_platform_end_fill.msh",
    "content/underground_platform_end_fill.msh.blob",
    "content/interchange_util.lua",
    "content/interchange_entrance.lua",
    "content/entrance_green.lua",
    "content/station_levels.lua",
    "content/interchange_builder.lua",
    "content/interchange_plaza.lua",
    "content/underground_interchange.con.lua",
    "content/underground_interchange_four_test.con.lua",
    "content/underground_interchange.script.lua",
    "content/lightrail_station_approach.street_template.lua",
    "content/ui/light_rail_station.tga",
    "content/ui/underground_interchange.tga",
    "content/ui/light_rail_station_preview.tga",
    "content/ui/lightrail_fenced.tga",
    "content/ui/lightrail_fenced_preview.tga",
    "content/ui/ulr_rail_fence.tga",
    "content/ui/ulr_rail_fence_preview.tga",
    "content/lightrail_fenced.street_template.lua",
    "content/lightrail_fence.edge.lua",
    "content/lightrail_fence.mdl",
    "content/twin_terminus.con.lua",
    "content/through_station.con.lua",
    "content/through_station.script.lua",
    "content/through_station_util.lua",
    "content/station_turnback_track.lua",
    "content/passenger_waiting_util.lua",
    "content/passenger_underpass_util.lua",
    "content/passenger_crossing_util.lua",
    "content/surface_underpass.mdl",
    "content/surface_underpass_stairs.mdl",
    "content/surface_underpass_infill.mdl",
    "content/twin_terminus.script.lua",
    "content/lightrail_double.street_template.lua",
    "content/station_v2_double.street_template.lua",
    "content/terminus_util.lua",
    "content/surface_station_util.lua",
    "content/surface_platform.mdl",
    "content/surface_head_tile.mdl",
    "content/tram_ribbon.mdl",
    "content/tram_paving.mdl",
    "content/tram_ribbon.msh",
    "content/tram_ribbon.msh.blob",
    "content/tram_wire.mdl",
    "content/tram_wire.msh",
    "content/tram_wire.msh.blob",
    "content/tram_wire_isolator.mdl",
    "content/underground_entrance_util.lua",
    "content/underground_terminus.con.lua",
    "content/underground_terminus.script.lua",
    "content/ui/metro_terminus.tga",
    "content/ui/metro_terminus_preview.tga",
    "content/ui/metro_underground_terminus.tga",
    "content/ui/metro_underground_terminus_preview.tga",
}
CONTENT.update({"content/gui/"+name for name in (
    "ui_bridge.lua","additive_bar.lua","additive_construction.lua","additive_line_filter.lua","light_rail_lines.lua","catalog.lua","replacement.res.lua","replacement.script.lua","stations_category.res.lua",
    "native_bar.lua","native_bar.css.lua","native_construction.lua","native_construction.css.lua",
    "light_rail.tga","light_rail_line_filter.tga","build_manifest.json",
    "station_edit.res.lua","station_edit.script.lua")})
CONTENT.update({
    "content/station_profile.lua",
    "content/station_param_rows.lua",
    "content/station_variable_network.lua",
    "content/station_track_curves.lua",
    "content/lightrail_single_station.street_template.lua",
    "content/station_variable_config.lua",
    "content/station_placement_snap.lua",
    "content/configurable_light_rail_station.con.lua",
    "content/station_surface_architecture.lua",
    "content/station_surface_power.lua",
    "content/station_power_flanks.lua",
    "content/station_power_pockets.lua",
    "content/station_power_row.lua",
    "content/station_power_single.street_template.lua",
    "content/station_power_single_ramp.mdl",
    "content/station_power_bed.lua",
    "content/station_power_bed_3.msh",
    "content/station_power_bed_3.msh.blob",
    "content/station_power_bed_8.msh",
    "content/station_power_bed_8.msh.blob",
    "content/station_power_left.msh",
    "content/station_power_left.msh.blob",
    "content/station_power_right_3.msh",
    "content/station_power_right_3.msh.blob",
    "content/station_power_right_8.msh",
    "content/station_power_right_8.msh.blob",
    "content/station_power_strip.mdl",
    "content/station_power.street.lua",
    "content/station_power_footing.mdl",  # Existing S01b station saves
    "content/station_power_ramp.mdl",
    "content/station_power_profile.lua",
    "content/station_power_through.street_template.lua",
    "content/station_power_through_fenced.street_template.lua",
    "content/station_power_terminus.street_template.lua",
    "content/station_power_terminus_fenced.street_template.lua",
    "content/cargo_light_rail_station.con.lua",
    "content/combi_light_rail_station.con.lua",
    "content/cargo_station.lua",
    "content/cargo_terminal.lua",
    "content/cargo_platform.lua",
    "content/cargo_platform.mdl",
    "content/ui/cargo_light_rail_station.tga",
    "content/ui/cargo_light_rail_station_preview.tga",
    "content/ui/combi_light_rail_station.tga",
    "content/ui/combi_light_rail_station_preview.tga",
    "content/cargo_station.script.lua",
    "content/cargo_station_config.lua",
    "content/cargo_station_menu.script.lua",
    "content/station_variable_menu.script.lua",
    "content/station_variable_geometry.lua",
    "content/station_variable_access.lua",
    "content/station_variable_metro_access.lua",
    "content/station_variable_structure.lua",
    "content/station_variable_builder.lua",
})
CONTENT.update({'content/ulr_rail_8m.mdl', 'content/ulr_rail_4m.mdl', 'content/ulr_rail_2m.mdl', 'content/ulr_rail_tram_pole.mdl', 'content/ulr_light_rail.street.lua', 'content/ulr_rail_empty.mdl', 'content/ulr_rail_tram_inner_pole.mdl', 'content/ulr_rail_16m.mdl', 'content/ulr_light_rail.street_template.lua', 'content/ui/ulr_light_rail.tga', 'content/ui/ulr_light_rail_preview.tga', 'content/ulr_rail_models.lua'})
CONTENT.update({'content/ulr_double_rail_test.street_template.lua', 'content/ulr_rail_style.lua', 'content/ulr_double_rail_test.lua', 'content/ulr_double_rail_test.script.lua', 'content/ulr_double_rail_test.con.lua', 'content/ulr_rail_profile.lua', 'content/ulr_double_rail_test.street.lua'})
CONTENT.add("content/ulr_double_rail_connection.lua")
CONTENT.update({'content/ulr_rail_fence.edge.lua','content/ulr_rail_tram_multi_pole.mdl'})
CONTENT.update({'content/ulr_rail_tram_span.mdl','content/ulr_rail_tram_span.msh','content/ulr_rail_tram_span.msh.blob'})
CONTENT.update({'content/gui/ulr_builder/shared.lua','content/gui/ulr_builder/chain.lua','content/gui/ulr_builder/runtime.script.lua', 'content/gui/ulr_builder/notification.script.lua', 'content/gui/ulr_builder/runtime.gs.lua', 'content/licenses/parallelism.txt', 'content/gui/ulr_builder/geometry.lua', 'content/gui/ulr_builder/menu.lua', 'content/gui/ulr_builder/notification.res.lua', 'content/gui/ulr_builder/planner.lua'})
CONTENT.update({"content/"+name for name in ("ulr_rail_visual_height.lua","ulr_rail_fence.mdl","ulr_rail_tram_underlay.mtl","ulr_rail_invisible_sleeper.mtl","ulr_rail_transparent.tga")})
CONTENT.update(f"content/entrance_{kind}.{ext}" for kind in ("compact", "plaza", "hall")
               for ext in ("mdl", "msh", "msh.blob"))
CONTENT.update(f"content/ulr90_{kind}.{ext}" for kind in (
    "hall", "canopy", "post", "sign", "tickets", "vending", "bench", "planter", "screen", "lintel",
    "tactile", "trough")
    for ext in ("mdl", "msh", "msh.blob"))
DISTANT_MESHES = {f"content/entrance_{kind}_lod1.msh" for kind in ("compact", "plaza", "hall")}
DISTANT_MESHES.update(f"content/ulr90_{kind}_lod1.msh" for kind in (
    "hall", "canopy", "tickets", "vending", "planter", "trough"))
CONTENT.update(DISTANT_MESHES)
CONTENT.update(name + ".blob" for name in DISTANT_MESHES)
CONTENT.update(f"content/entrance_{name}" for name in (
    "solid.mtl", "glass.mtl", "solid_alb.dds", "solid_mga.dds", "glass_albo.dds", "glass_mga.dds",
    "light.mtl", "light_e.dds"))
CONTENT.update({
    "content/gui/ulr_builder/electrification.lua",
    "content/ui/ulr_overhead.tga",
    "content/ui/ulr_overhead_preview.tga",
    "content/ui/ulr_third_rail.tga",
    "content/ui/ulr_third_rail_preview.tga",
    "content/ulr_n01.edge.lua",
    "content/ulr_n01.mdl",
    "content/ulr_n01.street.lua",
    "content/ulr_n01.street_template.lua",
    "content/ulr_third_rail_cover.mtl",
    "content/ulr_third_rail_cover_alb.dds",
    "content/ulr_third_rail_cover_mga.dds",
    "content/ulr_third_rail_pole.msh",
    "content/ulr_third_rail_pole.msh.blob",
    "content/ulr_third_rail_span.msh",
    "content/ulr_third_rail_span.msh.blob",
    "content/ulr_third_rail_wire.mtl",
})
# Depot runtime. Keep the allowlist independent of files present on disk.
CONTENT.update("content/" + name for name in (
    "depot.con.lua", "depot.script.lua", "depot.tga", "depot_options.script.lua",
    "depot_power.lua", "depot_preview.tga", "depot_rail.street.lua",
    "depot_rail.street_template.lua", "depot_rail_16m.mdl", "depot_rail_2m.mdl",
    "depot_rail_4m.mdl", "depot_rail_8m.mdl", "depot_third.street.lua",
    "depot_third.street_template.lua", "depot_wire.lua", "depot_yard.lua",
    "materials/b2_asphalt_01.mtl", "materials/b2_enamel_lettering_e.dds",
    "materials/b2_led_warm_white_e.dds", "materials/b2_lichtstrook_e.dds",
    "materials/b2_monitor_e.dds", "materials/b2_signal_green_e.dds",
    "materials/depot_ribbon.mtl",
    "materials/rail_detail_steel.mtl", "yard_white.mdl", "yard_yellow.mdl",
))
CONTENT.update(f"content/{stem}.{ext}" for stem in (
    "b2", "b2_rail", "rail_crossing", "rail_crossing_0", "rail_crossing_1", "rail_detail_track",
    "rail_detail_track_0", "rail_detail_track_1", "rail_detail_tram", "rail_detail_tram_0",
    "rail_detail_tram_1", "rail_lanes", "rail_side", "rear_lanes", "service_crossing",
    "service_crossing_0", "service_crossing_1", "service_lanes", "tram_lanes", "tram_side",
    "yard_edges", "yard_edges_0", "yard_edges_1", "yard_link",
) for ext in ("mdl", "msh", "msh.blob"))
CONTENT.update(f"content/{stem}.{ext}" for stem in (
    "b2_far", "b2_rail_far", "rail_side_far", "tram_side_far", "yard_edges_far", "yard_edges_1_far",
) for ext in ("msh", "msh.blob"))
CONTENT.update(f"content/materials/{stem}{suffix}" for stem in (
    "b2_anodised_panels", "b2_basalt_graphite", "b2_blue_steel", "b2_bright_aluminium",
    "b2_brushed_aluminium", "b2_emaille", "b2_enamel_lettering", "b2_frame",
    "b2_galvanised_structural_steel", "b2_gereedschap", "b2_haspel",
    "b2_led_warm_white", "b2_lichtstrook", "b2_lijn", "b2_loopstrook", "b2_monitor",
    "b2_perslucht", "b2_plint", "b2_powder_coated_flashing", "b2_recess", "b2_rolled_steel",
    "b2_safety_yellow", "b2_signal_green", "b2_staal", "b2_steel_frames",
    "b2_stone", "b2_veiligheidsgeel", "b2_werkblad",
) for suffix in (".mtl", "_alb.dds", "_mga.dds"))
FILES = sorted(CONTENT | {"mod.json", "strings.json", "credits.txt", "_metadata/modinfo.json", "_metadata/0.png", "_metadata/1.png", "_metadata/2.png", "_metadata/3.png", "_metadata/4.png", "_metadata/description.html"})

mod = json.loads((ROOT / "mod.json").read_text(encoding="utf-8"))
info = json.loads((ROOT / "_metadata/modinfo.json").read_text(encoding="utf-8"))
strings = json.loads((ROOT / "strings.json").read_text(encoding="utf-8"))
assert mod["modId"] == "mrnickert_ultimate_metro"
assert mod["revision"] == 140
assert mod["severityRemove"] == "Critical"
assert "runScript" not in mod and "postRunScript" not in mod
assert len(info["name"]) <= 32 and len(info["summary"]) <= 100
actual = {p.relative_to(ROOT).as_posix() for p in (ROOT / "content").rglob("*") if p.is_file()}
assert actual == CONTENT, f"Unexpected or missing runtime files: {actual ^ CONTENT}"
for mesh in DISTANT_MESHES | {p for p in CONTENT if p.endswith("_far.msh")}:
    size = (ROOT / (mesh + ".blob")).stat().st_size
    assert 0 < size <= 256 * 1024, f"Invalid distant mesh size for {mesh}: {size} bytes"
    model = (ROOT / mesh.replace("_lod1.msh", ".mdl").replace("_far.msh", ".mdl")).read_text(encoding="utf-8")
    assert mod["modId"] + "::/" + mesh.removeprefix("content/") in model, f"Missing distant mesh in model: {mesh}"

def check_entrance_glass(name, data, codec, block_bytes):
    assert len(data) >= 128 and data[:4] == b"DDS ", f"Invalid glass DDS: {name}"
    size, flags, height, width, pitch, _, levels = struct.unpack_from("<7I", data, 4)
    assert size == 124 and flags & 0x20000, f"Missing glass DDS mip header: {name}"
    assert struct.unpack_from("<II4s", data, 76) == (32, 4, codec), f"Invalid glass format: {name}"
    assert width == height and width >= 64 and width & (width - 1) == 0, f"Invalid glass size: {name}"
    assert levels == width.bit_length(), f"Incomplete glass mip count: {name}"
    sizes = [max(1, (width >> i) // 4) ** 2 * block_bytes for i in range(levels)]
    assert pitch == sizes[0] and len(data) == 128 + sum(sizes), f"Invalid glass mip data: {name}"

payload = {}
keys = set()
for name in FILES:
    data = (ROOT / name).read_bytes()
    if name == "content/entrance_glass_albo.dds":
        check_entrance_glass(name, data, b"DXT5", 16)
    elif name == "content/entrance_glass_mga.dds":
        check_entrance_glass(name, data, b"DXT1", 8)
    assert not data.startswith(b"\xef\xbb\xbf"), f"UTF-8 BOM: {name}"
    text = "" if name.endswith((".tga", ".blob", ".png", ".dds")) else data.decode("utf-8")
    assert name == name.lower() and " " not in name
    if name.endswith((".lua", ".mdl", ".msh", ".mtl")):
        assert name.startswith("content/gui/native_") or name in {"content/maintenance_migration.script.lua","content/gui/ulr_builder/runtime.script.lua"} or ("api.cmd" not in text and "addModifier" not in text)
        assert not name.endswith(".gs.lua") or name in {"content/maintenance_migration.gs.lua","content/gui/ulr_builder/runtime.gs.lua"}, "Only maintenance migration and the scoped native rail builder may run automatically"
        if not name.startswith("content/gui/native_"): keys.update(re.findall(r'_\("([^"]+)"\)', text))
        for resource in re.findall(re.escape(mod["modId"]) + r"::/([a-z0-9_./]+)", text):
            assert (f"content/{resource}" if resource.endswith((".lua", ".tga", ".mdl", ".msh", ".mtl", ".dds")) else f"content/{resource}.lua") in CONTENT, f"Missing local dependency: {resource}"
    payload[name] = data
assert {"en", "nl"} <= set(strings), "Required English/Dutch localization missing"
for language in strings:
    assert set(strings[language]) == keys, f"Missing or unused strings for {language}"

out = ROOT / "dist" / f"ultimate-light-rail-{VERSION}.zip"
out.parent.mkdir(exist_ok=True)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as archive:
    for name, data in payload.items():
        archive.writestr(mod["modId"] + "/" + name, data)
with zipfile.ZipFile(out) as archive:
    assert archive.testzip() is None
    assert set(archive.namelist()) == {mod["modId"] + "/" + name for name in FILES}
print(out)
print("SHA256:", hashlib.sha256(out.read_bytes()).hexdigest())
print(f"{len(FILES)} files verified; complete local dependencies and localization; one explicit maintenance migration; scoped native rail builder; no diagnostic simulation scripts")
