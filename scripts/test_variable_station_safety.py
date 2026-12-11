from pathlib import Path
import argparse,subprocess,tempfile,zipfile
root=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--before',type=Path,default=root/'tests/fixtures/variable-station-before-safety');a=p.parse_args()
game=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
with tempfile.TemporaryDirectory(prefix='ulr-safety-')as tmp:
 with zipfile.ZipFile(game/'base/content/scripts.zip')as z:
  for n in ('laneutil','modulesutil','constructionutil'):Path(tmp,n+'.lua').write_bytes(z.read('scripts/construction/'+n+'.lua'))
 subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe','run','tests/test_variable_station_safety.lua',tmp,str(a.before.resolve())],cwd=root,check=True)
