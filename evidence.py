"""Bounded local trigger windows, separate from the compact event ledger."""
from copy import deepcopy
from pathlib import Path
import re
import socket
import uuid
from recordings import save_recording, load_recording

LIMIT=12
MAX_EVIDENCE_BYTES=2*1024*1024
ID_PATTERN=r'[0-9a-f]{32}'


class EvidenceStore:
    def __init__(self, root):self.root=Path(root)

    def path(self, identity):
        if not isinstance(identity,str) or not re.fullmatch(ID_PATTERN,identity):raise ValueError('Invalid evidence identity')
        path=self.root/(identity+'.obs.json')
        if path.is_symlink():raise ValueError('Unsafe evidence file')
        return path

    def capture(self, samples):
        selected=[]
        for sample in list(samples)[-40:]:
            row=deepcopy({k:v for k,v in sample.items() if k!='alertProcesses'})
            for key in ('processes','gpuProcesses','pinnedProcesses'):row[key]=row.get(key,[])[:5]
            row['families']=row.get('families',[])[:5]
            row['evidenceScope']='Trigger window · up to 5 retained processes/families, 8 members per family'
            for family in row['families']:family['members']=family.get('members',[])[:8]
            selected.append(row)
        if not selected:return None
        # Trim time context if an unusually large inventory exceeds the byte budget.
        import json
        while len(json.dumps(selected,allow_nan=False).encode())>MAX_EVIDENCE_BYTES-4096:
            if len(selected)==1:raise ValueError('Trigger sample exceeds evidence budget')
            selected.pop(0)
        self.root.mkdir(parents=True,exist_ok=True)
        identity=uuid.uuid4().hex
        save_recording(self.path(identity),socket.gethostname(),selected)
        files=sorted((p for p in self.root.glob('*.obs.json') if not p.is_symlink() and re.fullmatch(ID_PATTERN+r'\.obs\.json',p.name)),key=lambda p:p.stat().st_mtime,reverse=True)
        for file in files[LIMIT:]:
            if not file.is_symlink() and re.fullmatch(ID_PATTERN+r'\.obs\.json',file.name):file.unlink()
        return identity

    def clear(self):
        for file in self.root.glob('*.obs.json'):
            if not file.is_symlink() and re.fullmatch(ID_PATTERN+r'\.obs\.json',file.name):file.unlink()

    def load(self, identity):
        path=self.path(identity)
        if path.stat().st_size>MAX_EVIDENCE_BYTES:raise ValueError('Evidence exceeds limit')
        return load_recording(path)
