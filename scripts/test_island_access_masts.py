"""Exercise island details with installed native helpers, optionally a baseline."""
from pathlib import Path
import argparse, json, subprocess, tempfile, zipfile
p=argparse.ArgumentParser();p.add_argument('--baseline',type=Path);args=p.parse_args()
root=Path(__file__).resolve().parents[1]
game=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
with tempfile.TemporaryDirectory(prefix='ulr-island-detail-')as tmp:
    tmp=Path(tmp)
    with zipfile.ZipFile(game/'base/content/scripts.zip')as z:
        for n in ('laneutil','modulesutil','constructionutil'):(tmp/(n+'.lua')).write_bytes(z.read('scripts/construction/'+n+'.lua'))
    harness=(root/'tests/test_native_underpass_crossing_crash.lua').read_text()
    marker='local count=0\nfor tracks='
    assert harness.count(marker)==1
    baseline=json.dumps(args.baseline.resolve().as_posix())if args.baseline else 'nil'
    injection="if true then assert(loadfile('tests/test_island_access_masts.lua'))()(resource,"+baseline+");return end\n"
    path=tmp/'targeted.lua';path.write_text(harness.replace(marker,injection+marker))
    subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe','run',str(path),str(tmp)],cwd=root,check=True)
