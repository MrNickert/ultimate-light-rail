"""Run native electrification regressions under Teal without installing the mod."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tl", default=r"C:\Program Files\Teal\0.24.8\tl.exe")
    args = parser.parse_args()
    strings = json.loads((ROOT / "strings.json").read_text(encoding="utf-8"))
    assert {"en", "nl", "zh_CN"} <= strings.keys()
    for locale, entries in strings.items():
        for tool, speed in (("THIRD_RAIL", 110), ("OVERHEAD", 100)):
            for kind in ("NAME", "DESC", "BLOCKED"):
                key = f"ULR_{tool}_{kind}"
                assert entries[key].strip(), (locale, key)
            assert str(speed) in entries[f"ULR_{tool}_DESC"], (locale, tool)
    # Some tl builds exit successfully even when Lua raises. Require the runner's
    # positive acknowledgement, and isolate each mock's globals in a new process.
    with tempfile.TemporaryDirectory(prefix="ulr-electric-") as directory:
        for case in ("menu", "proposals", "resources"):
            runner = Path(directory) / f"{case}.lua"
            result = runner.with_suffix(".txt")
            runner.write_text(
                f'local ok,why=xpcall(assert(loadfile("scripts/test_third_rail_{case}.lua")),debug.traceback)\n'
                f'local f=assert(io.open({result.as_posix()!r},"w"))\n'
                'f:write(ok and "PASS" or tostring(why));f:close()\n',
                encoding="utf-8",
            )
            subprocess.run([args.tl, "run", str(runner)], cwd=ROOT, check=True)
            verdict = result.read_text(encoding="utf-8")
            assert verdict == "PASS", verdict
    print("PASS: localized third rail tools, native proposal mocks and model contracts")


if __name__ == "__main__":
    main()
