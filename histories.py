"""Identity-aware workload history shared by both frontends."""

def find_record(sample, identity):
    if not identity:
        return None
    if identity['kind'] == 'family':
        sources = [sample.get('families', [])]
    else:
        sources = [sample.get('pinnedProcesses', []), sample.get('processes', []), sample.get('gpuProcesses', [])]
        sources.extend(group.get('members', []) for group in sample.get('families', []))
    for rows in sources:
        for row in rows:
            if row['pid'] == identity['pid'] and row['started'] == identity['started']:
                return row
    return None


def workload_history(samples, identity):
    records = [find_record(sample, identity) for sample in samples]
    return {'cpu': [row['cpu'] if row else None for row in records],
            'memory': [row['memory'] if row else None for row in records],
            'gpuMemory': [row.get('gpuMemory') if row else None for row in records],
            'retained': sum(row is not None for row in records), 'total': len(samples)}


def io_history(samples):
    """Device identities align across snapshots; absent counters stay unknown."""
    result = {}
    for collection, fields in (('disks', ('readRate', 'writeRate', 'busy')), ('interfaces', ('rxRate', 'txRate'))):
        indexed = [{row['id']: row for row in sample.get(collection, [])} for sample in samples]
        identities = {identity for sample in indexed for identity in sample}
        for identity in identities:
            result[identity] = {field: [sample.get(identity, {}).get(field) for sample in indexed] for field in fields}
    return result


def io_devices(samples):
    """Compact inventory union for navigating devices absent at one instant."""
    result = {}
    for collection in ('disks','volumes','interfaces'):
        rows = {}
        for sample in samples:
            for row in sample.get(collection,[]):
                rows[row['id']] = {'id':row['id'],'label':row['label']}
        result[collection] = list(rows.values())
    return result


def core_history(samples, limit=64):
    """Bounded measured per-core series; explicit IDs never alias legacy array slots."""
    def entries(sample):
        values = sample.get('cores', [])
        ids = sample.get('cpuIds', [])
        identified = bool(ids) and len(ids) == len(values)
        return ((('cpu:' + str(ids[i])) if identified else ('slot:' + str(i)), value)
                for i, value in enumerate(values))
    identities = {identity for sample in samples for identity, value in entries(sample)}
    chosen = sorted(identities, key=lambda key: (key.split(':')[0], int(key.split(':')[1])))[:limit]
    wanted = set(chosen)
    indexed = [{identity: value for identity, value in entries(sample) if identity in wanted} for sample in samples]
    return {'total': len(identities), 'series': [
        {'id': identity, 'label': ('CPU ' if identity.startswith('cpu:') else 'Slot ') + identity.split(':')[1],
         'values': [sample.get(identity) for sample in indexed]} for identity in chosen]}
