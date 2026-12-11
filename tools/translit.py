"""LGD में जिन गाँव/तहसील के हिंदी नाम नहीं हैं, उन्हें AI4Bharat IndicXlit से हिंदी में लिखो।
जिनके हिंदी नाम हैं उन पर जाँच भी करो (कितने सही बने)।"""
import csv, json, re, sys, time

from ai4bharat.transliteration import XlitEngine

t0 = time.time()
e = XlitEngine('hi', beam_width=4, rescore=False)
print('model loaded', round(time.time() - t0), 's', flush=True)

v = list(csv.DictReader(open('out/villages.csv', encoding='utf-8')))
s = list(csv.DictReader(open('out/subdistricts.csv', encoding='utf-8')))

names = {x['village_name'] for x in v} | {x['subdistrict_name'] for x in s}
words = set()
for n in names:
    for w in re.findall(r'[A-Za-z]+', n):
        words.add(w.lower())
words = sorted(words)
print('unique words', len(words), flush=True)

out = {}
t0 = time.time()
for k, w in enumerate(words):
    try:
        r = e.translit_word(w, topk=1)
        out[w] = (r.get('hi') or [w])[0]
    except Exception as ex:
        out[w] = ''
    if k % 2000 == 0:
        print(k, w, out[w], round(time.time() - t0), 's', flush=True)

json.dump(out, open('out/words_hi.json', 'w', encoding='utf-8'), ensure_ascii=False)

# जाँच: जिनके असली हिंदी नाम हैं
def conv(name):
    return re.sub(r'[A-Za-z]+', lambda m: out.get(m.group(0).lower(), m.group(0)), name)

ok = tot = 0
bad = []
for x in v:
    loc = x['village_name_local'].strip()
    if not loc or not re.fullmatch(r"[A-Za-z .'-]+", x['village_name']):
        continue
    tot += 1
    g = conv(x['village_name'])
    if g.replace(' ', '') == loc.replace(' ', ''):
        ok += 1
    elif len(bad) < 300:
        bad.append(f"{x['village_name']} | {loc} | {g}")
print('exact match', ok, '/', tot, flush=True)
open('out/check.txt', 'w', encoding='utf-8').write('\n'.join(bad))
