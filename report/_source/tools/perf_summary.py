"""Aggregates PERF| lines from the measurement logs into perf.json.

python3 -I perf_summary.py <out.json> <label>=<log> ...
"""
import json, statistics, sys
out = {'runs': {}, 'series': {}}
for arg in sys.argv[2:]:
    label, path = arg.split('=', 1)
    rows = []
    for line in open(path):
        if 'PERF|' not in line:
            continue
        _, task, cfg, trial, secs, detail = line.strip().split('|', 5)
        rows.append({'task': task, 'config': cfg, 'trial': int(trial), 'seconds': float(secs), 'detail': detail})
    out['runs'][label] = rows
    for r in rows:
        key = f"{r['task']}|{r['config']}|{label.split('_')[0]}"
        out['series'].setdefault(key, []).append(r)
summary = {}
for key, rows in out['series'].items():
    v = [r['seconds'] for r in rows]
    g = [r for r in rows if 'grounded=' in r['detail']]
    grounded = sum(1 for r in g if not r['detail'].startswith('grounded=0'))
    summary[key] = {'n': len(v), 'median': statistics.median(v), 'min': min(v), 'max': max(v), 'values': v,
                    'grounded': grounded if g else None}
out['summary'] = summary
json.dump(out, open(sys.argv[1], 'w'), indent=1)
for k, s in sorted(summary.items()):
    gr = f" grounded {s['grounded']}/{s['n']}" if s['grounded'] is not None else ''
    print(f"{k:55s} n={s['n']} median={s['median']:.2f} range={s['min']:.2f}-{s['max']:.2f}{gr}")
