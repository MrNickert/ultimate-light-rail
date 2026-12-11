from pathlib import Path
import argparse,subprocess,tempfile
p=argparse.ArgumentParser();p.add_argument('--baseline',type=Path);a=p.parse_args()
r=Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory(prefix='ulr-native-builder-')as tmp:
 tmp=Path(tmp);result=tmp/'result.txt';runner=tmp/'runner.lua'
 runner.write_text('local ok,why=xpcall(function()assert(loadfile("tests/test_native_builder.lua"))();os.exit=function(code)assert(code==0,"upstream test failure")end;assert(loadfile("tests/test_parallelism_geometry.lua"))();assert(loadfile("tests/test_parallelism_chain.lua"))();arg={"5.2"};assert(loadfile("tests/test_native_light_rail.lua"))()end,debug.traceback)\nlocal f=assert(io.open('+repr(str(result).replace('\\','/'))+',"w"));f:write(ok and "PASS"or tostring(why));f:close()\n')
 subprocess.run([r'C:\Program Files\Teal\0.24.8\tl.exe','run',str(runner)],cwd=r,check=True)
 text=result.read_text();assert text=='PASS',text
if a.baseline:
 allowed={'content/gui/catalog.lua','content/gui/replacement.script.lua','content/ulr_double_rail_test.con.lua','strings.json','credits.txt','scripts/package.py','scripts/check_ui.py','tests/test_native_light_rail.lua','tests/test_double_rail_preview.lua','README.md','CREDITS.md','docs/native-light-rail.md','docs/double-rail-preview-test.md','content/ulr_rail_profile.lua','content/ulr_rail_style.lua'}
 checked=0
 for old in a.baseline.rglob('*'):
  if not old.is_file():continue
  name=old.relative_to(a.baseline).as_posix()
  if name.startswith('dist/')or name in allowed:continue
  assert (r/name).read_bytes()==old.read_bytes(),'Unrelated file changed: '+name
  checked+=1
 print('PASS:',checked,'baseline files unchanged, including unchanged station/API code; rail profile/style updates explicitly scoped')
print('PASS: native Single/Double builder tests')
