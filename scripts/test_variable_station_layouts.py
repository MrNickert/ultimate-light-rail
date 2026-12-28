"""New variable-layout checks. Existing tests/fixtures are never rewritten."""
from pathlib import Path
import struct,subprocess,tempfile,zipfile
root=Path(__file__).resolve().parents[1]
game=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
with tempfile.TemporaryDirectory(prefix='ulr-variable-')as tmp:
 # The four vertices span exactly one transverse UV repeat. Compare the
 # station material scale with the mesh itself, independent of Lua constants.
 ribbon=(root/'content/tram_ribbon.msh.blob').read_bytes()
 points=list(struct.iter_unpack('<fff',ribbon[:48]))
 v=[uv[1] for uv in struct.iter_unpack('<ff',ribbon[48:80])]
 ys=[point[1] for point in points]
 assert v==[0,0,1,1] and ys[0]==ys[1] and ys[2]==ys[3]
 width=max(ys)-min(ys)
 assert abs(width-1.880756855)<1e-9
 Path(tmp,'ribbon_width.lua').write_text(f'return {width:.9f}',encoding='ascii')
 with zipfile.ZipFile(game/'base/content/scripts.zip')as z:
  for name in ('laneutil','modulesutil','constructionutil'):
   Path(tmp,name+'.lua').write_bytes(z.read('scripts/construction/'+name+'.lua'))
 with zipfile.ZipFile(game/'base/content/infrastructure/street.zip')as z:
  for name in ('tram/tram_new.street','tram/tram_new.street_template','town/town_new.street'):
   Path(tmp,name.split('/')[1]+'.lua').write_bytes(z.read('street/'+name+'.lua'))
  for material in ('new_medium_tram_track','new_medium_tram_paving'):
   assert z.getinfo('street/tram/mat/'+material+'.mtl').file_size>0
 subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe','run','tests/test_variable_station_layouts.lua',tmp],cwd=root,check=True)
