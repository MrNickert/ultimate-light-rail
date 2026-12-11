"""Compare current complete default/legacy output to a frozen pre-change checkout."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import argparse,hashlib,json,subprocess,tempfile,zipfile
p=argparse.ArgumentParser()
p.add_argument('--baseline',required=True,type=Path)
p.add_argument('--report',type=Path)
a=p.parse_args()
root=Path(__file__).resolve().parents[1]
baseline=a.baseline.resolve()
assert baseline!=root and (baseline/'tests/station_contract_snapshot.lua').is_file()
game=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3')
with tempfile.TemporaryDirectory(prefix='ulr-parity-')as tmp:
 tmp=Path(tmp)
 with zipfile.ZipFile(game/'base/content/scripts.zip')as z:
  for name in ('laneutil','modulesutil','constructionutil'):(tmp/(name+'.lua')).write_bytes(z.read('scripts/construction/'+name+'.lua'))
 def generate(repo,name):
  out=tmp/name;out.mkdir()
  subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe','run','tests/test_underground.lua',str(tmp),str(out)],cwd=repo,check=True)
  return {f.name:hashlib.sha256(f.read_bytes()).hexdigest()for f in out.glob('*.txt')}
 with ThreadPoolExecutor(max_workers=2)as pool:
  old=pool.submit(generate,baseline,'baseline');new=pool.submit(generate,root,'current')
  before,after=old.result(),new.result()
 assert len(before)==len(after)==72
 changed=[name for name in before if before[name]!=after.get(name)]
 assert not changed,'Existing station output changed: '+', '.join(changed)
 report={'baseline':str(baseline),'complete_station_outputs':72,'identical':True,'sha256':after}
 if a.report:a.report.write_text(json.dumps(report,indent=2)+'\n')
 print('PASS: all 72 complete default/legacy station results are byte-for-byte identical to the frozen pre-change checkout.')
