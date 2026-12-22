"""Effort, schedule and cost estimates for the report (COCOMO 81, COCOMO II.2000, IFPUG FP).

python3 -I estimates.py <out.json>
All constants are from Boehm (1981) and Boehm et al. (2000); ratings are the team's judgement.
"""
import json, math, sys

KSLOC = 9.842          # production Dart in lib/, generated firebase_options.dart excluded
HOURS_PER_PM = 152     # COCOMO person-month

# ── COCOMO 81 Basic ──
BASIC = {'organic': (2.4, 1.05, 2.5, 0.38), 'semi-detached': (3.0, 1.12, 2.5, 0.35), 'embedded': (3.6, 1.20, 2.5, 0.32)}
basic = {}
for mode, (a, b, c, d) in BASIC.items():
    e = a * KSLOC ** b
    t = c * e ** d
    basic[mode] = {'a': a, 'b': b, 'c': c, 'd': d, 'effort': e, 'tdev': t, 'staff': e / t}

# ── COCOMO 81 Intermediate (semi-detached) ──
INTER = [  # driver, rating, multiplier, reason
    ('RELY', 'High', 1.15, 'a missed allergen could harm a user'),
    ('DATA', 'Low', 0.94, 'small per-user documents'),
    ('CPLX', 'High', 1.15, 'streams, concurrency, AI output parsing'),
    ('TIME', 'Nominal', 1.00, 'no hard CPU limits'),
    ('STOR', 'Nominal', 1.00, 'no storage limits'),
    ('VIRT', 'High', 1.15, 'Flutter, Firebase and Gemini change often'),
    ('TURN', 'Low', 0.87, 'interactive tools and hot reload'),
    ('ACAP', 'Nominal', 1.00, 'average student analysts'),
    ('AEXP', 'Low', 1.13, 'first AI cooking app for the team'),
    ('PCAP', 'Nominal', 1.00, 'average programmers'),
    ('VEXP', 'Low', 1.10, 'Firebase AI Logic is new to the team'),
    ('LEXP', 'Nominal', 1.00, 'about a year of Dart'),
    ('MODP', 'High', 0.91, 'layered design, lints, reviews'),
    ('TOOL', 'High', 0.91, 'IDE, analyzer, CI, emulators'),
    ('SCED', 'Low', 1.08, 'fixed coursework deadline'),
]
eaf81 = math.prod(m for _, _, m, _ in INTER)
a_i, b_i = 3.0, 1.12
inter_nom = a_i * KSLOC ** b_i
inter_eff = inter_nom * eaf81
inter_tdev = 2.5 * inter_eff ** 0.35
intermediate = {'a': a_i, 'b': b_i, 'nominal': inter_nom, 'eaf': eaf81, 'effort': inter_eff,
                'tdev': inter_tdev, 'staff': inter_eff / inter_tdev,
                'drivers': [{'driver': d, 'rating': r, 'value': m, 'reason': why} for d, r, m, why in INTER]}

