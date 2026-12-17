"""Verify station mesh buffers, material references and tread elevations independently of Lua routes."""
from pathlib import Path
import argparse
import math
import re
import struct
import zipfile

content = Path(__file__).resolve().parents[1] / "content"
parser = argparse.ArgumentParser()
parser.add_argument("--game", type=Path, default=Path(r"C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3"))
args = parser.parse_args()
for file in [*content.glob("entrance_*.mdl"), *content.glob("entrance_*.mtl")]:
    for ref in re.findall(r'mrnickert_ultimate_metro::/([^"]+)', file.read_text()):
        assert (content / ref).is_file(), ref
        if ref.endswith(".dds"):
            assert (content / ref).read_bytes()[:4] == b"DDS ", ref
with zipfile.ZipFile(args.game / "base/content/assets/vegetation/trees.zip") as native:
    trees = set(re.findall(r'::/assets/vegetation/([^"]+)', (content/"entrance_green.lua").read_text()))
    assert trees and trees.issubset(native.namelist()), trees-set(native.namelist())
with zipfile.ZipFile(args.game / "base/content/stations/shared.zip") as native:
    paving = native.read("shared/industry_floor_high_priority.gtex.lua").decode()
    assert "asphalt_01.tmat" in paving and "sand_02.tmat" not in paving


def mesh(name, half):
    source = (content / (name + ".msh")).read_text()
    buf = (content / (name + ".msh.blob")).read_bytes()
    cursor = 0
    counts = {}
    triangles = []
    for key, offset, count, dim in re.findall(r"(position|normal|uv0)=\{offset=(\d+),count=(\d+)(?:,numComp=(\d+))?\}", source):
        offset, count = int(offset), int(count)
        assert cursor == offset
        cursor += count
        if dim:
            array = list(struct.iter_unpack("<"+dim+"f", buf[offset:cursor]))
            assert all(math.isfinite(x) for vertex in array for x in vertex)
            counts[key] = len(array)
            if key == "position":
                points = array
                for axis in (0,1):
                    assert abs(max(abs(p[axis]) for p in points) - half) < .001
                # The street edge includes a 30 cm bevel across the whole front.
                for y,z in ((-half,.045),(-half+.30,.005)):
                    xs = [x for x,b,c in points if abs(b-y)<.001 and abs(c-z)<.001]
                    assert xs and min(xs)<=-half+.001 and max(xs)>=half-.001, (name,y,z)
        else:
            indices = list(struct.iter_unpack("<III", buf[offset:cursor]))
            assert all(max(i) < counts[key] for i in indices)
            if key == "position":
                triangles.extend(tuple(points[i] for i in ids) for ids in indices)
    assert cursor == len(buf) and triangles
    return triangles


def flight(triangles, x, y, z, dx, dy, run, rise):
    candidates = []
    for tri in triangles:
        if max(p[2] for p in tri) > z+.01 or min(p[2] for p in tri) < z-rise-.1:
            continue
        if min(p[2] for p in tri)!=max(p[2] for p in tri):
            continue
        local = [((a-x)*dx+(b-y)*dy,(b-y)*dx-(a-x)*dy) for a,b,_ in tri]
        if min(v for _,v in local)<=0<=max(v for _,v in local):
            candidates.append((local,tri[0][2]))
    steps = round(run/.36)
    for i in range(steps+1):
        u = (i+.5)*run/steps if i<steps else run+.5
        target = z-rise*min(i+1,steps)/steps
        hits = []
        for plane,height in candidates:
            sides = [(b[0]-a[0])*(-a[1])-(b[1]-a[1])*(u-a[0]) for a,b in zip(plane,plane[1:]+plane[:1])]
            if max(sides)-min(sides)>1e-8 and (min(sides)>=-1e-6 or max(sides)<=1e-6):
                hits.append(height)
        assert hits and abs(max(hits)-target)<.01, (x,y,z,i,hits,target)
    return steps+1


compact=mesh("entrance_compact",8)
plaza=mesh("entrance_plaza",16)
hall=mesh("entrance_hall",24)
hits=flight(compact,0,-5,0,0,1,9,3.75)
hits+=flight(plaza,-5,-7,0,1,0,9,3.75)
hits+=flight(plaza,5,6,0,-1,0,9,3.75)
x,y,dx,dy=4,-12,-1,0
for _ in range(4):
    hits+=flight(hall,x,y,0,dx,dy,7,2.85)
    x,y,dx,dy=-y,x,-dy,dx
hits+=flight(hall,-3,-4,-2.85,0,1,7,2.85)
hits+=flight(hall,3,4,-2.85,0,-1,7,2.85)
print(f"PASS: 3 entrance meshes and materials, native vegetation references, {hits} tread and landing samples on 9 flights")
