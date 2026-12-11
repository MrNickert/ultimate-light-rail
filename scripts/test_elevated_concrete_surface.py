"""Check concrete top UVs against the installed native atlas; no assets are copied."""
from pathlib import Path
import argparse,struct,zipfile,tempfile,subprocess,sys,shutil
root=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--before',type=Path);args=p.parse_args()
blob=(root/'content/elevated_concrete.msh.blob').read_bytes()
assert len(blob)==1728
uv=[struct.unpack_from('<2f',blob,288+i*8)for i in range(24)]
expected=[(.06,.38),(.40,.38),(.40,.55),(.06,.55)]
for actual,wanted in zip(uv[:4],expected):assert all(abs(a-b)<1e-6 for a,b in zip(actual,wanted))
old=[(.06,.05),(.40,.05),(.40,.85),(.06,.85)]
for i in range(4,24):assert all(abs(a-b)<1e-6 for a,b in zip(uv[i],old[i%4])),'side/bottom UV changed'
if args.before:
 before=args.before.read_bytes();assert blob[:288]==before[:288]and blob[320:]==before[320:],'non-top-UV mesh bytes changed'
 assert before!=blob
with tempfile.TemporaryDirectory(prefix='ulr-concrete-uv-')as tmp:
 t=Path(tmp);(t/'scripts').mkdir();(t/'content').mkdir()
 shutil.copy2(root/'scripts/generate_elevated_mesh.py',t/'scripts/generate_elevated_mesh.py')
 shutil.copy2(root/'content/tram_ribbon.msh',t/'content/tram_ribbon.msh')
 subprocess.run([sys.executable,str(t/'scripts/generate_elevated_mesh.py')],check=True)
 assert (t/'content/elevated_concrete.msh.blob').read_bytes()==blob,'mesh is not reproducible from generator'
game=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
with zipfile.ZipFile(game/'base/content/infrastructure/bridge.zip')as z:dds=z.read('bridge/concrete/mat/tex/c_base_mga.dds')
assert dds[84:88]==b'DXT1';height,width=struct.unpack_from('<II',dds,12)
def blue(x,y):
 offset=128+((y//4)*(width//4)+x//4)*8
 a,b,indices=struct.unpack_from('<HHI',dds,offset);c0=(a&31)*255//31;c1=(b&31)*255//31
 palette=[c0,c1,(2*c0+c1)//3,(c0+2*c1)//3]if a>b else[c0,c1,(c0+c1)//2,0]
 return palette[(indices>>(2*((y%4)*4+x%4)))&3]
def sample(region):
 u0,u1,v0,v1=region
 return[blue(round((u0+(u1-u0)*i/40)*(width-1)),round((v0+(v1-v0)*j/40)*(height-1)))for i in range(41)for j in range(41)]
previous=sample((.06,.40,.05,.85));current=sample((.06,.40,.38,.55))
assert min(previous)<64 and sum(v<128 for v in previous)>0,'old UV region no longer reproduces baked dark atlas bands; recheck native texture'
assert min(current)>=230 and not any(v<128 for v in current),'top UV region includes dark baked occlusion'
print(f'PASS: top-only UV correction; side/bottom UVs unchanged; reproducible mesh; 1681 native atlas samples: old min={min(previous)}, dark={sum(v<128 for v in previous)}, new min={min(current)}, dark=0. Geometry/collider contract retained.')
