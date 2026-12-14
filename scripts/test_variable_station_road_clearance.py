from pathlib import Path
import subprocess,tempfile,zipfile
root=Path(__file__).resolve().parents[1]
game=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
with tempfile.TemporaryDirectory(prefix='ulr-clearance-')as tmp:
 tmp=Path(tmp)
 with zipfile.ZipFile(game/'base/content/scripts.zip')as z:
  for n in ('laneutil','modulesutil','constructionutil'):(tmp/(n+'.lua')).write_bytes(z.read('scripts/construction/'+n+'.lua'))
 with zipfile.ZipFile(game/'base/content/assets/streets.zip')as z:
  mast=tmp/'mast.lua';mast.write_bytes(z.read('streets/tram_pole_crossbar.mdl'))
 subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe','run','tests/test_variable_station_road_clearance.lua',str(tmp),str(mast)],cwd=root,check=True)
