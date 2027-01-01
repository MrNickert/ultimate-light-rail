"""Validate and package the current publication assets. No files are uploaded."""
from pathlib import Path
import hashlib, json, re, struct, zipfile
root=Path(__file__).resolve().parents[1]
pub=root/'publication'
CORE_VERSION='2.5.0'
# Creator Hub downloads are built and published separately.
fields=json.loads((pub/'modio-fields.json').read_text(encoding='utf-8'))
mod=json.loads((root/'mod.json').read_text(encoding='utf-8'))
info=json.loads((root/'_metadata/modinfo.json').read_text(encoding='utf-8'))
assert fields['modId']==mod['modId']=='mrnickert_ultimate_metro' and fields['revision']==mod['revision']==140
assert fields['name']==info['name'] and fields['summary']==info['summary'] and len(info['summary'])<=100
assert fields['version']==CORE_VERSION and info['url']==fields['homepage']
assert fields['primaryFile']==f'ultimate-light-rail-{CORE_VERSION}.zip'
assert fields['tags']==info['tags']==['Script Mod','Tram','Road Station','Road Construction','Depot']
assert fields['galleryImages']==[f'_metadata/{n}.png' for n in range(1,5)]
md=(pub/'modio-description.md').read_text(encoding='utf-8')
web=(pub/'modio-description.html').read_text(encoding='utf-8')
assert 'backward compatible' in md and '1925' in md and 'approachFences' not in md
assert '<script' not in web and 'api-overview.png' in web
assert 'illustrative promotional artwork' in web
for image in re.findall(r'<img src="[^"]+/([^/" ]+)"',web): assert (pub/'media'/image).is_file(),image
native=(root/'_metadata/description.html').read_text(encoding='utf-8')
assert '<' not in native and len(native)<2000, 'Native copy stays concise and tag-free'
assert native==(pub/'modhub-description.html').read_text(encoding='utf-8')
provenance=json.loads((pub/'media-provenance.json').read_text(encoding='utf-8'))
for name in ['cover.png','api-overview.png','gameplay-elevated.png','gameplay-fenced-crossing.png']:
 data=(pub/'media'/name).read_bytes()
 assert hashlib.sha256(data).hexdigest()==provenance[name]['sha256'],name
for name in ['cover.png','api-overview.png']:
 data=(pub/'media'/name).read_bytes()
 assert data[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack_from('>II',data,16)==(1920,1080)
gallery={'0.png':'cover.png','1.png':'cover.png','2.png':'api-overview.png','3.png':'gameplay-elevated.png','4.png':'gameplay-fenced-crossing.png'}
assert {p.name for p in (root/'_metadata').glob('*.png')}==set(gallery)
for target,source in gallery.items(): assert (root/'_metadata'/target).read_bytes()==(pub/'media'/source).read_bytes()
assert (pub/'landing/index.html').is_file() and (pub/'modio-preview.html').is_file()
names=[f'ultimate-light-rail-{CORE_VERSION}.zip']
for name in names:
 with zipfile.ZipFile(root/'dist'/name) as z:
  assert z.testzip() is None
  if name==names[0]:
   for file in ['mod.json','strings.json','credits.txt','_metadata/modinfo.json','_metadata/description.html',*[f'_metadata/{n}.png' for n in range(5)],'content/gui/native_construction.lua','content/gui/additive_line_filter.lua','content/gui/light_rail_line_filter.tga','content/passenger_crossing_util.lua','content/station_api_v1.lua','content/station_api_v2.lua','content/station_v2_double.street_template.lua','content/gui/ulr_builder/planner.lua','content/station_profile.lua']:
    assert z.read(mod['modId']+'/'+file)==(root/file).read_bytes(),'Rebuild the core package first: '+file
checksums=''.join(hashlib.sha256((root/'dist'/n).read_bytes()).hexdigest()+'  '+n+'\n' for n in names)
prefix=f'ultimate-light-rail-modio-upload-{CORE_VERSION}/'
out=root/f'dist/ultimate-light-rail-modio-upload-{CORE_VERSION}.zip'
# Only publication deliverables belong in the upload bundle. In particular,
# local staging backups, diagnostic files and older archives must never enter it.
publication_files=set('''api-presentation-snippets.lua Apply-Staging-Update.ps1
capacity-update-changelog.txt interchange-update-changelog.txt
maintenance-update-changelog.txt media-provenance.json modhub-description.html
modio-description.html modio-description.md modio-fields.json modio-preview.html
README.md release-notes.md screenshots-needed.md summary.txt'''.split())
changelog=f'ulr-{CORE_VERSION}-changelog.txt'
assert (pub/changelog).read_text(encoding='utf-8').strip(), 'Missing release changelog'
publication_files.add(changelog)
publication_files.update('media/'+n for n in '''api-components.png api-contract.png
api-overview.png cover.png gameplay-component-kit.png gameplay-elevated-daylight.png
gameplay-elevated.png gameplay-fenced-crossing.png gameplay-interchange-settings.png
gameplay-station-settings.png gameplay-station-variants.png'''.split())
publication_files.update('landing/'+n for n in
 ['api-components.html','api-contract.html','README.md','boards.css'])
with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED) as z:
 # Keep the web app and its separate creator downloads outside the upload bundle.
 z.writestr(prefix+'landing/index.html',
            '<!doctype html><html lang="en"><meta charset="utf-8"><title>ULR Creator Hub</title>'
            '<a href="https://mrnickert.github.io/ultimate-light-rail/landing/">Open the ULR Creator Hub</a></html>')
 for name in sorted(publication_files):z.write(pub/name,prefix+name)
 for n in names:z.write(root/'dist'/n,prefix+'downloads/'+n)
 z.writestr(prefix+'downloads/SHA256SUMS.txt',checksums)
with zipfile.ZipFile(out) as z:assert z.testzip() is None
print(out)
print(f"PASS: core-only {CORE_VERSION}/revision {mod['revision']}; approved tags, artwork, source provenance, native copy, API promise and download integrity. SDK/example archives are not included. In-game validation remains separate.")
