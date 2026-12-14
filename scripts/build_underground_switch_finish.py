"""Build original rigid geometry; reference installed native station materials.

Only UV projection coefficients are measured from native meshes. No native mesh
buffers or textures are copied into the mod.
"""
from pathlib import Path
import json, math, re, struct, zipfile

root=Path(__file__).resolve().parents[1]
archive=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3\base\content\stations\street.zip')
prefix='::/stations/street/underground_station/models/mat/'
def native_mesh(z,name):
    stem='street/underground_station/models/msh/underground_station_'+name+'_lod0'
    s=z.read(stem+'.msh').decode(); blob=z.read(stem+'.msh.blob')
    attrs={k:tuple(map(int,v)) for k,*v in re.findall(r'(position|uv0)\s*=\s*\{\s*count\s*=\s*(\d+),\s*numComp\s*=\s*\d+,\s*offset\s*=\s*(\d+)',s)}
    points=[struct.unpack_from('<3f',blob,attrs['position'][1]+i*12)for i in range(attrs['position'][0]//12)]
    uvs=[struct.unpack_from('<2f',blob,attrs['uv0'][1]+i*8)for i in range(attrs['uv0'][0]//8)]
    groups=[]
    for pc,po,uc,uo in re.findall(r'indices\s*=\s*\{\s*normal\s*=.*?position\s*=\s*\{\s*count\s*=\s*(\d+),\s*offset\s*=\s*(\d+),.*?uv0\s*=\s*\{\s*count\s*=\s*(\d+),\s*offset\s*=\s*(\d+)',s,re.S):
        ix=struct.unpack_from('<'+str(int(pc)//4)+'I',blob,int(po));iu=struct.unpack_from('<'+str(int(uc)//4)+'I',blob,int(uo))
        groups.append([([points[j]for j in ix[i:i+3]],[uvs[j]for j in iu[i:i+3]])for i in range(0,len(ix),3)])
    return groups
def projection(group,axes,predicate):
    for points,uvs in group:
        if not predicate(points):continue
        a,b,c=[[p[i]for i in axes]for p in points]
        dx,dy=b[0]-a[0],b[1]-a[1];ex,ey=c[0]-a[0],c[1]-a[1]
        det=dx*ey-dy*ex
        if abs(det)<1e-6:continue
        result=[]
        for i in range(2):
            du,dv=uvs[1][i]-uvs[0][i],uvs[2][i]-uvs[0][i]
            x=(du*ey-dv*dy)/det;y=(dx*dv-ex*du)/det
            result.append((x,y,uvs[0][i]-x*a[0]-y*a[1]))
        return lambda p:tuple(x*p[axes[0]]+y*p[axes[1]]+v for x,y,v in result)
    raise AssertionError(('No native UV reference',axes))
def plane(points,axis,value):return all(abs(p[axis]-value)<.0001 for p in points)
def write_mesh(name,groups):
    positions=[];uvs=[];normals=[];tangents=[];indices=[]
    for faces in groups:
        group=[]
        for points,normal,uv in faces:
            tex=[uv(p)for p in points]
            def derivatives():
                a=[points[1][i]-points[0][i]for i in range(3)];b=[points[2][i]-points[0][i]for i in range(3)]
                du,dv=tex[1][0]-tex[0][0],tex[1][1]-tex[0][1];eu,ev=tex[2][0]-tex[0][0],tex[2][1]-tex[0][1]
                return a,b,du,dv,eu,ev,du*ev-dv*eu
            a,b,du,dv,eu,ev,det=derivatives()
            if abs(det)<1e-8:
                axes=[i for i in range(3)if abs(normal[i])<.9]
                tex=[(p[axes[0]]*.25,p[axes[1]]*.25)for p in points]
                a,b,du,dv,eu,ev,det=derivatives()
            tangent=[(a[i]*ev-b[i]*dv)/det for i in range(3)];length=math.sqrt(sum(v*v for v in tangent));tangent=[v/length for v in tangent]
            bitangent=[(b[i]*du-a[i]*eu)/det for i in range(3)]
            cross=[normal[1]*tangent[2]-normal[2]*tangent[1],normal[2]*tangent[0]-normal[0]*tangent[2],normal[0]*tangent[1]-normal[1]*tangent[0]]
            handed=1 if sum(cross[i]*bitangent[i]for i in range(3))>=0 else -1
            start=len(positions);positions.extend(points);uvs.extend(tex);normals.extend([normal]*4)
            tangents.extend([tuple(tangent)+(handed,)]*4)
            group.extend(start+i for i in (0,1,2,0,2,3))
        indices.append(group)
    data=bytearray();attrs={}
    for key,values,size in [('position',positions,3),('uv0',uvs,2),('normal',normals,3),('tangent',tangents,4)]:
        start=len(data)
        for v in values:data.extend(struct.pack('<'+'f'*size,*v))
        attrs[key]=(len(data)-start,size,start)
    meshes=[]
    for group in indices:
        entries=[]
        for key in ('position','uv0','normal','tangent'):
            start=len(data);data.extend(struct.pack('<'+'I'*len(group),*group))
            entries.append(f'{key}={{count={len(data)-start},offset={start}}}')
        meshes.append('{indices={'+','.join(entries)+'}}')
    attr=','.join(f'{k}={{count={count},numComp={size},offset={offset}}}'for k,(count,size,offset)in attrs.items())
    (root/'content'/f'{name}.msh').write_text('function data()\n return {subMeshes={'+','.join(meshes)+'},vertexAttr={'+attr+'}}\nend\n')
    (root/'content'/f'{name}.msh.blob').write_bytes(data)
    return positions
def box(x0,x1,y0,y1,z0,z1,uv):
    return [
      ([(x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1)],(0,0,1),uv),
      ([(x0,y1,z0),(x1,y1,z0),(x1,y0,z0),(x0,y0,z0)],(0,0,-1),uv),
      ([(x0,y0,z0),(x1,y0,z0),(x1,y0,z1),(x0,y0,z1)],(0,-1,0),uv),
      ([(x1,y1,z0),(x0,y1,z0),(x0,y1,z1),(x1,y1,z1)],(0,1,0),uv),
      ([(x0,y1,z0),(x0,y0,z0),(x0,y0,z1),(x0,y1,z1)],(-1,0,0),uv),
      ([(x1,y0,z0),(x1,y1,z0),(x1,y1,z1),(x1,y0,z1)],(1,0,0),uv)]
def model(name,points,materials):
    low=[min(p[i]for p in points)for i in range(3)];high=[max(p[i]for p in points)for i in range(3)]
    v=lambda p:'{'+','.join(format(x,'.9g')for x in p)+'}'
    mats=','.join(json.dumps(prefix+m+'.mtl')for m in materials)
    (root/'content'/f'{name}.mdl').write_text('function data()\n return {version=2,metadata={},boundingInfo={bbMin='+v(low)+',bbMax='+v(high)+'},collider={type="BOX",params={halfExtents={0,0,0}},transf={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}},lods={{visibleFrom=0,visibleTo=2000,node={name="'+name+'",transf={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1},children={{mesh="mrnickert_ultimate_metro::/'+name+'.msh",materials={'+mats+'},transf={1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1}}}}}}}\nend\n')
with zipfile.ZipFile(archive)as z:
    ext=native_mesh(z,'extension');end=native_mesh(z,'end')
    track=projection(ext[6],(0,1),lambda p:plane(p,2,-18.1126976))
    ceiling=projection(ext[0],(0,1),lambda p:plane(p,2,-12.5))
    walls=[projection(ext[1],(0,2),lambda p,side=side:all(v[1]*side>6.5 for v in p)and max(v[1]for v in p)-min(v[1]for v in p)<.0001)for side in (-1,1)]
    floors=[projection(ext[2],(0,1),lambda p,side=side:plane(p,2,-17.65)and all(v[1]*side>4 for v in p))for side in (-1,1)]
    trims=[projection(ext[3],(0,1),lambda p,side=side:plane(p,2,-17.65)and all(v[1]*side>=3.999 for v in p))for side in (-1,1)]
    geometry=[box(0,10,-7,7,-18.35,-18.11,track),box(0,10,-7,7,-12.5,-12.2,ceiling),
      box(0,10,-7.2,-7,-18.11,-12.2,walls[0]),box(0,10,7,7.2,-18.11,-12.2,walls[1]),
      box(0,10,-7,-4.375,-18.11,-17.65,floors[0]),box(0,10,4.375,7,-18.11,-17.65,floors[1]),
      box(0,10,-4.375,-4,-18.11,-17.65,trims[0]),box(0,10,4,4.375,-18.11,-17.65,trims[1])]
    points=write_mesh('underground_switch_section',geometry)
    model('underground_switch_section',points,['underground_station_trackbed','underground_station_wall']+['underground_station_wall_2']*2+['underground_station_floor']*2+['underground_station_trim']*2)
    patches=[]
    for side in (-1,1):
        uv=projection(end[1],(1,2),lambda p,side=side:plane(p,0,0)and all(v[1]*side>=3.999 for v in p))
        y0,y1=(-7,-4)if side==-1 else(4,7)
        patches.append([([(0.005,y0,-17.65),(0.005,y0,-14.15),(0.005,y1,-14.15),(0.005,y1,-17.65)],(-1,0,0),uv)])
    points=write_mesh('underground_platform_end_fill',patches)
    model('underground_platform_end_fill',points,['underground_station_wall_2']*2)
print('Built original switch section and platform-end fillers with native station materials/UV projections')
