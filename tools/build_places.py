"""places-data ब्रांच की CSV + हिंदी शब्दकोश → assets/places/rajasthan.json
चलाना: python3 tools/build_places.py <places-data फ़ोल्डर>"""
import csv, json, re, sys, collections

src = sys.argv[1]
words = json.load(open(f'{src}/words_hi.json', encoding='utf-8'))

FIX = {'ganganagar': 'sri_ganganagar'}
def did(name):
    k = re.sub(r'[^a-z]+', '_', name.lower()).strip('_')
    return FIX.get(k, k)

app_ids = set(re.findall(r"District\('([a-z_]+)'", open('lib/data/districts.dart', encoding='utf-8').read()))

def tr(name):
    h = re.sub(r'[A-Za-z]+', lambda m: words.get(m.group(0).lower()) or m.group(0), name)
    return re.sub(r'\s+', ' ', h).replace(' @ ', ' उर्फ ').strip(' .')

def clean_en(n):
    return re.sub(r'\s+', ' ', n).strip()

v = list(csv.DictReader(open(f'{src}/villages.csv', encoding='utf-8')))
s = list(csv.DictReader(open(f'{src}/subdistricts.csv', encoding='utf-8')))

# असली हिंदी नामों से सीखो: "Kheri" → "खेड़ी" जैसे शब्द (कम से कम 2 बार दिखे तो)
learn = collections.defaultdict(collections.Counter)
for x in v:
    loc = x['village_name_local'].strip()
    if not loc or not re.search(r'[\u0900-\u097F]', loc):
        continue
    ew = x['village_name'].split(); hw = loc.split()
    if len(ew) == len(hw):
        for a, b in zip(ew, hw):
            if a.isalpha() and re.fullmatch(r'[\u0900-\u097F]+', b):
                learn[a.lower()][b] += 1
learned = 0
for w, c in learn.items():
    b, n = c.most_common(1)[0]
    if n >= 2 and n >= 0.5 * sum(c.values()):
        if words.get(w) != b:
            learned += 1
        words[w] = b
print('सीखे शब्द', learned)

# तहसील का हिंदी नाम: उसी नाम का गाँव जिसका असली हिंदी नाम हो
local_by = {}
for x in v:
    if x['village_name_local'].strip():
        local_by[(x['subdistrict_code'], x['village_name'].strip().lower())] = x['village_name_local'].strip()

vill = collections.defaultdict(list)
seen = set()
for x in v:
    if x['village_status'].strip().lower().startswith('un-inhabit'):
        continue
    if x['village_code'] in seen:
        continue
    seen.add(x['village_code'])
    en = clean_en(x['village_name'])
    loc = x['village_name_local'].strip()
    hi = loc if re.search(r'[\u0900-\u097F]', loc) else tr(en)
    vill[x['subdistrict_code']].append(['lgd_v' + x['village_code'], hi, en])

out = collections.defaultdict(list)
missing = set()
for t in s:
    d = did(t['district_name'])
    if d not in app_ids:
        missing.add(t['district_name'])
        continue
    en = clean_en(t['subdistrict_name'])
    hi = local_by.get((t['subdistrict_code'], en.lower())) or tr(en)
    vs = sorted(vill.get(t['subdistrict_code'], []), key=lambda a: a[1])
    out[d].append(['lgd_t' + t['subdistrict_code'], hi, en, vs])
for d in out:
    out[d].sort(key=lambda a: a[1])

if missing:
    print('ज़िला नहीं मिला:', missing); sys.exit(1)
print('ज़िले', len(out), 'तहसील', sum(len(x) for x in out.values()),
      'गाँव', sum(len(t[3]) for x in out.values() for t in x))
import os
os.makedirs('assets/places', exist_ok=True)
json.dump(out, open('assets/places/rajasthan.json', 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
print('size', os.path.getsize('assets/places/rajasthan.json'))
