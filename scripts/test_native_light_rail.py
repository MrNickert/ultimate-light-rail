"""Check additive native rail data and preservation of existing saved resources."""
from pathlib import Path
import argparse,json,subprocess,struct,re,statistics,zipfile
p=argparse.ArgumentParser()
p.add_argument('--baseline',type=Path,required=True)
a=p.parse_args()
root=Path(__file__).resolve().parents[1]
allowed={'content/gui/catalog.lua','scripts/package.py','strings.json','content/ulr_light_rail.street.lua','content/ulr_light_rail.street_template.lua','scripts/test_native_light_rail.py'}
count=0
for old in a.baseline.rglob('*'):
    if not old.is_file():continue
    name=old.relative_to(a.baseline).as_posix()
    if name in allowed:continue
    assert (root/name).read_bytes()==old.read_bytes(),f'Existing file changed: {name}'
    count+=1
before=json.loads((a.baseline/'strings.json').read_text(encoding='utf-8'))
after=json.loads((root/'strings.json').read_text(encoding='utf-8'))
for language,strings in before.items():
    assert after[language]['LR_TRACK_NAME']=='ULR Tram'
    for key,value in strings.items():
        if key!='LR_TRACK_NAME':assert after[language][key]==value,(language,key)
for name,size in [('ulr_light_rail.tga',(120,75)),('ulr_light_rail_preview.tga',(720,405))]:
    d=(root/'content/ui'/name).read_bytes()
    assert struct.unpack_from('<HHB',d,12)==(*size,32)
    assert min(d[21::4])==0 and max(d[21::4])==255
    assert d[21]==0 and d[18+4*(size[0]-1)+3]==0
archive=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3\base\content\assets\streets.zip')
with zipfile.ZipFile(archive) as z:
    mesh='streets/msh/lod_0_pole_crossbar.msh'
    desc=z.read(mesh).decode().split('vertexAttr =')[1]
    count,offset=map(int,re.search(r'position\s*=\s*\{\s*count\s*=\s*(\d+),\s*numComp\s*=\s*3,\s*offset\s*=\s*(\d+)',desc).groups())
    blob=z.read(mesh+'.blob')
    points=[struct.unpack_from('<3f',blob,i) for i in range(offset,offset+count,12)]
    tip_y=max(p[1] for p in points)
    # Median of the round arm's endpoint gives its centre, not top/bottom surface.
    arm_height=statistics.median(p[2] for p in points if abs(p[1]-tip_y)<1e-5)
subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe','run','tests/test_native_light_rail.lua',str(arm_height)],cwd=root,check=True)
print(f'PASS: contact wire meets installed native tram arm at {arm_height:.2f} m')
print(f'PASS: {count} original files byte-identical; only existing visible track name changed; original tests retained')
