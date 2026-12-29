"""Exercise native Lua construction helpers from the installed game, without shipping them."""
from pathlib import Path
import argparse
import re
import struct
import subprocess
import tempfile
import zipfile
import statistics

parser = argparse.ArgumentParser()
parser.add_argument('--game', type=Path, default=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3'))
parser.add_argument('--teal', default=r'C:\Program Files\Teal\0.24.8\tl.exe')
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
# Validate native resources against the installed archives, without extracting assets.
content = args.game / 'base/content'
resources = set()
for package in content.rglob('*.zip'):
    prefix = package.parent.relative_to(content).as_posix()
    with zipfile.ZipFile(package) as archive:
        for name in archive.namelist():
            resources.add((prefix + '/' + name).removeprefix('./'))
for file in (root / 'content').rglob('*'):
    if file.suffix not in ('.lua', '.mdl', '.msh'):
        continue
    source = file.read_text(encoding='utf-8')
    if file == root / 'content/station_power.street.lua':
        # Resolve the tram helper's literal calls before checking static resources.
        prefix = 'infrastructure/street/tram/mat/new_medium_tram_'
        expression = f'"::/{prefix}"..material..".mtl"'
        if expression in source:
            materials = set(re.findall(r'''\btram\(\s*["']([^"']+)["']\s*\)''', source))
            assert materials == {'paving', 'track'}, (file.name, materials)
            for material in materials:
                path = prefix + material + '.mtl'
                assert path in resources, (file.name, path)
            source = source.replace(expression, '')
    if file == root / 'content/gui/catalog.lua':
        # This retired menu alias is only compared, never loaded from an archive.
        source = source.replace('def.resName=="::/trainstation_mrnickert_ultimate_metro__/ulr_n01.street_template"', '')
    for resource in re.findall(r'''["']::/([^"'@\n]+)["']''', source):
        candidates = (resource, resource + '.lua', resource + '.tl', resource.removesuffix('.tga') + '@2x.tga')
        assert any(candidate in resources for candidate in candidates), (file.name, resource)
for texture in (root / 'content/ui').glob('*.tga'):
    data = texture.read_bytes()
    width, height, depth = struct.unpack_from('<HHB', data, 12)
    assert (width, height) == ((720, 405) if '_preview' in texture.name else (120, 75))
    assert data[:3] == b'\x00\x00\x02' and depth == 32 and data[17] in (8, 40), texture.name
    pixel_end = 18 + width * height * 4
    if len(data) != pixel_end:
        # The fence artwork has a TGA 2.0 extension and footer, with no auxiliary tables.
        assert len(data) == pixel_end + 495 + 26, texture.name
        extension, developer, signature = struct.unpack_from('<II18s', data, -26)
        assert signature == b'TRUEVISION-XFILE.\x00' and developer == 0, texture.name
        assert extension == pixel_end and struct.unpack_from('<H', data, extension)[0] == 495, texture.name
        assert struct.unpack_from('<III', data, extension + 482) == (0, 0, 0), texture.name
    alpha = data[21:pixel_end:4]
    assert min(alpha) == 0 and max(alpha) == 255, (texture.name, 'requires real transparent background and opaque station')
    for x, y in ((0, 0), (width-1, 0), (0, height-1), (width-1, height-1)):
        assert alpha[y * width + x] == 0, (texture.name, 'opaque corner')
# Original decal mesh: validate float/index buffers, upward winding and safe UVs.
blob = (root / 'content/tram_ribbon.msh.blob').read_bytes()
assert len(blob) == 288
positions = [struct.unpack_from('<3f', blob, i * 12) for i in range(4)]
assert all(point[2] == 0 for point in positions)
for offset in (192, 216, 240, 264):
    assert all(index < 4 for index in struct.unpack_from('<6I', blob, offset))
a, b, c = positions[:3]
assert (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]) > 0
assert 1.88 < positions[2][1]-positions[1][1] < 1.89
paving = (root / 'content/elevated_paving.msh.blob').read_bytes()
assert len(paving)==288
assert [struct.unpack_from('<3f',paving,i*12) for i in range(4)] == [(0,0,0),(3,0,0),(3,3,0),(0,3,0)]
assert [struct.unpack_from('<2f',paving,48+i*8) for i in range(4)] == [(0,0),(1,0),(1,1),(0,1)]
for offset in (192,216,240,264):
    assert struct.unpack_from('<6I',paving,offset)==(0,1,2,0,2,3)
