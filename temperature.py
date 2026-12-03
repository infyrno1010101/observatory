"""Display-only temperature conversion. Collectors and rules use Celsius."""
import math


def display(value,unit='C'):
    if type(value) not in (int,float) or not math.isfinite(value):return None
    return value*9/5+32 if unit=='F' else value


def celsius(value,unit='C'):
    return (value-32)*5/9 if unit=='F' else value


def formatted(value,unit='C'):
    value=display(value,unit)
    return '—' if value is None else f'{value:.1f}'.rstrip('0').rstrip('.')+'°'+unit
