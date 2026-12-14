"""Regenerate the original flat, world-mapped deck finish mesh."""
from pathlib import Path
import struct
root=Path(__file__).resolve().parents[1]
points=[(0,0,0),(6,0,0),(6,4,0),(0,4,0)]
blob=b''.join(struct.pack('<3f',*p)for p in points)
# The base colour/normal/roughness sample is fixed in a clean native atlas island.
# Visible grain comes from the material's WORLD_XY operation, not stretched UVs.
blob+=struct.pack('<2f',.23,.465)*4
blob+=struct.pack('<3f',0,0,1)*4+struct.pack('<4f',1,0,0,1)*4
blob+=struct.pack('<6I',0,1,2,0,2,3)*4
(root/'content/elevated_deck_finish.msh.blob').write_bytes(blob)
