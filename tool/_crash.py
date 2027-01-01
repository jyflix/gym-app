"""Temporary: reads the crash file of an emulator. What stopped it, and where."""
import bisect, pathlib, re, struct, subprocess, sys

data = pathlib.Path(sys.argv[1]).read_bytes()
home = pathlib.Path(sys.argv[2])
u32 = lambda o: struct.unpack_from('<I', data, o)[0]
u64 = lambda o: struct.unpack_from('<Q', data, o)[0]
assert data[:4] == b'MDMP', data[:16]
streams = {}
for i in range(u32(8)):
    kind, size, at = struct.unpack_from('<III', data, u32(12) + 12 * i)
    streams.setdefault(kind, (at, size))
print('CRASH file', sys.argv[1], len(data), 'bytes, streams', {hex(k): v[1] for k, v in streams.items()})

modules = []
if 4 in streams:
    at = streams[4][0]
    for i in range(u32(at)):
        m = at + 4 + 108 * i
        name_at = u32(m + 20)
        name = data[name_at + 4:name_at + 4 + u32(name_at)].decode('utf-16-le', 'replace')
        modules.append((u64(m), u32(m + 8), name))
modules.sort()
starts = [m[0] for m in modules]
symbols = {}

def table(path):
    if path not in symbols:
        out = subprocess.run(['nm', '-D', '--defined-only', '-C', path], capture_output=True, text=True).stdout
        out += subprocess.run(['nm', '--defined-only', '-C', path], capture_output=True, text=True).stdout
        rows = []
        for line in out.splitlines():
            m = re.match(r'([0-9a-f]+) [tTwWiu] (.+)', line)
            if m: rows.append((int(m[1], 16), m[2]))
        symbols[path] = sorted(rows)
    return symbols[path]

def where(a):
    i = bisect.bisect_right(starts, a) - 1
    if i < 0 or a >= modules[i][0] + modules[i][1]: return None
    base, _, name = modules[i]
    off = a - base
    rows = table(name)
    j = bisect.bisect_right(rows, (off, '\xff')) - 1
    near = f'  {rows[j][1][:110]}+{off - rows[j][0]:#x}' if j >= 0 else ''
    return f'{pathlib.Path(name).name}+{off:#x}{near}'

tid = None
if 6 in streams:
    at = streams[6][0]
    tid = u32(at)
    code, flags = u32(at + 8), u32(at + 12)
    address, count = u64(at + 24), u32(at + 32)
    print(f'CRASH signal {code} flags {flags:#x} at {address:#x} in thread {tid}: {where(address)}')
    ctx = u32(at + 8 + 152 + 4)
    regs = dict(zip('rax rcx rdx rbx rsp rbp rsi rdi r8 r9 r10 r11 r12 r13 r14 r15 rip'.split(), struct.unpack_from('<17Q', data, ctx + 0x78)))
    print('CRASH', ' '.join(f'{k}={v:x}' for k, v in regs.items()))
    print('CRASH rip', where(regs['rip']))

memory = []
if 5 in streams:
    at = streams[5][0]
    for i in range(u32(at)):
        start, size, rva = struct.unpack_from('<QII', data, at + 4 + 16 * i)
        memory.append((start, size, rva))

names = {}
if 24 in streams:
    at = streams[24][0]
    for i in range(u32(at)):
        t, r = struct.unpack_from('<IQ', data, at + 4 + 12 * i)
        names[t] = data[r + 4:r + 4 + u32(r)].decode('utf-16-le', 'replace')

if 3 in streams:
    at = streams[3][0]
    n = u32(at)
    print('CRASH threads', n, 'the one that stopped:', names.get(tid))
    for i in range(n):
        t = at + 4 + 48 * i
        if u32(t) != tid: continue
        start, size, rva = struct.unpack_from('<QII', data, t + 24)
        rsp = regs['rsp']
        shown = 0
        for o in range(max(0, rsp - start) & ~7, size - 7, 8):
            w = where(u64(rva + o))
            if w and '.so' in w or w and 'qemu' in w:
                print(f'CRASH   sp+{start + o - rsp:#x} {w}')
                shown += 1
                if shown > 70: break

words = set()
for m in re.finditer(rb'[\x20-\x7e]{12,400}', data):
    s = m[0].decode()
    if re.search(r'(?i)abort|assert|fatal|unreachable|unsupported|unimplemented|failed|check |error|vk[A-Z]|VK_|swiftshader|what\(\)', s): words.add(s)
for s in sorted(words)[:60]: print('CRASH says', s[:300])
