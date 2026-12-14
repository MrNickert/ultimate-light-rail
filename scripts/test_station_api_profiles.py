"""Check public single-level station profiles using only locally installed native helpers."""
import argparse
from pathlib import Path
import subprocess
import tempfile
import zipfile

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--game", type=Path, default=Path(r"C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3"))
parser.add_argument("--teal", default=r"C:\Program Files\Teal\0.24.8\tl.exe")
args = parser.parse_args()
with tempfile.TemporaryDirectory(prefix="ulr-api-profiles-") as temp:
    with zipfile.ZipFile(args.game / "base/content/scripts.zip") as archive:
        for name in ("laneutil", "modulesutil", "constructionutil"):
            Path(temp, name + ".lua").write_bytes(archive.read("scripts/construction/" + name + ".lua"))
    subprocess.run([args.teal, "run", "tests/test_station_api_profiles.lua", temp], cwd=root, check=True)
