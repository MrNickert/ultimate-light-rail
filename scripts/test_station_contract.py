"""Compare complete and functional station output with the released ULR 2.3.2 contract."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import zipfile

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--game', type=Path, default=Path(r'C:\Program Files (x86)\Steam\steamapps\common\Transport Fever 3'))
parser.add_argument('--teal', default=r'C:\Program Files\Teal\0.24.8\tl.exe')
args = parser.parse_args()
fixture = root / 'tests/fixtures/stations-2.3.2.json'
baseline = json.loads(fixture.read_text(encoding='utf-8'))
if (baseline['sourceCommit'] != 'c263dba284177390477c5892f2033e4a37f441ac'
        or baseline['version'] != '2.3.2' or baseline['revision'] != 135
        or baseline['functionalExcludes'] != 'subconstructions[*].models only'
        or len(baseline['full']) != 72 or baseline['full'].keys() != baseline['functional'].keys()):
    raise SystemExit(f'Unexpected station contract source or coverage in {fixture}')

# Raw mode bypasses the historical snap and terrain adjustments. The two
# older fixture sets remain intact for comparisons with their original builds.
with tempfile.TemporaryDirectory(prefix='ulr-contract-') as tmp:
    temp = Path(tmp)
    with zipfile.ZipFile(args.game / 'base/content/scripts.zip') as archive:
        for name in ('laneutil', 'modulesutil', 'constructionutil'):
            (temp / (name + '.lua')).write_bytes(archive.read('scripts/construction/' + name + '.lua'))
    output = temp / 'results'
    output.mkdir()
    subprocess.run([args.teal, 'run', 'tests/test_underground.lua', str(temp), str(output), 'raw'],
                   cwd=root, check=True)
    failures = [f'{f.stem}: {f.read_text(encoding="utf-8")}' for f in sorted(output.glob('*.error'))]
    for group, ext in [('full', 'txt'), ('functional', 'functional')]:
        expected = baseline[group]
        actual = {f.stem: hashlib.sha256(f.read_bytes()).hexdigest() for f in output.glob('*.' + ext)}
        for name in sorted(expected.keys() | actual.keys()):
            if actual.get(name) != expected.get(name):
                failures.append(f'{name} [{group}] expected {expected.get(name, "absent")}, '
                                f'got {actual.get(name, "missing")}')

if failures:
    raise SystemExit('Station contract failures against 2.3.2 (placement-type-length-fence, '
                     'defaults or legacy script). Full includes models. Functional omits models only.\n'
                     + '\n'.join(failures))
print('PASS: 72 complete and 72 functional raw outputs match ULR 2.3.2, including snap and terrain. '
      'Costs, capacities, terminal references and pedestrian access checked.')
