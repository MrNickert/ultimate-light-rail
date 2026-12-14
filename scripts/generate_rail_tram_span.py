"""Original thin tram support wire in the native 5 m multi-girder frame."""
from pathlib import Path
import struct
root=Path(__file__).resolve().parents[1]/'content'
faces=[
 ((0,0,-1),[(-2.5,-.0125,5.1875),(-2.5,.0125,5.1875),(2.5,.0125,5.1875),(2.5,-.0125,5.1875)]),
 ((0,0,1),[(-2.5,-.0125,5.2125),(2.5,-.0125,5.2125),(2.5,.0125,5.2125),(-2.5,.0125,5.2125)]),
 ((0,-1,0),[(-2.5,-.0125,5.1875),(2.5,-.0125,5.1875),(2.5,-.0125,5.2125),(-2.5,-.0125,5.2125)]),
 ((0,1,0),[(-2.5,.0125,5.1875),(-2.5,.0125,5.2125),(2.5,.0125,5.2125),(2.5,.0125,5.1875)]),
 ((-1,0,0),[(-2.5,-.0125,5.1875),(-2.5,-.0125,5.2125),(-2.5,.0125,5.2125),(-2.5,.0125,5.1875)]),
 ((1,0,0),[(2.5,-.0125,5.1875),(2.5,.0125,5.1875),(2.5,.0125,5.2125),(2.5,-.0125,5.2125)]),
]
positions=[p for _,points in faces for p in points]
uv=[(0,0),(1,0),(1,1),(0,1)]*6
normals=[n for n,_ in faces for _ in range(4)]
tangents=[(0,1,0,1)if n[0]else(1,0,0,1)for n in normals]
indices=[i*4+j for i in range(6)for j in [0,1,2,0,2,3]]
blob=b'';attrs={}
for name,data in [('position',positions),('uv0',uv),('normal',normals),('tangent',tangents)]:
 block=b''.join(struct.pack('<'+'f'*len(v),*v)for v in data)
 attrs[name]=(len(block),len(data[0]),len(blob));blob+=block
indexdata={}
for name in attrs:
 block=struct.pack('<36I',*indices);indexdata[name]=(len(block),len(blob));blob+=block
(root/'ulr_rail_tram_span.msh.blob').write_bytes(blob)
sub=','.join(f'{k}={{count={n},offset={o}}}'for k,(n,o)in indexdata.items())
vertex=','.join(f'{k}={{count={n},numComp={c},offset={o}}}'for k,(n,c,o)in attrs.items())
(root/'ulr_rail_tram_span.msh').write_text('function data()return{subMeshes={{indices={'+sub+'}}},vertexAttr={'+vertex+'}}end\n')
