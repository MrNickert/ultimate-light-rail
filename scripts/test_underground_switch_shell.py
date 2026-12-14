"""Use installed native helpers; optionally compare all functional snapshots."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import argparse, json, math, re, struct, subprocess, tempfile, zipfile

p=argparse.ArgumentParser()
p.add_argument('--baseline',type=Path)
args=p.parse_args()
root=Path(__file__).resolve().parents[1]
game=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
teal=r'C:\Program Files\Teal\0.24.8\tl.exe'
def mesh(name,expected):
    text=(root/'content'/f'{name}.msh').read_text();blob=(root/'content'/f'{name}.msh.blob').read_bytes()
    attrs={k:tuple(map(int,v))for k,*v in re.findall(r'(position|uv0|normal|tangent)=\{count=(\d+),numComp=(\d+),offset=(\d+)\}',text)}
    data={k:[struct.unpack_from('<'+'f'*size,blob,offset+i*size*4)for i in range(count//(size*4))]for k,(count,size,offset)in attrs.items()}
    groups=re.findall(r'position=\{count=(\d+),offset=(\d+)\}',text);assert len(groups)==expected
    bounds=[]
    for count,offset in groups:
        ix=struct.unpack_from('<'+'I'*(int(count)//4),blob,int(offset));assert max(ix)<len(data['position'])
        points=[data['position'][i]for i in ix]
        bounds.append([[min(p[j]for p in points)for j in range(3)],[max(p[j]for p in points)for j in range(3)]])
        for i in range(0,len(ix),3):
            a,b,c=[data['position'][j]for j in ix[i:i+3]]
            u=[b[j]-a[j]for j in range(3)];v=[c[j]-a[j]for j in range(3)]
            cross=[u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]]
            n=data['normal'][ix[i]];assert sum(cross[j]*n[j]for j in range(3))>1e-8,'Winding/normal mismatch'
            uv=[data['uv0'][j]for j in ix[i:i+3]]
            assert abs((uv[1][0]-uv[0][0])*(uv[2][1]-uv[0][1])-(uv[1][1]-uv[0][1])*(uv[2][0]-uv[0][0]))>1e-9,'Collapsed UVs'
        for index in set(ix):
            n=data['normal'][index];t=data['tangent'][index]
            assert abs(sum(v*v for v in t[:3])-1)<1e-5 and abs(sum(n[j]*t[j]for j in range(3)))<1e-5
    return bounds
shell=mesh('underground_switch_section',8)
patch=mesh('underground_platform_end_fill',2)
for low,high in patch:
    assert abs(low[0]-.005)<1e-6 and abs(high[0]-.005)<1e-6
    assert high[1]<=-4 or low[1]>=4,'End fillers obstruct the 8m tram opening'
    assert low[2]>=-17.651 and high[2]<=-14.149
model=(root/'content/underground_switch_section.mdl').read_text()
for material in ('trackbed','floor','wall','wall_2','trim'):
    assert '::/stations/street/underground_station/models/mat/underground_station_'+material+'.mtl' in model
assert 'elevated_concrete' not in model
print('PASS: actual mesh winding, noncollapsed UVs, tangent frames, native station materials and track-clear platform end fillers')
with tempfile.TemporaryDirectory(prefix='ulr-underground-shell-') as tmp:
    tmp=Path(tmp)
    with zipfile.ZipFile(game/'base/content/scripts.zip') as archive:
        for name in ('laneutil','modulesutil','constructionutil'):
            (tmp/(name+'.lua')).write_bytes(archive.read('scripts/construction/'+name+'.lua'))
    harness=(root/'tests/test_underground.lua').read_text()
    marker="local underground=resource('underground_terminus.script.lua')"
    assert harness.count(marker)==1
    test=tmp/'targeted.lua'
    def lua(value):
        return '{'+','.join(lua(v)for v in value)+'}' if isinstance(value,list)else format(value,'.12g')
    test.write_text(harness.replace(marker,"if true then assert(loadfile('tests/test_underground_switch_shell.lua'))()(resource,"+lua(shell)+");assert(loadfile('tests/test_underground_rails_angles.lua'))()(resource);return end\n"+marker))
    subprocess.run([teal,'run',str(test),str(tmp)],cwd=root,check=True)
    if args.baseline:
        # Add interchange snapshots without editing an existing test file.
        snapshot=(root/'tests/station_contract_snapshot.lua').read_text()
        extra='''
 for count=1,4 do
  snapshot('interchange-'..count,resource('underground_interchange.script.lua').updateFn,
   {seed=42,levelCount=count,levelAngle1=1,levelAngle2=3,levelAngle3=2,levelAngle4=4,
    levelLength1=1,levelLength2=3,levelLength3=4,levelLength4=5})
 end
'''
        pos=snapshot.rfind('\nend')
        snapshot= snapshot[:pos]+extra+snapshot[pos:]
        snap=tmp/'snapshot.lua';snap.write_text(snapshot)
        full=tmp/'harness.lua'
        full.write_text(harness.replace("'tests/station_contract_snapshot.lua'",json.dumps(snap.as_posix())))
        def generate(repo,name):
            dest=tmp/name;dest.mkdir()
            subprocess.run([teal,'run',str(full),str(tmp),str(dest)],cwd=repo,check=True)
            return {f.name:f.read_bytes() for f in dest.iterdir()}
        with ThreadPoolExecutor(max_workers=2) as pool:
            a=pool.submit(generate,args.baseline.resolve(),'before')
            b=pool.submit(generate,root,'after')
            before,after=a.result(),b.result()
        assert before.keys()==after.keys()
        functional=[n for n in before if n.endswith('.functional')]
        assert len(functional)==76
        assert all(before[n]==after[n] for n in functional),'Functional station output changed'
        assert all(before[n]==after[n] for n in before if n.endswith('.txt') and not n.startswith('interchange-')),'Existing default/legacy geometry changed'
        print('PASS: 76 complete functional outputs identical (including 1–4 interchange levels); 72 original default/legacy full outputs identical')
