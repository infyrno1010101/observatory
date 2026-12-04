"""Curses frontend over the same snapshots and inspection state as the desktop."""
import curses
import signal

from PySide6.QtCore import QCoreApplication


def run_terminal(collector_type, monitor_type, theme='modern', initial_view='families', replay_path=None, temperature_unit='C'):
    app = QCoreApplication.instance() or QCoreApplication([])
    monitor = monitor_type(theme, live_enabled=not replay_path)
    monitor.setTemperatureUnit(temperature_unit)
    if replay_path:
        monitor.openRecording(replay_path)
    collector = None if replay_path else collector_type()
    if collector:
        collector.sampled.connect(monitor.accept)
        monitor.detailsRequested.connect(collector.requestDetails)
        collector.detailsSampled.connect(monitor.acceptDetails)
    revision = [0]
    monitor.changed.connect(lambda: revision.__setitem__(0, revision[0]+1))
    running = True
    def interrupt(*_):
        nonlocal running
        running = False
    old_handler = signal.signal(signal.SIGINT, interrupt)

    def screen(stdscr):
        nonlocal running
        stdscr.nodelay(True)
        stdscr.keypad(True)
        try:
            curses.curs_set(0)
        except curses.error:
            pass
        if curses.has_colors():
            curses.start_color()
            curses.use_default_colors()
            curses.init_pair(1, curses.COLOR_YELLOW if theme == 'receiver' else curses.COLOR_CYAN, -1)
            curses.init_pair(2, curses.COLOR_MAGENTA, -1)
        accent = curses.color_pair(1) if curses.has_colors() else curses.A_BOLD
        modes = ['processes', 'families', 'gpu', 'members', 'disk / network']
        mode = modes.index(initial_view)
        focus = None
        selected = 0
        query = ''
        editing = False
        last_revision = -1
        last_size = None
        io_offset = 0

        def write(y, x, value, attr=0):
            height, width = stdscr.getmaxyx()
            if y < 0 or y >= height or x >= width-1:
                return
            safe = ''.join(c if c.isprintable() else '?' for c in str(value))
            try:
                stdscr.addnstr(y, x, safe, max(0,width-x-1), attr)
            except curses.error:
                pass

        def spark(values, length):
            levels = ' .:-=+*#%@'
            return ''.join('?' if v is None else levels[min(9,max(0,int(v/100*9)))] for v in values[-length:])

        while running:
            app.processEvents()
            key = stdscr.getch()
            size = stdscr.getmaxyx()
            if key == -1 and revision[0] == last_revision and size == last_size:
                curses.napms(30)
                continue
            s = monitor.state
            groups = s.get('families', [])
            family = next((g for g in groups if focus == (s['host'], g['pid'], g['started'])), None)
            source = [] if mode == 4 else s.get('processes', []) if mode == 0 else groups if mode == 1 else s.get('gpuProcesses', []) if mode == 2 else family['members'] if family else []
            rows = [r for r in source if query.lower() in r['name'].lower() or query in str(r['pid'])]
            selected = max(0, min(selected, len(rows)-1))
            if editing:
                if key in (10, 13, 27):
                    editing = False
                elif key in (curses.KEY_BACKSPACE, 127, 8):
                    query = query[:-1]
                elif 32 <= key < 127:
                    query += chr(key)
                if key != -1:
                    selected = 0
            elif key in (ord('q'), 27):
                break
            elif key == ord('\t'):
                mode = 0 if mode == 4 else (mode+1) % 3
                selected = 0
            elif key == ord('i'):
                mode = 0 if mode == 4 else 4
                selected = 0
            elif key == ord('/'):
                editing = True
                query = ''
            elif key == ord('s'):
                monitor.saveWindow()
            elif key == ord('r'):
                monitor.replayLatest()
            elif key == ord('l'):
                monitor.goLive()
            elif key == ord(' '):
                monitor.toggleHold()
            elif key == curses.KEY_LEFT:
                monitor.inspect(int(s.get('position',0))-1)
            elif key == curses.KEY_RIGHT:
                monitor.inspect(int(s.get('position',0))+1)
            elif key in (curses.KEY_DOWN, ord('j')):
                selected = min(len(rows)-1, selected+1)
                if mode == 4:io_offset += 1
            elif key in (curses.KEY_UP, ord('k')):
                selected = max(0, selected-1)
                if mode == 4:io_offset = max(0,io_offset-1)
            elif key in (10, 13) and mode == 1 and rows:
                focus = (s['host'], rows[selected]['pid'], rows[selected]['started'])
                mode = 3
                selected = 0
            elif key in (curses.KEY_BACKSPACE, 127, 8) and mode == 3:
                mode = 1
                selected = 0
            s = monitor.state
            groups = s.get('families', [])
            family = next((g for g in groups if focus == (s['host'], g['pid'], g['started'])), None)
            source = [] if mode == 4 else s.get('processes', []) if mode == 0 else groups if mode == 1 else s.get('gpuProcesses', []) if mode == 2 else family['members'] if family else []
            rows = [r for r in source if query.lower() in r['name'].lower() or query in str(r['pid'])]
            identity = monitor.selection
            if key == -1 and identity:
                selected = next((i for i,r in enumerate(rows) if (r['pid'],r['started']) == (identity['pid'],identity['started'])), -1)
            else:
                selected = max(0,min(selected,len(rows)-1)) if rows else -1
            if selected >= 0 and rows:
                chosen=rows[selected]
                kind='family' if mode == 1 else 'process'
                if not identity or (identity['pid'],identity['started'],identity['kind']) != (chosen['pid'],chosen['started'],kind):
                    monitor.select(chosen['pid'],chosen['started'],kind)
                    s=monitor.state
            last_revision = revision[0]
            last_size = size
            stdscr.erase()
            height, width = stdscr.getmaxyx()
            if height < 18 or width < 60:
                write(0,0,'Observatory: enlarge terminal to 60 x 18. q exits.',accent)
                stdscr.refresh()
                curses.napms(60)
                continue
            gpu = s.get('gpu', {})
            def value(v, suffix=''):
                return 'N/A' if v is None else str(v)+suffix
            write(0,1,'OBSERVATORY / '+s['host'],accent | curses.A_BOLD)
            write(1,1,('REPLAY / '+('PLAY' if s['playing'] else 'PAUSED') if s['replaying'] else 'HOLD' if s['held'] else 'LIVE')+'  '+s.get('time','waiting')+'  /  '+modes[mode].upper())
            write(3,1,'CPU '+value(s.get('cpu'),'%')+'  '+spark(s.get('cpuHistory',[]),min(40,width-22)),accent)
            write(4,1,'GPU '+value(gpu.get('util'),'%')+'  '+spark(s.get('gpuHistory',[]),min(40,width-22)),accent)
            write(5,1,'RAM '+value(s.get('memoryUsed'))+'/'+value(s.get('memoryTotal'))+' GiB  | VRAM '+value(gpu.get('used'))+'/'+value(gpu.get('total'))+' GiB')
            write(6,1,'GPU '+monitor.formatTemperature(gpu.get('temperature'),monitor.temperatureUnit)+' / '+value(gpu.get('power'),' W')+'   '+gpu.get('processSource','waiting'),curses.A_DIM)
            write(8,1,f"{'PID':>7}  {'NAME / FAMILY':<25} {'CPU%':>6} {'RSS MiB':>9} {'GPU MiB':>9}",accent)
            visible = max(1,height-16)
            start = max(0,selected-visible+1)
            for index, row in enumerate(rows[start:start+visible], start):
                name = row['name'] + (' / '+str(row['count']) if 'count' in row else '')
                line = f"{row['pid']:>7}  {name[:25]:<25} {value(row.get('cpu')):>6} {row['memory']:>9.1f} {value(row.get('gpuMemory')):>9}"
                write(9+index-start,1,line,curses.A_REVERSE if index == selected else 0)
            if mode == 4:
                # A bounded device viewport; j/k scrolls all interfaces and mounts.
                def rate(number):
                    if number is None:return '—'
                    if number<1024:return f'{number:.1f} B/s'
                    if number<1048576:return f'{number/1024:.1f} KiB/s'
                    return f'{number/1048576:.2f} MiB/s'
                def traces(row,first,second):
                    history=s.get('ioHistory',{}).get(row['id'],{})
                    a=history.get(first,[]);b=history.get(second,[])
                    peak=max([v for v in a+b if v is not None]+[1])
                    scale=lambda values:[None if v is None else v/peak*100 for v in values]
                    return spark(scale(a),20)+' / '+spark(scale(b),20)+' · scale '+rate(peak)
                lines = [('DISKS · physical and logical counters may overlap', accent)]
                for disk in s.get('disks', []):
                    busy=disk.get('busy')
                    lines.append((disk['label']+'  R '+rate(disk.get('readRate'))+'  W '+rate(disk.get('writeRate'))+'  busy '+('—' if busy is None else f'{busy:.1f}%'),0))
                    lines.append(('  read / write history '+traces(disk,'readRate','writeRate'),curses.A_DIM))
                lines.append(('FILESYSTEMS · free space available to this user',accent))
                for volume in s.get('volumes', []):
                    lines.append((volume['mount']+'  free '+f"{volume['free']/1073741824:.1f} / {volume['total']/1073741824:.1f} GiB ({volume['freePercent']:.1f}%)",0))
                lines.append(('NETWORK · interface counters can overlap (bridges/VPNs)',accent))
                for interface in s.get('interfaces', []):
                    lines.append((interface['label']+'  '+('UP' if interface.get('isUp') is True else 'DOWN' if interface.get('isUp') is False else 'UNKNOWN')+'  RX '+rate(interface.get('rxRate'))+'  TX '+rate(interface.get('txRate')),0))
                    lines.append(('  receive / send history '+traces(interface,'rxRate','txRate'),curses.A_DIM))
                for y in range(8,height-6):write(y,0,' '*width)
                offset=max(0,min(io_offset,max(0,len(lines)-(height-14))))
                io_offset=offset
                for y,(line,style) in enumerate(lines[offset:offset+height-14],8):write(y,1,line,style)
            selected_history=s.get('selectedHistory', {})
            write(height-6,1,'I/O: per-device counters · — means unavailable' if mode==4 else 'FOCUS CPU '+spark(selected_history.get('cpu',[]),min(30,width-38))+'  '+str(selected_history.get('retained',0))+'/'+str(s.get('samples',0))+' samples',accent)
            description = 'Rates adapt B/s, KiB/s, MiB/s. Interface up does not verify internet access.' if mode==4 else 'Family = ancestry heuristic; RSS includes shared pages.' if mode == 1 else 'Device 0 memory / PID snapshot; N/A means not reported.'
            write(height-5,1,s.get('notice') or s.get('collectionError') or description,curses.A_DIM)
            write(height-4,1,('/ '+query+(' _' if editing else '')) if query or editing else 'j/k scroll devices and filesystems' if mode==4 else str(len(rows))+' retained rows · top 100 by CPU; members max 32',accent)
            write(height-3,1,'Tab view | i disk/network | j/k select/scroll | Enter members')
            write(height-2,1,'Space play/hold | arrows step | s save | r replay | l live | q quit',accent)
            stdscr.refresh()
            curses.napms(30)
    if collector:
        collector.start()
    try:
        curses.wrapper(screen)
    finally:
        if collector:
            collector.requestInterruption()
            collector.wait()
        signal.signal(signal.SIGINT, old_handler)
    return 0
