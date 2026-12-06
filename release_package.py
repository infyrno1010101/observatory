"""Release inventory. Explicit allowlist excludes telemetry, profiles and receipts."""
from pathlib import Path
import re
import tarfile

MODULES=('main','process_sampler','process_details','rows_model','workloads','histories','recordings','terminal_ui','preferences','preferences_io','alerts','alert_targets','hardware','io_sampler','notifications','temperature','tray','theme_packages','app_paths','startup','instance','release_package','terrain_renderer','phase_portrait','workload_flow','process_stars','pressure','evidence')
DOCS=('Shell.qml','Diagnostics.qml','AlertCenter.qml','ProcessInspector.qml','README.md','INSTALL.md','THEMES.md','THEME-AUTHORING.md','VERSION','requirements.txt','install.py')


def version(root):
    result=(Path(root)/'VERSION').read_text().strip()
    if not re.fullmatch(r'\d+\.\d+\.\d+(?:-[a-z0-9.]+)?',result):raise ValueError('Invalid release version')
    return result


def release_files(root):
    root=Path(root);result=[root/(m+'.py') for m in MODULES]+[root/f for f in DOCS]
    for folder in ('themes','assets','examples/aurora-console'):
        result.extend(p for p in (root/folder).rglob('*') if p.is_file() and '__pycache__' not in p.parts)
    result.append(root/'examples/aurora-console.obs-theme')
    for p in result:
        if not p.is_file() or p.is_symlink():raise ValueError('Missing or unsafe release file: '+str(p))
    return sorted(set(result))


def build(root,target):
    root=Path(root);target=Path(target);v=version(root)
    if target.exists():raise ValueError('Release archive already exists')
    target.parent.mkdir(parents=True,exist_ok=True)
    def normalize(info):
        info.uid=info.gid=0;info.uname=info.gname='';info.mtime=0;info.mode=0o644;info.pax_headers={}
        return info
    with tarfile.open(target,'x:gz') as archive:
        for file in release_files(root):archive.add(file,arcname='observatory-'+v+'/'+file.relative_to(root).as_posix(),recursive=False,filter=normalize)
    return target
