"""Small atomic JSON writer shared by preferences and events."""
import json
import os
from pathlib import Path
import tempfile


def atomic_json(path, value):
    path=Path(path);path.parent.mkdir(parents=True,exist_ok=True);temporary=None
    try:
        with tempfile.NamedTemporaryFile(mode='w',dir=path.parent,prefix='.preferences-',delete=False) as stream:
            temporary=stream.name;json.dump(value,stream,indent=2);stream.write('\n')
        os.replace(temporary,path)
    finally:
        if temporary and os.path.exists(temporary):os.unlink(temporary)
