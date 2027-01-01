"""Check cargo and mixed station resources against the local game helpers."""
import argparse
from pathlib import Path
import subprocess
import tempfile
import zipfile

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--game", type=Path, default=Path(r"C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3"))
parser.add_argument("--teal", default=r"C:\Program Files\Teal\0.24.8\tl.exe")
parser.add_argument("--baseline", type=Path, help="Optional trusted previous cargo_station.lua for nonvisual equivalence")
parser.add_argument("--same-selector", action="store_true", help="Compare a current-selector release baseline, including models")
args = parser.parse_args()
with tempfile.TemporaryDirectory(prefix="ulr-config-") as temp:
    with zipfile.ZipFile(args.game / "base/content/scripts.zip") as archive:
        for name in ("laneutil", "modulesutil", "constructionutil"):
            Path(temp, name + ".lua").write_bytes(archive.read("scripts/construction/" + name + ".lua"))
    for suite in ("test_cargo_config", "test_station_edit_button", "test_additive_line_filter"):
        command = [args.teal, "run", f"tests/{suite}.lua", temp]
        if suite == "test_cargo_config" and args.baseline:
            command.append(str(args.baseline.resolve(strict=True)))
            if args.same_selector:
                command.append("same-selector")
        subprocess.run(command, cwd=root, check=True)

for suffix in (".tga", "_preview.tga"):
    icons = set()
    for prefix in ("", "cargo_", "combi_"):
        path = root / "content/ui" / (prefix + "light_rail_station" + suffix)
        image = path.read_bytes()
        if not prefix:
            header = image[:18]
            assert header[2] == 2 and header[16] == 32, path
            size = 18 + 4 * int.from_bytes(header[12:14], "little") * int.from_bytes(header[14:16], "little")
        assert image[:18] == header and len(image) == size, path
        opacity = image[21::4]
        assert min(opacity) == 0 and max(opacity) == 255, path
        assert image not in icons, f"Duplicate station asset: {path}"
        icons.add(image)
print("PASS: distinct transparent station thumbnails and previews matching passenger TGA formats")
