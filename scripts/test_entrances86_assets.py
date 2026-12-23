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
for file in [*content.glob("entrance_*.mdl"), *content.glob("entrance_*.mtl"), *content.glob("ulr90_*.mdl")]:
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


def mesh(name, half, far=False, materials=None):
    source = (content / (name + ".msh")).read_text()
    buf = (content / (name + ".msh.blob")).read_bytes()
    if far:
        assert len(buf) <= 256 * 1024, (name, len(buf))
    cursor = 0
    streams = []
    sizes = []
    counts = {}
    triangles = []
    arrays = {}
    channels = ['position','normal','uv0']
    if materials is None:
        materials = ['solid','glass'] if far else ['solid','glass','light']
    if 'light' in materials:
        channels.append('tangent')
    for key, offset, count, dim in re.findall(r"(position|normal|uv0|tangent)=\{offset=(\d+),count=(\d+)(?:,numComp=(\d+))?\}", source):
        offset, count = int(offset), int(count)
        assert cursor == offset and count > 0
        streams.append(key)
        sizes.append(count)
        cursor += count
        if dim:
            array = list(struct.iter_unpack("<"+dim+"f", buf[offset:cursor]))
            assert all(math.isfinite(x) for vertex in array for x in vertex)
            counts[key] = len(array)
            arrays[key] = array
            if key == 'tangent':
                assert dim == '4' and all(abs(math.dist(n[:3], (0,0,0))-1)<.001 and n[3] in (-1,1) for n in array)
            if key == "normal":
                assert all(abs(math.dist(n, (0, 0, 0))-1) < .001 for n in array)
            if key == "uv0":
                assert all(0 <= v <= 1 for uv in array for v in uv)
            if key == "position":
                points = array
                if half is None:
                    continue
                for axis in (0,1):
                    assert abs(max(abs(p[axis]) for p in points) - half) < .001
                # The street edge includes a 30 cm bevel across the whole front.
                for y,z in ((-half,.045),(-half+.30,.005)):
                    xs = [x for x,b,c in points if abs(b-y)<.001 and abs(c-z)<.001]
                    assert xs and min(xs)<=-half+.001 and max(xs)>=half-.001, (name,y,z)
        else:
            indices = list(struct.iter_unpack("<III", buf[offset:cursor]))
            assert all(max(i) < counts[key] for i in indices)
            if key == "normal":
                normals = indices
            if key == "tangent":
                for n,t in zip(normals,indices):
                    for a,b in zip(n,t):
                        assert abs(sum(u*v for u,v in zip(arrays["normal"][a],arrays["tangent"][b]))) < .001
            if key == "position":
                triangles.extend(tuple(points[i] for i in ids) for ids in indices)
    assert streams == channels * (len(materials)+1), name
    for start in range(len(channels), len(sizes), len(channels)):
        assert len(set(sizes[start:start+len(channels)])) == 1, (name, sizes)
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


def verify_lods(stem, half, mask_count):
    model = (content / (stem + ".mdl")).read_text()
    metadata, lods = model.split("lods=")
    assert re.findall(r'mode="DISCARD",type="PARALLEL",meshId="([^"]+)"', metadata) == [stem]*mask_count
    ranges = re.findall(r"visibleFrom=([\d.]+),visibleTo=([\d.]+)", lods)
    assert len(ranges) == 2
    (start, switch), (resume, end) = [[float(v) for v in interval] for interval in ranges]
    assert start == 0 < switch == resume < end == 1500
    prefix = "mrnickert_ultimate_metro::/"
    materials = [prefix+"entrance_solid.mtl", prefix+"entrance_glass.mtl"]
    for part, suffix in zip(lods.split("visibleFrom=")[1:], ("", "_lod1")):
        assert re.findall(r'name="([^"]+)"', part) == ["RootNode", stem], stem
        assert re.findall(r'mesh="([^"]+)"', part) == [prefix+stem+suffix+".msh"]
        assert re.findall(r'"([^"]+\.mtl)"', part) == materials+([] if suffix else [prefix+"entrance_light.mtl"])
    far = mesh(stem + "_lod1", half, far=True)
    near_bytes = (content / (stem+".msh.blob")).stat().st_size
    far_bytes = (content / (stem+"_lod1.msh.blob")).stat().st_size
    assert far_bytes < near_bytes
    print(f"PASS: {stem} continuous LODs, switch at {switch:g} m, {len(far)} far triangles, {far_bytes} bytes")
    return far


def clear_walks(name, triangles, paths):
    # Project each triangle that reaches pedestrian height onto the along-
    # and across-path axes. Conservative bounds include the ends of the path.
    obstacles = [t for t in triangles if max(p[2] for p in t) > .08 and min(p[2] for p in t) < 2]
    for x, y, a, b in paths:
        length = math.hypot(a-x, b-y)
        dx, dy = (a-x)/length, (b-y)/length
        for tri in obstacles:
            across = [(u-x)*dy-(v-y)*dx for u,v,_ in tri]
            if min(across) >= 1 or max(across) <= -1:
                continue
            along = [(u-x)*dx+(v-y)*dy for u,v,_ in tri]
            assert min(along) > length or max(along) < 0, (name, x, y, a, b, tri)


def check_plaza(triangles):
    # Matching 16 m beds at the two ends, with the rim at 48 cm.
    vertices = {(round(x,3),round(y,3),round(z,3)) for tri in triangles for x,y,z in tri}
    for side in (-1,1):
        for x in (-8,8):
            for y in (12.775,15.125):
                assert (x,side*y,.48) in vertices, (x,side*y)
    clear_walks("Plaza", triangles, [(-10.5,-16,-10.5,16),(10.5,-16,10.5,16),
                                    (-10.5,-.5,10.5,-.5),(-10.5,-7,-5,-7),(10.5,6,5,6)])


def check_hall(triangles):
    paths = [(13.5,-24,13.5,-13.5),(24,-13.5,13.5,-13.5),(12,-12,4,-12),
             (13.5,-13.5,8.5,-8.5),(8.5,-8.5,-8.5,-8.5)]
    for _ in range(4):
        clear_walks("Hall", triangles, paths)
        paths = [(-y,x,-b,a) for x,y,a,b in paths]


verify_lods("entrance_compact",8,1)
check_plaza(verify_lods("entrance_plaza",16,2))
check_hall(verify_lods("entrance_hall",24,4))
compact=mesh("entrance_compact",8)
plaza=mesh("entrance_plaza",16)
hall=mesh("entrance_hall",24)
check_plaza(plaza)
check_hall(hall)
print("PASS: matching Plaza planters and clear pedestrian corridors at both detail levels")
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
for mdl in content.glob("ulr90_*.mdl"):
    for i,part in enumerate(mdl.read_text().split("lods=")[1].split("visibleFrom=")[1:]):
        materials = re.findall(r'/entrance_(\w+)\.mtl"',part)
        name = re.search(r'/(ulr90_\w+)\.msh"',part)[1]
        if mdl.stem in ('ulr90_hall','ulr90_canopy','ulr90_sign') and i==0:
            assert 'light' in materials, mdl
        mesh(name,None,i>0,materials)
assert 'type="PHYSICAL_NRML_MAP_LIGHT"' in (content/'entrance_light.mtl').read_text()
print('PASS: all station mesh streams, material slots and indexed light tangents')
