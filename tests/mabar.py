"""Bandingkan catatan tuan rumah dan tamu: python3 tests/mabar.py FOLDER"""
import json, sys, bisect
a, b = (json.load(open(f'{sys.argv[1]}/{n}.json')) for n in ('tuan', 'tamu'))
ta = sorted((float(k), k) for k in a); kunci = [t for t, _ in ta]
sp, sb, aku, st = [], [], 0, 0
for k, v in b.items():
    i = min(bisect.bisect(kunci, float(k)), len(ta) - 1)
    c = [a[ta[j][1]] for j in (max(i - 1, 0), i)]
    sp += [min(((p[0] - q['p'][n][0]) ** 2 + (p[1] - q['p'][n][1]) ** 2) ** .5 for q in c) for n, p in enumerate(v['p'])]
    sb.append(min(((v['b'][0] - q['b'][0]) ** 2 + (v['b'][1] - q['b'][1]) ** 2) ** .5 for q in c))
    aku += v['aku'] in [q['aku'] for q in c]; st += v['s'] in [q['s'] for q in c]
q = lambda x, f: sorted(x)[int(len(x) * f)]
n = len(b)
print(f'MABAR: {n} potret, selisih pemain tengah {q(sp,.5)*100:.1f} cm, 99% {q(sp,.99)*100:.1f} cm; bola 99% {q(sb,.99)*100:.1f} cm; kendali cocok {aku/n:.1%}, keadaan cocok {st/n:.1%}')
sys.exit(0 if n > 600 and q(sp, .99) < .25 and aku / n > .97 and st / n > .97 else 1)
