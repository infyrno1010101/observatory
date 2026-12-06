"""Observatory theme API 1: trusted QML packages, validated before installation."""
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import tempfile
import zipfile

BUNDLED=('modern','receiver','atlas','process-orbit','isobar','meridian','attractor','event-horizon')
COLORS=('background','surface','raised','line','text','muted','accent','secondary')
MAX_BYTES=32*1024*1024
MAX_FILES=256


def valid_id(value):
    return isinstance(value,str) and re.fullmatch(r'[a-z][a-z0-9-]{0,63}',value) is not None


def manifest(folder, expected=None):
    folder=Path(folder)
    data=json.loads((folder/'theme.json').read_text())
    if not isinstance(data,dict) or not valid_id(data.get('id')) or (expected is not None and data['id']!=expected):raise ValueError('Invalid theme identifier')
    if type(data.get('version')) is not int or data['version'] not in (1,2):raise ValueError('Unsupported theme manifest version')
    if data['version']==2 and (type(data.get('api')) is not int or data['api'] not in (1,2)):raise ValueError('Theme requires unsupported Observatory API')
    if not isinstance(data.get('name'),str) or not data['name'].strip() or len(data['name'])>100:raise ValueError('Theme name must be nonempty text, at most 100 characters')
    if not isinstance(data.get('colors'),dict):raise ValueError('Theme colors must be a token map')
    for key in COLORS:
        if not isinstance(data['colors'].get(key),str) or not re.fullmatch(r'#[0-9a-fA-F]{6}',data['colors'][key]):raise ValueError('Invalid theme color: '+key)
    for key,default in (('entry',None),('instrument','Instrument.qml')):
        name=data.get(key,default)
        if not isinstance(name,str) or Path(name).name!=name or not name.endswith('.qml'):raise ValueError('Theme '+key+' must be a local QML filename')
        file=folder/name
        if not file.is_file() or file.is_symlink() or file.resolve().parent!=folder.resolve():raise ValueError('Theme files must stay inside the theme directory')
        data[key]=name
    return data


def folder_for(root, theme_id, user_root=None):
    if not valid_id(theme_id):raise ValueError('Invalid theme identifier')
    folder=(Path(root)/'themes' if theme_id in BUNDLED else Path(user_root) if user_root else Path(root)/'user-themes')/theme_id
    if folder.is_symlink() or folder.resolve().parent!=folder.parent.resolve():raise ValueError('Invalid theme directory')
    return folder


def choices(root,user_root=None):
    result=[]
    user=Path(user_root) if user_root else Path(root)/'user-themes'
    ids=list(BUNDLED)+sorted(p.name for p in user.iterdir() if p.is_dir() and p.name not in BUNDLED) if user.exists() else list(BUNDLED)
    for theme_id in ids:
        try:
            data=manifest(folder_for(root,theme_id,user_root),theme_id)
            result.append({'id':theme_id,'name':data['name']})
        except (ValueError,OSError):continue
    return result


def checked_files(folder):
    files=[];total=0
    for path in sorted(Path(folder).rglob('*')):
        if path.is_symlink():raise ValueError('Theme packages cannot contain symlinks')
        if path.is_dir():continue
        if not path.is_file():raise ValueError('Theme packages may only contain regular files')
        if '__pycache__' in path.parts:continue
        total+=path.stat().st_size;files.append(path)
        if len(files)>MAX_FILES or total>MAX_BYTES:raise ValueError('Theme package exceeds 256 files or 32 MiB')
    return files


def inspect_archive(source, target):
    if Path(source).stat().st_size>MAX_BYTES:raise ValueError('Theme archive exceeds 32 MiB')
    with zipfile.ZipFile(source) as archive:
        infos=archive.infolist()
        if len(infos)>MAX_FILES or sum(i.file_size for i in infos)>MAX_BYTES:raise ValueError('Theme archive exceeds package limits')
        names=set()
        for info in infos:
            name=info.filename;parts=PurePosixPath(name).parts
            raw=name.rstrip('/').split('/')
            if not parts or name.startswith('/') or '\\' in name or any(p in ('','.','..') or ':' in p for p in raw) or name in names:raise ValueError('Unsafe or duplicate archive path')
            names.add(name)
            mode=info.external_attr>>16
            if stat.S_ISLNK(mode) or (stat.S_IFMT(mode) not in (0,stat.S_IFREG,stat.S_IFDIR)):raise ValueError('Theme archive contains non-regular files')
            path=Path(target).joinpath(*parts)
            if info.is_dir():path.mkdir(parents=True,exist_ok=True)
            else:
                path.parent.mkdir(parents=True,exist_ok=True)
                with archive.open(info) as src,path.open('wb') as dst:shutil.copyfileobj(src,dst)
    return manifest(target)


def install(root, source,user_root=None):
    destination=Path(user_root) if user_root else Path(root)/'user-themes';destination.mkdir(parents=True,exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination,prefix='.install-') as temp:
        data=inspect_archive(source,temp)
        if data['id'] in BUNDLED:raise ValueError('A user theme cannot replace a bundled theme')
        target=destination/data['id']
        if target.exists():raise ValueError('Theme already installed; choose another identifier')
        checked_files(temp)
        shutil.move(temp,str(target))
    return data['id']


def create(root, target, theme_id, name):
    if not valid_id(theme_id) or theme_id in BUNDLED:raise ValueError('Choose a new lowercase theme identifier')
    if not isinstance(name,str) or not name.strip() or len(name)>100:raise ValueError('Theme name must be 1–100 characters')
    target=Path(target)
    if target.exists():raise ValueError('Starter destination already exists')
    shutil.copytree(Path(root)/'themes/modern',target)
    data=manifest(target);data.update(id=theme_id,name=name,version=2,api=2,author='',description='A custom Observatory theme')
    (target/'theme.json').write_text(json.dumps(data,indent=2)+'\n')
    manifest(target)
    return target


def export(folder, target, root=None):
    folder=Path(folder);data=manifest(folder);files=checked_files(folder);target=Path(target)
    if target.exists():raise ValueError('Export destination already exists')
    if target.resolve().is_relative_to(folder.resolve()):raise ValueError('Export destination must be outside theme source')
    # Bundle explicit shared QML dependencies when exporting built-in themes.
    dependency={'receiver':'modern','event-horizon':'attractor'}.get(data['id']) if root is not None and folder.resolve()==(Path(root)/'themes'/data['id']).resolve() else None
    shared=dict(data)
    if data['id'] in BUNDLED:shared.update(id='shared-'+data['id'],name=data['name']+' (shared)',version=2,api=2)
    with zipfile.ZipFile(target,'x',compression=zipfile.ZIP_DEFLATED) as archive:
        for path in files:
            name=path.relative_to(folder).as_posix()
            if name=='theme.json':archive.writestr(name,json.dumps(shared,indent=2)+'\n')
            elif dependency and name in ('Main.qml','Instrument.qml'):archive.writestr(name,path.read_text().replace('../'+dependency,'./'+dependency))
            else:archive.write(path,name)
        if dependency:
            source=Path(root)/'themes'/dependency
            for path in checked_files(source):
                archive.write(path,dependency+'/'+path.relative_to(source).as_posix())
    return target
