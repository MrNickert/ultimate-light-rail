from pathlib import Path
import argparse,subprocess,tempfile,zipfile,struct,re,shutil,sys
root=Path(__file__).resolve().parents[1]
p=argparse.ArgumentParser();p.add_argument('--before',type=Path);args=p.parse_args()
blob=(root/'content/elevated_deck_finish.msh.blob').read_bytes()
assert len(blob)==288
assert [struct.unpack_from('<3f',blob,i*12)for i in range(4)]==[(0,0,0),(6,0,0),(6,4,0),(0,4,0)]
uv=[struct.unpack_from('<2f',blob,48+i*8)for i in range(4)]
assert len(set(uv))==1 and abs(uv[0][0]-.23)<1e-6 and abs(uv[0][1]-.465)<1e-6
for offset in (192,216,240,264):assert struct.unpack_from('<6I',blob,offset)==(0,1,2,0,2,3)
game=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
refs=set(re.findall(r'"::/([^"\n]+)"',(root/'content/elevated_deck_finish.mtl').read_text()))
with zipfile.ZipFile(game/'base/content/infrastructure/bridge.zip')as z:dds=z.read('bridge/concrete/mat/tex/c_base_mga.dds')
height,width=struct.unpack_from('<II',dds,12);x,y=round(.23*(width-1)),round(.465*(height-1));offset=128+((y//4)*(width//4)+x//4)*8
a,b,bits=struct.unpack_from('<HHI',dds,offset);c0=(a&31)*255//31;c1=(b&31)*255//31;pal=[c0,c1,(2*c0+c1)//3,(c0+2*c1)//3];assert pal[(bits>>(2*((y%4)*4+x%4)))&3]>=230
for package in (game/'base/content').rglob('*.zip'):
 with zipfile.ZipFile(package)as z:
  prefix=package.parent.relative_to(game/'base/content').as_posix()
  refs.difference_update((prefix+'/'+n).removeprefix('./')for n in z.namelist())
assert not refs,refs
with tempfile.TemporaryDirectory(prefix='ulr-deck-world-')as tmp:
 t=Path(tmp);(t/'scripts').mkdir();(t/'content').mkdir();shutil.copy2(root/'scripts/generate_deck_finish_mesh.py',t/'scripts/generate_deck_finish_mesh.py')
 subprocess.run([sys.executable,str(t/'scripts/generate_deck_finish_mesh.py')],check=True);assert (t/'content/elevated_deck_finish.msh.blob').read_bytes()==blob
 with zipfile.ZipFile(game/'base/content/scripts.zip')as z:
  for n in ('laneutil','modulesutil','constructionutil'):(t/(n+'.lua')).write_bytes(z.read('scripts/construction/'+n+'.lua'))
 subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe','run','tests/test_elevated_deck_finish.lua',str(t),*([str(args.before.resolve())]if args.before else[])],cwd=root,check=True)
print('PASS: original finish mesh reproducible; clean concrete atlas sample, valid native texture references and fixed world-coordinate texture scale.')