# ── COCOMO II.2000 Post-Architecture ──
A, B, C, D = 2.94, 0.91, 3.67, 0.28
SF = [
    ('PREC', 'Low', 4.96, 'AI recipe extraction is new to the team'),
    ('FLEX', 'High', 2.03, 'brief fixes goals, not methods'),
    ('RESL', 'Nominal', 4.24, 'main risks spiked early (AI, Maps)'),
    ('TEAM', 'High', 2.19, 'one cooperative four-person team'),
    ('PMAT', 'Low', 6.24, 'CMM level 1 (upper half)'),
]
EM = [
    ('RELY', 'High', 1.10, 'a missed allergen could harm a user'),
    ('DATA', 'Low', 0.90, 'small per-user documents'),
    ('CPLX', 'High', 1.17, 'streams, concurrency, AI output parsing'),
    ('RUSE', 'Nominal', 1.00, 'no reuse target'),
    ('DOCU', 'Nominal', 1.00, 'documentation fits life-cycle needs'),
    ('TIME', 'Nominal', 1.00, ''),
    ('STOR', 'Nominal', 1.00, ''),
    ('PVOL', 'High', 1.15, 'SDK and model changes during the project'),
    ('ACAP', 'Nominal', 1.00, ''),
    ('PCAP', 'Nominal', 1.00, ''),
    ('PCON', 'Nominal', 1.00, 'stable team'),
    ('APEX', 'Low', 1.10, 'about 6 months on this kind of app'),
    ('PLEX', 'Low', 1.09, 'new to Firebase AI Logic'),
    ('LTEX', 'Nominal', 1.00, ''),
    ('TOOL', 'High', 0.90, 'mature, integrated tools'),
    ('SITE', 'High', 0.93, 'same city, online collaboration'),
    ('SCED', 'Low', 1.14, '85% of the nominal schedule'),
]
sum_sf = sum(v for _, _, v, _ in SF)
E = B + 0.01 * sum_sf
size_e = KSLOC ** E
pm_nom = A * size_e
eaf2 = math.prod(v for _, _, v, _ in EM)
pm = pm_nom * eaf2
sced = 1.14
pm_ns = pm / sced
F = D + 0.2 * (E - B)
tdev2 = C * pm_ns ** F * 0.85
cocomo2 = {'A': A, 'B': B, 'C': C, 'D': D, 'sum_sf': sum_sf, 'E': E, 'size_e': size_e, 'pm_nominal': pm_nom,
           'eaf': eaf2, 'effort': pm, 'pm_ns': pm_ns, 'F': F, 'tdev': tdev2, 'staff': pm / tdev2,
           'scale_factors': [{'factor': f, 'rating': r, 'value': v, 'reason': why} for f, r, v, why in SF],
           'multipliers': [{'driver': d, 'rating': r, 'value': v, 'reason': why} for d, r, v, why in EM]}

# ── IFPUG function points (team count) ──
FP = {
    'ILF': (7, 'low', ['user profile', 'diet profile and allergies', 'recipe library and history', 'meal log', 'cooking sessions']),
    'EIF': (5, 'low', ['social video metadata', 'Google Maps place data', 'Remote Config parameters']),
    'EI': (4, 'average', ['register', 'sign in', 'reset password', 'give or withdraw consent', 'maintain allergies',
                           'set diet type and calorie goal', 'set routine', 'submit video link', 'submit food photo',
                           'submit mood text', 'submit mood by voice', 'apply safe swap', 'voice command',
                           'ask Genie', 'finish cooking (save, rate)', 'log meal', 'delete health data', 'delete account']),
    'EO': (5, 'average', ['recipe from video', 'recipe from photo', 'three mood ideas', 'allergy warnings with swaps',
                           'cooking step with timer alert', 'Ask Genie answer', 'nearby shops', 'nearby restaurants',
                           'daily calories against goal']),
    'EQ': (4, 'average', ['library', 'history', 'profile and settings', 'meal log', 'directions link']),
}
ufp = sum(w * len(items) for w, _, items in FP.values())
GSC = [('Data communications', 4), ('Distributed data processing', 3), ('Performance', 4), ('Heavily used configuration', 2),
       ('Transaction rate', 3), ('Online data entry', 5), ('End-user efficiency', 5), ('Online update', 4),
       ('Complex processing', 4), ('Reusability', 2), ('Installation ease', 3), ('Operational ease', 3),
       ('Multiple sites', 3), ('Facilitate change', 2)]
tdi = sum(v for _, v in GSC)
vaf = 0.65 + 0.01 * tdi
afp = ufp * vaf
fp = {'types': {k: {'weight': w, 'complexity': cx, 'count': len(items), 'points': w * len(items), 'items': items}
                for k, (w, cx, items) in FP.items()},
      'ufp': ufp, 'gsc': [{'name': n, 'value': v} for n, v in GSC], 'tdi': tdi, 'vaf': vaf, 'afp': afp,
      'sloc_per_fp': KSLOC * 1000 / afp}

# ── Labour cost scenarios (assumptions, GBP) ──
NLW = 12.71                     # National Living Wage from 1 April 2026 (GOV.UK)
MEDIAN = 56000                  # assumed median salary, programmers and software developers (ONS ASHE 2025)
ONCOST = 1.30                   # assumed employer on-costs (NI, pension, overheads)
PAID_HOURS = 1950               # 37.5 h x 52 weeks
market_rate = MEDIAN * ONCOST / PAID_HOURS
capacity_h = 4 * 10 * 12        # assumed: 4 students x 10 weeks x 12 h
rates = {'nlw': NLW, 'market': market_rate}
def cost(pm_):
    return {k: pm_ * HOURS_PER_PM * r for k, r in rates.items()}
