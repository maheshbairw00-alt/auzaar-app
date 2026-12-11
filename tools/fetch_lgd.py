"""सरकारी LGD (lgdirectory.gov.in) की रोज़ की कॉपी से राजस्थान के ज़िले/तहसील/गाँव निकालो।
स्रोत: https://ramseraph.github.io/opendata/lgd/  (GitHub Actions पर चलता है)"""
import json, sys, urllib.request
import pyarrow.parquet as pq
import pyarrow.compute as pc
import pyarrow.csv as pcsv

BASE = 'https://ramseraph.github.io/opendata/lgd/data/'

def get(url):
    req = urllib.request.Request(url, headers={'User-Agent': 'auzaar-app'})
    with urllib.request.urlopen(req, timeout=300) as r:
        return r.read()

meta = json.loads(get(BASE + 'metadata.json'))

def urls(obj):
    if isinstance(obj, str):
        if obj.endswith('.parquet'):
            yield obj
    elif isinstance(obj, dict):
        for v in obj.values():
            yield from urls(v)
    elif isinstance(obj, list):
        for v in obj:
            yield from urls(v)

def find(obj, key):
    if isinstance(obj, dict):
        if key in obj and isinstance(obj[key], dict):
            return obj[key]
        for v in obj.values():
            r = find(v, key)
            if r is not None:
                return r
    elif isinstance(obj, list):
        for v in obj:
            r = find(v, key)
            if r is not None:
                return r
    return None

print('TOP', list(meta.keys())[:30])
for name in ['districts', 'subdistricts', 'villages']:
    entry = find(meta, name)
    if entry is None:
        print('NOT FOUND', name, json.dumps(meta)[:3000])
        sys.exit(1)
    print('ENTRY', name, json.dumps(entry)[:600])
    u = next(urls(entry), None)
    if not u:
        print('META', name, json.dumps(entry)[:2000])
        sys.exit(1)
    if not u.startswith('http'):
        u = BASE + u
    print(name, u)
    open(f'/tmp/{name}.parquet', 'wb').write(get(u))
    t = pq.read_table(f'/tmp/{name}.parquet')
    print(name, t.num_rows, t.column_names)
    t = t.filter(pc.equal(pc.utf8_upper(t['state_name']), 'RAJASTHAN'))
    print(name, 'rajasthan', t.num_rows)
    pcsv.write_csv(t, f'out/{name}.csv')
