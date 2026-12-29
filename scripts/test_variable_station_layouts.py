"""New variable-layout checks. Existing tests/fixtures are never rewritten."""
from pathlib import Path
import struct,subprocess,tempfile,zipfile
root=Path(__file__).resolve().parents[1]
game=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')

def check_ballast_meshes():
 # These are UV-only variants of the same closed box. Inspect the indexed
 # vertices actually used on the upper surface after the model scales it.
 content=root/'content'
 source=(content/'elevated_concrete.msh.blob').read_bytes()
 for width in (3,8):
  for part,offset,span in [('left',0,.8),(f'bed_{width}',.8,width),(f'right_{width}',.8+width,.8)]:
   mesh=content/f'station_power_{part}.msh'
   assert mesh.read_bytes()==(content/'elevated_concrete.msh').read_bytes()
   data=mesh.with_suffix('.msh.blob').read_bytes()
   assert data[:288]==source[:288] and data[480:]==source[480:],part
   corners=set()
   for i in range(36):
    def index(start):
     return struct.unpack_from('<I',data,start+4*i)[0]
    normal=struct.unpack_from('<fff',data,480+12*index(1440))
    if normal[2]<.9:continue
    x,y,z=struct.unpack_from('<fff',data,12*index(1152))
    u,v=struct.unpack_from('<ff',data,288+8*index(1296))
    assert z==0 and abs(36*u-x*10/6)<1e-6 and abs(36*v-(offset+y*span/4))<1e-6,part
    corners.add((x,y))
   assert corners=={(0,0),(6,0),(0,4),(6,4)},part

check_ballast_meshes()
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
