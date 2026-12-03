"""Validated, atomic desktop preferences. No telemetry or workload identities."""
import json
from pathlib import Path
from alerts import DEFAULT_CONFIG, clean_config
from theme_packages import valid_id
from preferences_io import atomic_json
from notifications import DEFAULT_DELIVERY,clean_delivery

DEFAULTS = {'startHidden':False, 'temperatureUnit':'C', 'theme':'modern', 'closeToTray':False, 'compact':False, 'motionEnabled':True, 'atlasQuality':1,
            'delivery':DEFAULT_DELIVERY, 'alerts':DEFAULT_CONFIG, 'layoutPreset':0, 'viewMode':1, 'sortMode':0, 'width':1440, 'height':1040}


def validated(values):
    result = dict(DEFAULTS)
    if not isinstance(values, dict):
        return result
    if values.get('temperatureUnit') in ('C','F'):result['temperatureUnit']=values['temperatureUnit']
    if valid_id(values.get('theme')):
        result['theme'] = values['theme']
    for key in ('compact', 'motionEnabled', 'closeToTray', 'startHidden'):
        if type(values.get(key)) is bool:
            result[key] = values[key]
    for key, low, high in (('atlasQuality',0,2), ('layoutPreset',0,2), ('viewMode',0,2), ('sortMode',0,2), ('width',760,4096), ('height',600,4096)):
        if type(values.get(key)) is int and low <= values[key] <= high:
            result[key] = values[key]
    result['alerts']=clean_config(values.get('alerts'))
    result['delivery']=clean_delivery(values.get('delivery'))
    return result


def load_preferences(path):
    try:
        return validated(json.loads(Path(path).read_text()))
    except (OSError, ValueError):
        return dict(DEFAULTS)


def save_preferences(path, values):
    atomic_json(path,validated(values))
