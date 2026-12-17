"""Verify the bundled Underground Interchange using installed TF3 construction helpers."""
import argparse
from pathlib import Path
import re
import struct
import subprocess
import tempfile
import zipfile

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--game", type=Path, default=Path(r"C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3"))
parser.add_argument("--teal", default=r"C:\Program Files\Teal\0.24.8\tl.exe")
args = parser.parse_args()
with zipfile.ZipFile(args.game / "base/content/infrastructure/street.zip") as streets:
    border = streets.read("street/shared/town_street_border.gtex.lua").decode()
    town = streets.read("street/town/town_new_large.street_template.lua").decode()
    pavement = "::/terrain/materials/asphalt_01/asphalt_01.tmat"
    assert "::/infrastructure/street/shared/town_street_border.gtex" in town
    assert pavement in streets.read("street/shared/town_street_fill.gtex.lua").decode()
    assert 'makeMaterialIndexTexture("mat/tex/street_border.tga"' in border
    mask = streets.read("street/shared/mat/tex/street_border.tga")
    width, height, bits = struct.unpack_from("<HHB", mask, 12)
    assert mask[:3] == bytes((0, 0, 3)) and bits == 8
    pixels = mask[18:18+width*height]
    assert 0 in pixels and len(pixels) == width*height
    for index in (160, 255):
        assert index in pixels and re.search(rf'\[{index}\]\s*=\s*"{re.escape(pavement)}"', border)
boundary = (root / "tests/test_underground.lua").read_text(encoding="utf-8")
prefix, marker, _ = boundary.partition("if arg[2] then")
assert marker, "Underground simulation boundary changed"
with tempfile.TemporaryDirectory(prefix="ulr-entrance-") as tmp:
    directory = Path(tmp)
    with zipfile.ZipFile(args.game / "base/content/scripts.zip") as game:
        for name in ("constructionutil", "laneutil", "modulesutil"):
            (directory / (name + ".lua")).write_bytes(game.read("scripts/construction/" + name + ".lua"))
    harness = directory / "simulate.lua"
    harness.write_text(prefix + """
assert(loadfile("tests/test_underground_interchange.lua"))()(resource)
assert(loadfile("tests/test_entrances86.lua"))()(resource)
end
local ok,message=xpcall(main,debug.traceback);if not ok then print(message);os.exit(1)end
""", encoding="utf-8")
    subprocess.run([args.teal, "run", str(harness), tmp], cwd=root, check=True)