labour = {
    'rates': rates, 'hours_per_pm': HOURS_PER_PM, 'capacity_hours': capacity_h, 'capacity_pm': capacity_h / HOURS_PER_PM,
    'rows': [
        {'name': 'Planned team capacity (assumption)', 'pm': capacity_h / HOURS_PER_PM, **cost(capacity_h / HOURS_PER_PM)},
        {'name': 'COCOMO 81 Basic, organic', 'pm': basic['organic']['effort'], **cost(basic['organic']['effort'])},
        {'name': 'COCOMO 81 Intermediate, semi-detached', 'pm': inter_eff, **cost(inter_eff)},
        {'name': 'COCOMO II Post-Architecture', 'pm': pm, **cost(pm)},
    ]}

# ── Running cost per month for a 500-user pilot (assumptions, USD) ──
PRICE_IN, PRICE_OUT = 1.50, 7.50      # USD per 1M tokens; Flash-tier price from 1 Jan 2027 (assumption for all models)
REQ = {  # measured tokens per request (perf_eval_test, Dec 2026); thinking billed as output
    'video recipe': {'in': 3990, 'out': 1400 + 600, 'per_user': 8},
    'mood ideas': {'in': 219, 'out': 490, 'per_user': 8},
    'idea recipe (prefetch or tap)': {'in': 2160, 'out': 1000 + 600, 'per_user': 8},
    'nearby search': {'in': 902, 'out': 790 + 3700, 'per_user': 4},
}
USERS = 500
running = []
for name, r in REQ.items():
    unit = r['in'] / 1e6 * PRICE_IN + r['out'] / 1e6 * PRICE_OUT
    n = r['per_user'] * USERS
    running.append({'name': name, 'tokens_in': r['in'], 'tokens_out': r['out'], 'unit_usd': unit, 'requests': n, 'month_usd': unit * n})
maps_grounded = REQ['nearby search']['per_user'] * USERS
maps_cost = max(0, maps_grounded - 5000) / 1000 * 14
ai_month = sum(r['month_usd'] for r in running)
ops = {'price_in': PRICE_IN, 'price_out': PRICE_OUT, 'users': USERS, 'rows': running, 'maps_grounded': maps_grounded,
       'maps_usd': maps_cost, 'ai_month_usd': ai_month, 'apple_usd_year': 99, 'play_usd_once': 25}

out = {'ksloc': KSLOC, 'basic': basic, 'intermediate': intermediate, 'cocomo2': cocomo2, 'fp': fp, 'labour': labour, 'ops': ops}
json.dump(out, open(sys.argv[1], 'w'), indent=1)

print(f"Basic: " + ', '.join(f"{k} {v['effort']:.1f} PM / {v['tdev']:.1f} mo / {v['staff']:.1f} staff" for k, v in basic.items()))
print(f"Intermediate: nominal {inter_nom:.2f}, EAF {eaf81:.3f}, effort {inter_eff:.1f} PM, TDEV {inter_tdev:.1f}, staff {inter_eff / inter_tdev:.1f}")
print(f"COCOMO II: sumSF {sum_sf:.2f}, E {E:.4f}, size^E {size_e:.3f}, PMnom {pm_nom:.1f}, EAF {eaf2:.3f}, PM {pm:.1f}, PMns {pm_ns:.1f}, F {F:.4f}, TDEV {tdev2:.1f}, staff {pm / tdev2:.1f}")
print(f"FP: UFP {ufp}, TDI {tdi}, VAF {vaf:.2f}, AFP {afp:.1f}, SLOC/FP {KSLOC * 1000 / afp:.0f}")
print(f"Rates: NLW {NLW}, market {market_rate:.2f}/h; capacity {capacity_h} h = {capacity_h / HOURS_PER_PM:.2f} PM")
for r in labour['rows']:
    print(f"  {r['name']}: {r['pm']:.1f} PM, NLW £{r['nlw']:,.0f}, market £{r['market']:,.0f}")
for r in running:
    print(f"  {r['name']}: ${r['unit_usd']:.4f} x {r['requests']} = ${r['month_usd']:.2f}")
print(f"AI month ${ai_month:.2f}; Maps grounded {maps_grounded} -> ${maps_cost:.2f}")
print(f"Ratio COCOMO II / capacity: {pm / (capacity_h / HOURS_PER_PM):.1f}")
