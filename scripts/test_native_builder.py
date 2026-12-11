from pathlib import Path
import argparse,subprocess,tempfile,os
p=argparse.ArgumentParser();p.add_argument('--baseline',type=Path);a=p.parse_args()
r=Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='ulr-native-builder-')as tmp:
 tmp=Path(tmp);result=tmp/'result.txt';runner=tmp/'runner.lua'
 runner.write_text('local ok,why=xpcall(function()assert(loadfile("tests/test_native_builder.lua"))()end,debug.traceback)\nlocal f=assert(io.open('+repr(str(result).replace('\\','/'))+',"w"));f:write(ok and "PASS"or tostring(why));f:close()\n')
 for stage in ('native','action','callback','full'):
  subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe','run',str(runner)],cwd=r,env={**os.environ,'ULR_SELECTION_STAGE':stage},check=True)
  text=result.read_text();assert text=='PASS',stage+': '+text
if a.baseline:
 allowed={'content/gui/catalog.lua','content/gui/replacement.script.lua','content/ulr_double_rail_test.con.lua','strings.json','credits.txt','scripts/package.py','scripts/check_ui.py','tests/test_native_light_rail.lua','tests/test_double_rail_preview.lua','README.md','CREDITS.md','docs/native-light-rail.md','docs/double-rail-preview-test.md'}
 checked=0
 for old in a.baseline.rglob('*'):
  if not old.is_file():continue
  name=old.relative_to(a.baseline).as_posix()
  if name.startswith('dist/')or name in allowed:continue
  assert (r/name).read_bytes()==old.read_bytes(),'Unrelated file changed: '+name
  checked+=1
 print('PASS:',checked,'baseline files unchanged, including station/API code and accepted native rail assets')
print('PASS: native Single/Double builder tests')
