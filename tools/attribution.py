# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
"""Verify attribution and the git index, or refresh the inventory after review."""
import hashlib
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
MARK = "Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data."
MANIFEST = 'NOX-SHA256.tsv'
C = {'.c','.h','.inc','.m','.x','.swift','.ts','.tsx','.js','.jsx','.cjs','.mjs','.go','.mod','.jsonc','.cpp'}
HASH = {'.py','.sh','.service','.timer','.path','.conf','.toml','.tsv','.yml','.yaml'}
XML = {'.md','.html','.svg','.plist'}

def style(name):
    p = Path(name)
    if name.startswith(('patcher/vendor/', 'server/edge-glass/src/components/liquid-glass/')) or p.name in {
        'LICENSE.liquid-glass','liquid-glass-license.txt','liquid-glass-engine.js'}:
        return 'third-party'
    if name in {'server/tgcloud/dist/glass/mail.js','server/tgcloud/dist/glass/hub-ui.js',
                'server/vps/site/nosociety-controls.js','server/vps/site/nosociety-controls.css'}:
        return 'bundle'
    if p.suffix in C or name=='src/KyoTok.plist':return '// '+MARK
    if p.suffix in HASH or p.name in {'Makefile','.gitignore','.gitattributes','CODEOWNERS'} or p.name.endswith('.yaml.example'):return '# '+MARK
    if p.suffix in XML:return '<!-- '+MARK+' -->'
    if p.suffix=='.css':return '/* '+MARK+' */'
    return 'data'

def files():
    lines = subprocess.check_output(['git','ls-files','--stage','-z'],cwd=ROOT).split(b'\0')
    with subprocess.Popen(['git','cat-file','--batch'],cwd=ROOT,stdin=subprocess.PIPE,stdout=subprocess.PIPE) as git:
        for record in lines:
            if not record:continue
            meta,raw=record.split(b'\t',1)
            mode,oid,stage=meta.split()
            name=raw.decode()
            if mode not in (b'100644',b'100755') or stage!=b'0' or any(c in name for c in '\t\r\n'):
                raise ValueError(f'Unsupported entry {name!r}')
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
            if name==MANIFEST:continue
            git.stdin.write(oid+b'\n')
            git.stdin.flush()
            _,kind,length=git.stdout.readline().split()
            if kind!=b'blob':raise ValueError(name)
            content=git.stdout.read(int(length))
            if git.stdout.read(1)!=b'\n':raise ValueError(name)
            yield name,content
        git.stdin.close()

def main():
    report=['# '+MARK,'sha256\tattribution\tpath']
    count=0
    for name,data in files():
        marker=style(name)
        if MARK in marker:
            lines=data.decode('utf-8-sig').rstrip().splitlines()
            marks=[i for i,line in enumerate(lines) if line.strip()==marker]
            if len(marks)!=3 or marks[0]>2 or marks[-1]!=len(lines)-1 or (len(lines)>8 and not marks[0]+1<marks[1]<marks[-1]-1):
                raise SystemExit('Check three author notices in '+name)
            marker='inline'
            count+=1
        report.append(f'{hashlib.sha256(data).hexdigest()}\t{marker}\t{name}')
    report.insert(max(2,len(report)//2),'# '+MARK)
    report.append('# '+MARK)
    payload=('\n'.join(report)+'\n').encode()
    if sys.argv[1:]==['--write']:
        (ROOT/MANIFEST).write_bytes(payload)
    elif sys.argv[1:]:
        raise SystemExit('usage: python tools/attribution.py [--write]')
    else:
        expected=subprocess.check_output(['git','show',':'+MANIFEST],cwd=ROOT)
        if payload!=expected:raise SystemExit('Stale inventory. Review staged files and run tools/attribution.py --write')
    print(f'{len(report)-4} files verified, {count} with three author notices')

if __name__=='__main__':
    main()
# Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
