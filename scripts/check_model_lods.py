"""Run the final-LOD check using Lua 5.4 in CI or the existing local Teal tool."""
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
content = ROOT / "content"
lua = shutil.which("lua5.4")
runner = [lua] if lua else [r"C:\Program Files\Teal\0.24.8\tl.exe", "run"]
inventory = []
for path in sorted(content.rglob("*")):
    if path.suffix not in {".mdl", ".lua", ".msh", ".blob"} or not path.is_file():
        continue
    if not path.resolve().is_relative_to(content) or path.is_symlink():
        raise ValueError(f"Expected a local runtime file: {path}")
    inventory.append(f"{path.relative_to(content).as_posix()}\t{path.stat().st_size}\n")
subprocess.run([*runner, "scripts/check_model_lods.lua"], cwd=ROOT, check=True,
               input="".join(inventory), text=True, timeout=60)
