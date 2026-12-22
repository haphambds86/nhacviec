import math, struct, wave, os
SR = 22050
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'ringtones')
os.makedirs(OUT, exist_ok=True)

def tone(freq, dur, vol=0.5, decay=4.0, harm=(1.0,), attack=0.01):
    n = int(SR * dur); out = []
    for i in range(n):
        t = i / SR
        env = min(1.0, t / attack) * math.exp(-decay * t)
        s = sum(a * math.sin(2 * math.pi * freq * (k + 1) * t) for k, a in enumerate(harm))
        out.append(vol * env * s)
    return out

def silence(dur): return [0.0] * int(SR * dur)

def mix_at(buf, snd, start):
    i0 = int(SR * start)
    for i, v in enumerate(snd):
        if i0 + i < len(buf): buf[i0 + i] += v

def save(name, buf):
    peak = max(1e-9, max(abs(x) for x in buf))
    scale = 0.85 / peak if peak > 0.85 else 1.0
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, x * scale)) * 32767)) for x in buf))

N = {'C5':523.25,'D5':587.33,'E5':659.25,'G5':783.99,'A5':880.0,'C6':1046.5,'E6':1318.5,'G6':1568.0,
     'A4':440.0,'C4':261.63,'E4':329.63,'G4':392.0}

# 1. bell - chuong ngan
b = [0.0] * int(SR * 6)
for k in range(3): mix_at(b, tone(1046.5, 2.0, 0.5, 2.2, (1.0, 0.5, 0.25)), k * 2.0)
save('bell', b)

# 2. classic - bip bip bip kieu dong ho bao thuc
b = []
for _ in range(2):
    for _ in range(4):
        b += tone(1000, 0.12, 0.5, 0.0, (1.0,), 0.005) + silence(0.08)
    b += silence(0.7)
save('classic', b)

# 3. melody - giai dieu vui
seq = ['C5','E5','G5','C6','G5','E5','C5','E5','G5','C6','E6','C6']
b = []
for n in seq: b += tone(N[n], 0.3, 0.45, 3.0, (1.0, 0.3))
b += silence(0.6)
save('melody', b)

# 4. soft - nhe nhang
seq = ['A4','C5','E5','A5','E5','C5']
b = []
for n in seq: b += tone(N[n], 0.9, 0.4, 1.6, (1.0, 0.2), 0.08)
save('soft', b)

# 5. gentle - chuong gio
seq = [('G6',0),('E6',0.45),('C6',0.9),('G5',1.5),('E6',2.1),('C6',2.6),('G6',3.2)]
b = [0.0] * int(SR * 5.5)
for n, t in seq: mix_at(b, tone(N[n], 1.6, 0.4, 3.0, (1.0, 0.4, 0.1)), t)
save('gentle', b)

# 6. urgent - coi khan cap
b = []
for _ in range(3):
    n = int(SR * 1.0); ph = 0.0
    for i in range(n):
        t = i / SR
        f = 650 + 350 * (0.5 - 0.5 * math.cos(2 * math.pi * t))
        ph += 2 * math.pi * f / SR
        b.append(0.45 * math.sin(ph))
save('urgent', b)

# ---------- them nhac chuong ----------
N2 = {'C4':261.63,'D4':293.66,'E4':329.63,'F4':349.23,'G4':392.0,'A4':440.0,'B4':493.88,
      'C5':523.25,'D5':587.33,'E5':659.25,'F5':698.46,'G5':783.99,'A5':880.0,'B5':987.77,
      'C6':1046.5,'D6':1174.66,'E6':1318.5,'G6':1568.0}

# 7. harp - dan hac (rai nhanh len cao roi xuong)
b = [0.0] * int(SR * 6)
up = ['C5','E5','G5','C6','E6','G6','E6','C6']
t0 = 0.0
for rep in range(2):
    for i, n in enumerate(up):
        mix_at(b, tone(N2[n], 1.3, 0.35, 3.2, (1.0, 0.35, 0.12)), t0 + i * 0.13)
    t0 += 2.6
save('harp', b)

# 8. marimba
seq = ['C5','E5','G5','E5','C5','G4','C5','E5']
b = []
for rep in range(2):
    for n in seq:
        b += tone(N2[n], 0.22, 0.5, 9.0, (1.0, 0.0, 0.25), 0.004)
    b += silence(0.4)
save('marimba', b)

# 9. sunrise - binh minh (hop am nhe dang len)
b = [0.0] * int(SR * 6.5)
chords = [(0.0, ['C4','E4','G4']), (1.6, ['D4','F4','A4']), (3.2, ['E4','G4','B4']), (4.6, ['G4','B4','D5'])]
for t, ns in chords:
    for n in ns:
        mix_at(b, tone(N2[n], 2.6, 0.22, 1.1, (1.0, 0.25), 0.25), t)
save('sunrise', b)

# 10. digital - dien tu (hai am xen ke)
b = []
for rep in range(5):
    b += tone(880, 0.12, 0.35, 0.0, (1.0, 0.0, 0.33, 0.0, 0.2), 0.003)
    b += tone(1320, 0.12, 0.35, 0.0, (1.0, 0.0, 0.33, 0.0, 0.2), 0.003)
b += silence(0.6)
save('digital', b + b)

# 11. piano - giai dieu nhe
seq = [('E5',0.5),('D5',0.5),('C5',0.5),('D5',0.5),('E5',0.5),('E5',0.5),('E5',1.0),
       ('D5',0.5),('D5',0.5),('D5',1.0),('E5',0.5),('G5',0.5),('G5',1.0)]
b = []
for n, d in seq:
    b += tone(N2[n], d + 0.35, 0.4, 2.4, (1.0, 0.5, 0.2, 0.08), 0.006)[:int(SR * d)]
b += silence(0.8)
save('piano', b)

# 12. musicbox - hop nhac
seq = ['G6','E6','C6','E6','G6','E6','C6','G5','C6','E6','G6','E6']
b = []
for n in seq:
    b += tone(N2[n], 0.45, 0.4, 5.0, (1.0, 0.6, 0.3), 0.003)[:int(SR * 0.3)]
b += silence(1.0)
save('musicbox', b)

print('ok')