with zipfile.ZipFile(content / 'stations/rail.zip') as archive:
    native_floor = archive.read('rail/era_c/msh/perron_5_lod0.msh.blob')
    floor_indices = struct.unpack_from('<6I', native_floor, 1116)
    floor_points = [struct.unpack_from('<3f', native_floor, i*12) for i in floor_indices]
    assert all(abs(point[2]-1.1)<1e-5 for point in floor_points), 'Verify native floor used by 20m adapter'
# Rigid closed concrete: actual vertices/triangles, winding, normals, UVs.
concrete = (root / 'content/elevated_concrete.msh.blob').read_bytes()
assert len(concrete) == 1728
points = [struct.unpack_from('<3f', concrete, i*12) for i in range(24)]
normals = [struct.unpack_from('<3f', concrete, 480+i*12) for i in range(24)]
indices = struct.unpack_from('<36I', concrete, 1152)
for offset in (1152,1296,1440,1584):
    assert struct.unpack_from('<36I',concrete,offset) == indices
assert max(indices)<24
edges = {}
volume = 0
for i in range(0,36,3):
    ia,ib,ic = indices[i:i+3]
    a,b,c = points[ia],points[ib],points[ic]
    u = [b[k]-a[k] for k in range(3)]
    v = [c[k]-a[k] for k in range(3)]
    cross = (u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
    assert sum(cross[k]*normals[ia][k] for k in range(3))>0
    volume += sum(a[k]*(b[(k+1)%3]*c[(k+2)%3]-b[(k+2)%3]*c[(k+1)%3]) for k in range(3))/6
    for p,q in ((a,b),(b,c),(c,a)):
        edge=tuple(sorted((p,q)));edges[edge]=edges.get(edge,0)+1
assert all(n==2 for n in edges.values()), 'concrete must be a closed mesh'
assert abs(volume-6*4*2.4)<1e-4
for i in range(24):
    u,v=struct.unpack_from('<2f',concrete,288+i*8)
    assert .05<u<.41 and .04<v<.86
print('PASS: rigid closed concrete mesh, all six faces/normals, signed volume and native atlas UV region.', flush=True)
print('PASS: native resource references, transparent UI textures and original tram-ribbon vertex/index buffers.', flush=True)
with tempfile.TemporaryDirectory(prefix='metro-native-test-') as temp:
    with zipfile.ZipFile(content / 'infrastructure/street.zip') as archive:
        native_tram = Path(temp, 'native_tram.lua')
        native_tram.write_bytes(archive.read('street/tram/tram_new.street_template.lua'))
    subprocess.run([args.teal, 'run', 'tests/test_fenced_track.lua', str(native_tram)], cwd=root, check=True)
    with zipfile.ZipFile(args.game / 'base/content/scripts.zip') as archive:
        for name in ('laneutil', 'modulesutil', 'constructionutil'):
            Path(temp, name + '.lua').write_bytes(archive.read('scripts/construction/' + name + '.lua'))
    with zipfile.ZipFile(content / 'assets/streets.zip') as archive:
        for name in ('street_light_eu_c', 'tram_pole_crossbar'):
            Path(temp, name + '.mdl').write_bytes(archive.read('streets/' + name + '.mdl'))
        # Clearance must include the transverse support arm, not only the
        # longitudinal contact wire. Read the actual installed native mesh.
        mesh = archive.read('streets/msh/lod_0_pole_crossbar.msh').decode()
        position = re.search(r'position\s*=\s*\{\s*count\s*=\s*(\d+),\s*numComp\s*=\s*3,\s*offset\s*=\s*(\d+)',
                             mesh[mesh.index('vertexAttr'):])
        assert position, 'native pole vertex format changed'
        count, offset = map(int, position.groups())
        assert count % 12 == 0
        blob = archive.read('streets/msh/lod_0_pole_crossbar.msh.blob')
        vertices = [struct.unpack_from('<3f', blob, offset+i) for i in range(0, count, 12)]
        arm = [p for p in vertices if 6.5-2.645 <= 9.8-p[1]*7.3/3.13368 <= 6.5+2.645]
        assert arm, 'native pole has no arm vertices above the platform'
        min_arm_z = min(p[2] for p in arm)
        tip_y=max(p[1] for p in vertices)
        arm_center=statistics.median(p[2] for p in vertices if abs(p[1]-tip_y)<1e-5)
        assert min_arm_z > 4.385+0.5, 'native-height arm must clear the reference roof'
        assert min_arm_z*0.75 < 4.385, '75% surface mast does not establish canopy clearance'
        Path(temp, 'tram_pole_clearance.lua').write_text('return {minArmZ=%.17g,armCenterZ=%.17g,armUnderZ=%.17g}\n' % (min_arm_z,arm_center,min_arm_z))
    subprocess.run([args.teal, 'run', 'tests/test_underground.lua', temp], cwd=root, check=True)
