"""Regenerate station-only ballast meshes from the ULR box (no game assets)."""
import hashlib
from pathlib import Path
import struct

content = Path(__file__).resolve().parents[1] / 'content'
descriptor = (content / 'elevated_concrete.msh').read_bytes()
original = (content / 'elevated_concrete.msh.blob').read_bytes()
# Positions, face order, normals, tangents, and separate UV indices are fixed.
if hashlib.sha256(original).hexdigest() != '413950435324ea78cedca5fca087b853ffb7a2516371a68991da54bc0d445bb1':
    raise ValueError('The source mesh changed; review its layout before regenerating.')

for part, width, origin in [
    ('left', .8, 0), ('bed_3', 3, .8), ('bed_8', 8, .8),
    ('right_3', .8, 3.8), ('right_8', .8, 8.8)
]:
    mesh = bytearray(original)
    for i in range(24):
        x, y, z = struct.unpack_from('<3f', original, i * 12)
        x, y, z = x * 10 / 6, origin + y * width / 4, z * .52 / 2.4
        # The top uses one 36 m texture field across all three pieces.
        # Other faces preserve the source tangent and bitangent directions.
        u, v = [(x, y), (x, -y), (x, z), (-x, z), (-y, z), (y, z)][i // 4]
        struct.pack_into('<2f', mesh, 288 + 8*i, u / 36, v / 36)
    name = 'station_power_' + part + '.msh'
    (content / name).write_bytes(descriptor)
    (content / (name + '.blob')).write_bytes(mesh)
