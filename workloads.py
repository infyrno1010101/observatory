"""Explicit process ancestry groups; these are not inferred containers or models."""
SESSION_BOUNDARIES = {'systemd', 'init', 'kthreadd', 'bash', 'zsh', 'fish', 'sh',
                      'dash', 'sudo', 'sshd', 'plasmashell', 'kwin_wayland',
                      'gnome-shell', 'gnome-session-binary', 'xfce4-session'}


def merge_gpu_records(records):
    """A PID in both compute and graphics APIs must not be counted twice."""
    merged = {}
    for pid, used_bytes in records:
        if used_bytes is None or used_bytes == 2**64-1:
            continue
        merged[pid] = max(merged.get(pid, 0), used_bytes)
    return merged


def process_families(rows, *, copy_members=True):
    """Group one snapshot; immutable publishers may share its member records.

    Independent copies remain the default for callers that reuse/mutate rows.
    """
    by_pid = {row['pid']: row for row in rows}
    roots = {}
    for row in rows:
        trail, seen, current = [], set(), row
        while True:
            pid = current['pid']
            if pid in roots:
                root = roots[pid]
                break
            if pid in seen:
                root = min(trail, key=lambda p: (by_pid[p]['started'], p))
                break
            trail.append(pid)
            seen.add(pid)
            parent = by_pid.get(current.get('ppid'))
            if (not parent or parent['pid'] == pid or parent['name'] in SESSION_BOUNDARIES
                    or parent['user'] != current['user'] or current['user'] == '?'
                    or parent['started'] > current['started']):
                root = pid
                break
            current = parent
        for pid in trail:
            roots[pid] = root
    groups = {}
    for row in rows:
        root = by_pid[roots[row['pid']]]
        key = (root['pid'], root['started'])
        group = groups.get(key)
        if group is None:
            group = groups[key] = {'pid': root['pid'], 'started': root['started'],
                'name': root['name'], 'user': root['user'], 'cpu': 0., 'memory': 0.,
                'gpuMemory': None, 'gpuKnown': 0, 'count': 0, 'members': [],
                'source': 'Current parent ancestry · session boundaries · heuristic'}
        group['cpu'] = group['cpu'] + row['cpu'] if group['cpu'] is not None and row['cpu'] is not None else None
        group['memory'] += row['memory']
        group['count'] += 1
        group['members'].append(row)
        if row.get('gpuMemory') is not None:
            group['gpuMemory'] = (group['gpuMemory'] or 0) + row['gpuMemory']
            group['gpuKnown'] += 1
    for group in groups.values():
        for key in ('cpu', 'memory', 'gpuMemory'):
            if group[key] is not None:
                group[key] = round(group[key], 1)
        group['members'].sort(key=lambda member: member['pid'])
        members=group['members'][:32]
        group['members'] = [dict(member) for member in members] if copy_members else members
    return sorted(groups.values(), key=lambda group: (group['cpu'] if group['cpu'] is not None else -1, group['memory']), reverse=True)
