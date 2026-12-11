"""New variable-layout checks. Existing tests/fixtures are never rewritten."""
from pathlib import Path
import subprocess,tempfile,zipfile,sys
root=Path(__file__).resolve().parents[1]
game=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
with tempfile.TemporaryDirectory(prefix='ulr-variable-')as tmp:
 with zipfile.ZipFile(game/'base/content/scripts.zip')as z:
  for name in ('laneutil','modulesutil','constructionutil'):
   Path(tmp,name+'.lua').write_bytes(z.read('scripts/construction/'+name+'.lua'))
 subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe','run','tests/test_native_underpass_crossing_crash.lua',tmp,*sys.argv[1:]],cwd=root,check=True)
