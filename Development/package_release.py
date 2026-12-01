"""Reproducible installable ZIP from the repository root."""
from pathlib import Path
import re
import zipfile

ROOT = Path(__file__).resolve().parent.parent
toc = (ROOT / 'SirusSpotlight.toc').read_text(encoding='utf-8')
version = re.search(r'^## Version: (\d+\.\d+\.\d+)$', toc, re.M)
if not version:
    raise SystemExit('Missing valid Version in TOC')
version = version.group(1)
core = (ROOT / 'Core.lua').read_text(encoding='utf-8')
if f'SP.version = "{version}"' not in core:
    raise SystemExit('Version mismatch')
files = [ROOT / x for x in ('SirusSpotlight.toc', 'README.txt', 'CHANGELOG.txt')]
files.extend(ROOT / line.strip() for line in toc.splitlines() if line.strip() and not line.startswith('#'))
files.extend(sorted((ROOT / 'Media').glob('*.tga')))
out = ROOT / 'dist' / f'SirusSpotlight_{version}.zip'
out.parent.mkdir(exist_ok=True)
with zipfile.ZipFile(out, 'w', compression=zipfile.ZIP_DEFLATED) as z:
    for p in sorted(set(files)):
        info = zipfile.ZipInfo('SirusSpotlight/' + p.relative_to(ROOT).as_posix(), (2020,1,1,0,0,0))
        info.compress_type = zipfile.ZIP_DEFLATED
        info.external_attr = 0o644 << 16
        z.writestr(info, p.read_bytes())
with zipfile.ZipFile(out) as z:
    assert z.testzip() is None
print(out)
