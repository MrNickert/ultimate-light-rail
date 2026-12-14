from pathlib import Path
import argparse,re,statistics,struct,subprocess,tempfile,zipfile
p=argparse.ArgumentParser();p.add_argument('--baseline',type=Path)
p.add_argument('--game',type=Path,default=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3'))
a=p.parse_args()
r=Path(__file__).resolve().parents[1]
# Derive the reference independently from the installed native mesh, rather than
# feeding the production catenaryBase value back into its own assertion.
with zipfile.ZipFile(a.game/'base/content/assets/streets.zip') as archive:
 mesh='streets/msh/lod_0_pole_crossbar.msh'
 descriptor=archive.read(mesh).decode().split('vertexAttr =')[1]
 count,offset=map(int,re.search(r'position\s*=\s*\{\s*count\s*=\s*(\d+),\s*numComp\s*=\s*3,\s*offset\s*=\s*(\d+)',descriptor).groups())
 blob=archive.read(mesh+'.blob')
 points=[struct.unpack_from('<3f',blob,i) for i in range(offset,offset+count,12)]
 tip_y=max(point[1] for point in points)
 arm_height=statistics.median(point[2] for point in points if abs(point[1]-tip_y)<1e-5)
with tempfile.TemporaryDirectory(prefix='ulr-native-builder-')as tmp:
 tmp=Path(tmp);result=tmp/'result.txt';runner=tmp/'runner.lua'
 runner.write_text('local ok,why=xpcall(function()assert(loadfile("tests/test_native_builder.lua"))();os.exit=function(code)assert(code==0,"upstream test failure")end;assert(loadfile("tests/test_parallelism_geometry.lua"))();assert(loadfile("tests/test_parallelism_chain.lua"))();arg={'+repr(arm_height)+'};assert(loadfile("tests/test_native_light_rail.lua"))()end,debug.traceback)\nlocal f=assert(io.open('+repr(str(result).replace('\\','/'))+',"w"));f:write(ok and "PASS"or tostring(why));f:close()\n')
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
print(f'PASS: native Single/Double builder tests; native tram arm reference {arm_height:.6f} m')
