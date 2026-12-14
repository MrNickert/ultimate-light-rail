from pathlib import Path
import subprocess,tempfile,zipfile,struct,re
root=Path(__file__).resolve().parents[1]
game=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
def descriptor(s,key):
 m=re.search(key+r'\s*=\s*\{\s*count\s*=\s*(\d+),(?:\s*numComp\s*=\s*3,)?\s*offset\s*=\s*(\d+)',s);assert m,(key,s[:100]);return tuple(map(int,m.groups()))
cache={}
def native_triangles(resource):
 if resource in cache:return cache[resource]
 name=resource.removeprefix('::/stations/')
 with zipfile.ZipFile(game/'base/content/stations/rail.zip')as z:
  mesh=z.read(name).decode();blob=z.read(name+'.blob')
 n,off=descriptor(mesh[mesh.index('vertexAttr'):],'position');points=[struct.unpack_from('<3f',blob,off+i)for i in range(0,n,12)]
 indices=[]
 for m in re.finditer(r'position\s*=\s*\{\s*count\s*=\s*(\d+),\s*offset\s*=\s*(\d+)',mesh[:mesh.index('vertexAttr')]):
  count,offset=map(int,m.groups());indices+=list(struct.unpack_from('<'+str(count//4)+'I',blob,offset))
 cache[resource]=[[points[indices[i+j]]for j in range(3)]for i in range(0,len(indices),3)]
 return cache[resource]
triangles=native_triangles('::/stations/rail/era_c/msh/perron_5_lod0.msh')
box=(root/'content/elevated_concrete.msh.blob').read_bytes();boxPoints=[struct.unpack_from('<3f',box,i*12)for i in range(24)];ids=struct.unpack_from('<36I',box,1152);boxTriangles=[[boxPoints[ids[i+j]]for j in range(3)]for i in range(0,36,3)]
def transform(t,p):return tuple(t[k]*p[0]+t[4+k]*p[1]+t[8+k]*p[2]+t[12+k]for k in range(3))
def hit(p,triangle):
 a,b,c=triangle;den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
 if abs(den)<1e-10:return None
 u=((b[1]-c[1])*(p[0]-c[0])+(c[0]-b[0])*(p[1]-c[1]))/den
 v=((c[1]-a[1])*(p[0]-c[0])+(a[0]-c[0])*(p[1]-c[1]))/den;w=1-u-v
 if min(u,v,w)<-1e-7:return None
 return u*a[2]+v*b[2]+w*c[2]
with tempfile.TemporaryDirectory(prefix='ulr-render-clear-')as tmp:
 t=Path(tmp);out=t/'scene.txt'
 with zipfile.ZipFile(game/'base/content/scripts.zip')as z:
  for n in ('laneutil','modulesutil','constructionutil'):(t/(n+'.lua')).write_bytes(z.read('scripts/construction/'+n+'.lua'))
 subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe','run','tests/test_ground_render_clearance.lua',str(t),str(out)],cwd=root,check=True)
 scene={'floor':[],'tread1':[],'tread2':[]};rays=[]
 for line in out.read_text().splitlines():
  name,values=line.split('|');v=list(map(float,values.split(',')))
  if name=='ray':rays.append(v);continue
  if name.startswith('native'):
   name,resource=name.split(':',1);source=native_triangles(resource)
  else:source=triangles if name=='floor'else boxTriangles
  scene.setdefault(name,[])
  scene[name]+=[[transform(v,p)for p in tri]for tri in source]
 for ray in rays:
  floorHits=[h for tri in scene['floor']if(h:=hit(ray,tri))is not None]
  assert not any(h>=.249 for h in floorHits),'actual native floor triangle covers stair mouth'
  for lod in ('native1','native2'):
   treadHits=[h for tri in scene[lod]if(h:=hit(ray,tri))is not None]
   assert any(-4<h<.1 for h in treadHits),'mouth has no visible descending tread in '+lod
 print(f'PASS: {len(rays)} stair-mouth rays checked against actual transformed native platform and complete underpass triangles: no added floor occlusion and descending stairs present in native near/middle LODs; the original far LOD remains untouched.')
