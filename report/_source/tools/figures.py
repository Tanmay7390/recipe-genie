"""Builds the report's diagrams as SVG (rendered to PNG with headless Chrome).

python3 -I figures.py <out_dir>
"""
import html, json, math, os, sys

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)

FONT = "Helvetica Neue, Helvetica, Arial, sans-serif"
INK, INK2, MUTED = '#1f2328', '#4f5761', '#8c959f'
RED = '#d03b3c'
THEMES = {
    'blue':   ('#eaf2fd', '#257de0'),
    'violet': ('#f0edfc', '#6a4ce2'),
    'aqua':   ('#e5f6f1', '#00a37f'),
    'amber':  ('#fff6e0', '#c98a04'),
    'orange': ('#fff0e8', '#e2672a'),
    'gray':   ('#f4f5f7', '#8c959f'),
    'white':  ('#ffffff', '#8c959f'),
    'red':    ('#fdeeee', RED),
}


def esc(s):
    return html.escape(str(s), quote=True)


def text_w(s, size, weight=400):
    w = 0.0
    for ch in str(s):
        if ch in 'il.,:;|!\'`()[]{} ':
            w += 0.30
        elif ch in 'mwMW@%':
            w += 0.86
        elif ch.isupper() or ch in '0123456789':
            w += 0.64
        else:
            w += 0.53
    return w * size * (1.06 if weight >= 600 else 1.0)


def wrap(s, width, size, weight=400):
    words, lines, cur = str(s).split(' '), [], ''
    for w in words:
        t = (cur + ' ' + w).strip()
        if text_w(t, size, weight) <= width or not cur:
            cur = t
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


class Svg:
    def __init__(self, w, h, title=''):
        self.w, self.h, self.items = w, h, []
        self.title = title

    def add(self, s):
        self.items.append(s)

    def rect(self, x, y, w, h, fill='#fff', stroke=INK2, rx=10, sw=1.4, dash=None, opacity=None):
        d = f' stroke-dasharray="{dash}"' if dash else ''
        o = f' fill-opacity="{opacity}"' if opacity is not None else ''
        self.add(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}"{o} stroke="{stroke}" stroke-width="{sw}"{d}/>')

    def text(self, x, y, s, size=13, weight=400, anchor='start', color=INK, italic=False, family=FONT):
        st = ' font-style="italic"' if italic else ''
        self.add(f'<text x="{x}" y="{y}" font-family="{family}" font-size="{size}" font-weight="{weight}" '
                 f'text-anchor="{anchor}" fill="{color}"{st}>{esc(s)}</text>')

    def lines(self, x, y, lines, size=13, lh=None, **kw):
        lh = lh or size * 1.32
        for i, l in enumerate(lines):
            self.text(x, y + i * lh, l, size=size, **kw)
        return y + len(lines) * lh

    def para(self, x, y, s, width, size=13, lh=None, **kw):
        return self.lines(x, y, wrap(s, width, size, kw.get('weight', 400)), size=size, lh=lh, **kw)

    def line(self, x1, y1, x2, y2, color=INK2, sw=1.4, dash=None, end=None, start=None):
        d = f' stroke-dasharray="{dash}"' if dash else ''
        me = f' marker-end="url(#{end}-{color[1:]})"' if end else ''
        ms = f' marker-start="url(#{start}-{color[1:]})"' if start else ''
        self.add(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="{sw}"{d}{me}{ms}/>')

    def poly(self, pts, color=INK2, sw=1.4, dash=None, end=None, start=None):
        d = f' stroke-dasharray="{dash}"' if dash else ''
        me = f' marker-end="url(#{end}-{color[1:]})"' if end else ''
        ms = f' marker-start="url(#{start}-{color[1:]})"' if start else ''
        p = ' '.join(f'{x},{y}' for x, y in pts)
        self.add(f'<polyline points="{p}" fill="none" stroke="{color}" stroke-width="{sw}" stroke-linejoin="round"{d}{me}{ms}/>')

    def ellipse(self, cx, cy, rx, ry, fill, stroke, sw=1.4):
        self.add(f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')

    def circle(self, cx, cy, r, fill, stroke='none', sw=1):
        self.add(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>')

    def badge(self, cx, cy, n, color=RED):
        self.circle(cx, cy, 12, color, '#ffffff', 2)
        self.text(cx, cy + 4.5, n, size=13, weight=700, anchor='middle', color='#ffffff')

    def label_bg(self, x, y, s, size=11.5, color=INK2, anchor='middle', weight=400, italic=False):
        w = text_w(s, size, weight) + 10
        x0 = x - w / 2 if anchor == 'middle' else (x - w if anchor == 'end' else x)
        self.add(f'<rect x="{x0:.1f}" y="{y - size - 1:.1f}" width="{w:.1f}" height="{size + 7:.1f}" rx="4" fill="#ffffff" fill-opacity="0.94"/>')
        self.text(x0 + w / 2, y + 1, s, size=size, anchor='middle', color=color, weight=weight, italic=italic)

    def save(self, name):
        colors = {INK, INK2, RED, '#257de0', '#e2672a', '#00a37f', '#6a4ce2', MUTED}
        defs = []
        for c in colors:
            k = c[1:]
            defs.append(f'<marker id="arrow-{k}" viewBox="0 0 10 10" refX="9.5" refY="5" markerWidth="9" markerHeight="9" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="{c}"/></marker>')
            defs.append(f'<marker id="open-{k}" viewBox="0 0 12 12" refX="11" refY="6" markerWidth="11" markerHeight="11" orient="auto-start-reverse"><path d="M1,1 L11,6 L1,11" fill="none" stroke="{c}" stroke-width="1.6"/></marker>')
            defs.append(f'<marker id="tri-{k}" viewBox="0 0 14 14" refX="13" refY="7" markerWidth="13" markerHeight="13" orient="auto-start-reverse"><path d="M1,1 L13,7 L1,13 z" fill="#ffffff" stroke="{c}" stroke-width="1.4"/></marker>')
            defs.append(f'<marker id="diamond-{k}" viewBox="0 0 16 10" refX="1" refY="5" markerWidth="15" markerHeight="10" orient="auto"><path d="M1,5 L8,1 L15,5 L8,9 z" fill="{c}" stroke="{c}" stroke-width="1"/></marker>')
            defs.append(f'<marker id="odiamond-{k}" viewBox="0 0 16 10" refX="1" refY="5" markerWidth="15" markerHeight="10" orient="auto-start-reverse"><path d="M1,5 L8,1 L15,5 L8,9 z" fill="#ffffff" stroke="{c}" stroke-width="1.2"/></marker>')
        body = '\n'.join(self.items)
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w}" height="{self.h}" viewBox="0 0 {self.w} {self.h}">'
               f'<defs>{"".join(defs)}</defs><rect width="100%" height="100%" fill="#ffffff"/>{body}</svg>')
        open(os.path.join(OUT, name + '.svg'), 'w').write(svg)
        page = (f'<!doctype html><html><head><meta charset="utf-8"><style>html,body{{margin:0;padding:0;background:#fff}}'
                f'svg{{display:block}}</style></head><body>{svg}</body></html>')
        open(os.path.join(OUT, name + '.html'), 'w').write(page)
        sizes[name] = (self.w, self.h)


sizes = {}


def card(s, x, y, w, h, title, body=(), theme='white', tsize=14, bsize=12, rx=10, sw=1.4, center=False, title_color=None):
    fill, stroke = THEMES[theme]
    s.rect(x, y, w, h, fill, stroke, rx=rx, sw=sw)
    tc = title_color or INK
    if center:
        ty = y + h / 2 - (len(body) * bsize * 1.3) / 2 + tsize * 0.35
        tl = wrap(title, w - 20, tsize, 700)
        ty -= (len(tl) - 1) * tsize * 0.65
        yy = s.lines(x + w / 2, ty, tl, size=tsize, weight=700, anchor='middle', color=tc)
        for b in body:
            for l in wrap(b, w - 20, bsize):
                s.text(x + w / 2, yy + 2, l, size=bsize, anchor='middle', color=INK2)
                yy += bsize * 1.3
        return
    yy = s.lines(x + 14, y + 12 + tsize, wrap(title, w - 28, tsize, 700), size=tsize, weight=700, color=tc)
    yy += 2
    for b in body:
        yy = s.para(x + 14, yy + 2, b, w - 28, size=bsize, color=INK2)


def layer(s, x, y, w, h, title, theme):
    fill, stroke = THEMES[theme]
    s.rect(x, y, w, h, fill, stroke, rx=12, sw=1.6)
    s.text(x + 14, y + 22, title, size=13, weight=700, color=stroke)


def chip(s, x, y, w, h, t, theme='white', size=12):
    fill, stroke = THEMES[theme]
    s.rect(x, y, w, h, '#ffffff', stroke, rx=8, sw=1.1)
    ls = wrap(t, w - 12, size, 600)
    yy = y + h / 2 - (len(ls) - 1) * size * 0.65 + size * 0.36
    s.lines(x + w / 2, yy, ls, size=size, weight=600, anchor='middle', color=INK)


# ───────────────────────── Fig: baseline architecture ─────────────────────────
def fig_baseline():
    s = Svg(1320, 740)
    s.text(30, 32, 'Baseline as found: flutter/samples ai_recipe_generation (commit 36b4e6e, Nov 2024)', size=17, weight=700)
    s.rect(30, 52, 790, 650, *THEMES['gray'], rx=14, sw=1.6)
    s.text(46, 78, 'Flutter client (single package, Material 3)', size=13, weight=700, color=INK2)
    layer(s, 52, 92, 746, 118, 'Presentation (widgets)', 'blue')
    for i, t in enumerate(['PromptScreen', 'ImageInputWidget', 'FilterChipSelection', 'RecipeDisplayWidget', 'SavedRecipesScreen']):
        chip(s, 66 + i * 145, 128, 135, 62, t, 'blue')
    layer(s, 52, 226, 746, 130, 'View models (Provider + ChangeNotifier)', 'violet')
    chip(s, 66, 260, 354, 78, 'PromptViewModel: builds the prompt, calls Gemini and parses the reply', 'violet')
    chip(s, 430, 260, 354, 78, 'SavedRecipesViewModel: streams the shared /recipes collection', 'violet')
    layer(s, 52, 372, 746, 310, 'Services and utilities (static methods)', 'aqua')
    chip(s, 66, 408, 354, 92, 'cleanJson(): splits the reply on ```json fences', 'aqua', 13)
    chip(s, 66, 516, 354, 92, 'Recipe.fromGeneratedContent(): every field read as a String', 'aqua', 13)
    chip(s, 430, 408, 354, 92, 'GeminiService.generateContent()', 'aqua', 13)
    chip(s, 430, 516, 354, 92, 'FirestoreService: save, update, delete', 'aqua', 13)
    chip(s, 66, 624, 718, 44, 'No test directory: 0 automated tests, no CI workflow', 'red', 13)
    # issue key (top right)
    s.rect(900, 84, 390, 172, '#ffffff', MUTED, rx=10, sw=1.1)
    s.text(916, 108, 'Issues found (numbered on the diagram)', size=13, weight=700)
    issues = ['1  Secret API key compiled into the client', '2  Retired models and a deprecated SDK',
              '3  JSON asked for in the prompt, no schema', '4  No sign-in; one shared collection',
              '5  No automated tests or CI', '6  Bug: extra prompt context is discarded']
    for i, t in enumerate(issues):
        s.text(916, 133 + i * 20, t, size=12.5, color=INK)
    card(s, 900, 270, 390, 186, 'Google AI Gemini API (called directly from the device)',
         ['Models gemini-pro-vision and gemini-pro (Gemini 1.0), since shut down.',
          'SDK google_generative_ai ^0.4.0, now deprecated in favour of firebase_ai.',
          'API key passed with --dart-define=API_KEY and built into the app.'], 'orange')
    card(s, 900, 476, 390, 156, 'Cloud Firestore',
         ['One /recipes collection shared by every user.',
          'No Firebase Authentication in the app.',
          'No security rules file in the repository.'], 'orange')
    s.line(784, 432, 898, 432, RED, 1.8, end='arrow')
    s.label_bg(841, 426, 'API key sent', 11.5, RED)
    s.line(784, 562, 898, 562, INK2, 1.6, end='arrow')
    s.label_bg(841, 556, 'no user id', 11.5)
    s.badge(841, 452, '1')
    s.badge(1290, 270, '2')
    s.badge(420, 408, '3')
    s.badge(1290, 476, '4')
    s.badge(784, 624, '5')
    s.badge(420, 260, '6')
    s.save('fig_baseline_architecture')


# ───────────────────────── Fig: Recipe Genie architecture ─────────────────────────
def fig_architecture():
    s = Svg(1740, 1010)
    s.text(30, 32, 'Recipe Genie: layered client on managed Firebase services', size=17, weight=700)
    s.rect(30, 52, 800, 930, *THEMES['gray'], rx=14, sw=1.6)
    s.text(46, 78, 'Flutter app (Dart 3.13, Cupertino UI) on iOS and Android', size=13, weight=700, color=INK2)
    layer(s, 50, 92, 760, 170, '1  Presentation (screens)', 'blue')
    screens = ['Home and magic input', 'Genie flow: processing and mood ideas', 'Recipe card and allergy guard',
               'Cooking mode and Ask Genie', 'Nearby shops and restaurants', 'Library', 'Profile, consent and privacy']
    for i, t in enumerate(screens):
        col, row = i % 4, i // 4
        chip(s, 64 + col * 186, 124 + row * 66, 176, 56, t, 'blue')
    layer(s, 50, 278, 760, 104, '2  Application state', 'violet')
    chip(s, 64, 308, 732, 58, 'AppState (ChangeNotifier) shared through AppScope: auth session, diet profile, saved, history and meal streams, settings, consent', 'violet')
    layer(s, 50, 398, 760, 352, '3  Domain services', 'aqua')
    left = [('AllergyChecker + AllergenLexicon', '14 UK allergens, free-from rules, safe swaps; deterministic'),
            ('LinkParser + LinkResolver', 'Instagram, TikTok, YouTube links; creator credit from public oEmbed / Open Graph pages'),
            ('VoiceService', 'read-aloud (TTS), speech to text, voice commands'),
            ('LocationService', 'last fix under 5 min old, else a low-accuracy fix; only while Nearby is open (BR5)')]
    right = [('UserRepository', 'Firestore and Storage gateway; consent-gated writes; erasure'),
             ('GenieConfig', 'Remote Config: model names and thinking levels'),
             ('GenieService + CookingChat', 'video, photo, mood to Recipe; JSON schema; idea prefetch; Ask Genie'),
             ('PlaceFinder', 'Maps-grounded search; 10 min cache; shared in-flight calls; retry if not grounded')]
    for row, (t, b) in enumerate(left):
        card(s, 64, 430 + row * 78, 360, 70, t, [b], 'white', tsize=13, bsize=11.5)
    for row, (t, b) in enumerate(right):
        card(s, 434, 430 + row * 78, 360, 70, t, [b], 'white', tsize=13, bsize=11.5)
    layer(s, 50, 766, 760, 96, '4  Domain model (immutable Dart classes)', 'amber')
    s.para(64, 812, 'Recipe, RecipeIngredient, Ingredient, RecipeStep, Nutrition, RecipeSource, DietProfile, Allergy, '
           'AllergyWarning, SafeSwap, MoodIdea, Place, MealLogEntry', 732, 12.5, color=INK)
    layer(s, 50, 878, 760, 88, '5  Device capabilities (permission on first use)', 'gray')
    for i, t in enumerate(['Camera and photos', 'Microphone and speech', 'GPS location', 'Speaker (TTS)', 'Maps app links']):
        chip(s, 64 + i * 148, 906, 140, 44, t, 'gray', 11.5)

    s.rect(940, 52, 380, 712, *THEMES['orange'], rx=14, sw=1.6)
    s.text(956, 78, 'Firebase project (Blaze plan)', size=13, weight=700, color=THEMES['orange'][1])
    fb = [('Authentication', 'email and password, email verification'),
          ('Cloud Firestore', 'users/{uid}/... owner-only rules; health data only after consent'),
          ('Cloud Storage', 'users/{uid}/images, owner-only, images under 10 MB'),
          ('App Check', 'App Attest / Play Integrity; debug provider in development'),
          ('Remote Config', 'model names and thinking levels without an app release'),
          ('Firebase AI Logic', 'proxies Gemini; API key stays on the server; limited-use App Check tokens')]
    for i, (t, b) in enumerate(fb):
        card(s, 960, 94 + i * 111, 340, 99, t, [b], 'white', tsize=13.5, bsize=12)

    s.rect(1400, 52, 310, 448, *THEMES['gray'], rx=14, sw=1.6)
    s.text(1416, 78, 'Google AI', size=13, weight=700, color=INK2)
    card(s, 1418, 94, 274, 170, 'Gemini models',
         ['gemini-4-hydrogen: recipes and places', 'gemini-3.5-flash-lite: mood ideas and chat',
          'structured output with a response schema'], 'white', tsize=13.5, bsize=12)
    card(s, 1418, 318, 274, 162, 'Grounding with Google Maps',
         ['tool used by Gemini for real shops and restaurants near the user, with Maps links'], 'white', tsize=13.5, bsize=12)
    s.line(1555, 264, 1555, 316, INK2, 1.5, end='arrow', start='arrow')
    s.label_bg(1555, 294, 'tool call', 11.5)

    s.rect(1400, 560, 310, 290, *THEMES['gray'], rx=14, sw=1.6)
    s.text(1416, 586, 'Public web (no Firebase)', size=13, weight=700, color=INK2)
    card(s, 1418, 600, 274, 110, 'Social platforms', ['YouTube, TikTok, Instagram: public title, creator and thumbnail, read by LinkResolver'], 'white', 13.5, 12)
    card(s, 1418, 722, 274, 110, 'Maps apps', ['Apple Maps or Google Maps for walking directions'], 'white', 13.5, 12)

    # A: AppState -> Authentication
    s.poly([(796, 337), (826, 337), (826, 143), (958, 143)], INK2, 1.6, end='arrow')
    s.label_bg(895, 147, 'sign-in', 11.5)
    # B: UserRepository -> Firestore and Storage
    s.poly([(794, 465), (846, 465), (846, 254), (958, 254)], '#257de0', 1.6, end='arrow')
    s.poly([(846, 365), (958, 365)], '#257de0', 1.6, end='arrow')
    s.label_bg(905, 258, 'documents', 11.5, '#257de0')
    s.label_bg(905, 369, 'photos', 11.5, '#257de0')
    # GenieConfig -> Remote Config (straight)
    s.line(794, 560, 958, 560, INK2, 1.5, dash='5 4', end='arrow')
    s.label_bg(890, 564, 'parameters', 11.5)
    # C: GenieService -> AI Logic; PlaceFinder -> AI Logic
    s.poly([(794, 621), (856, 621), (856, 680), (958, 680)], '#e2672a', 1.8, end='arrow')
    s.label_bg(900, 684, 'recipes, chat', 11.5, '#e2672a')
    s.line(794, 714, 958, 714, '#e2672a', 1.8, end='arrow')
    s.label_bg(905, 718, 'places', 11.5, '#e2672a')
    # AI Logic -> Gemini (channel between the columns)
    s.poly([(1300, 698), (1360, 698), (1360, 179), (1416, 179)], '#e2672a', 1.8, end='arrow')
    s.label_bg(1360, 440, 'Gemini API', 11.5, '#e2672a')
    # Maps app links (device layer) -> Maps apps
    s.poly([(796, 928), (1372, 928), (1372, 777), (1416, 777)], '#00a37f', 1.5, end='arrow')
    s.label_bg(1100, 932, 'directions deep link', 11.5, '#00a37f')
    s.save('fig_architecture')


# ───────────────────────── Fig: context diagram ─────────────────────────
def fig_context():
    s = Svg(1240, 760)
    s.text(30, 32, 'System context: Recipe Genie and the systems it talks to', size=17, weight=700)
    cx, cy, w, h = 470, 300, 300, 130
    s.rect(cx, cy, w, h, '#eaf2fd', '#257de0', rx=18, sw=2.4)
    s.text(cx + w / 2, cy + 58, 'Recipe Genie', size=20, weight=700, anchor='middle')
    s.text(cx + w / 2, cy + 84, 'Flutter mobile app', size=13, anchor='middle', color=INK2)
    ents = {
        'user': (40, 300, 250, 130, 'Cook (app user)', ['person with tastes, allergies and a kitchen']),
        'fb': (440, 70, 360, 120, 'Firebase', ['Authentication, Firestore, Storage, App Check, Remote Config']),
        'ai': (950, 300, 250, 130, 'Firebase AI Logic', ['Gemini models behind a server-side key']),
        'maps': (950, 560, 250, 120, 'Google Maps', ['grounding data for nearby places (via Gemini)']),
        'social': (40, 70, 250, 120, 'Social platforms', ['YouTube, TikTok, Instagram public pages']),
        'device': (40, 560, 250, 120, 'Device services', ['camera, microphone, GPS, speaker']),
        'mapsapp': (480, 600, 280, 100, 'Maps apps', ['Apple Maps or Google Maps']),
    }
    for k, (x, y, ww, hh, t, b) in ents.items():
        card(s, x, y, ww, hh, t, b, 'gray', 15, 12.5, center=True)
    # flows
    s.line(290, 350, 468, 350, INK2, 1.6, end='arrow'); s.label_bg(379, 340, 'link, photo, mood, voice', 11.5)
    s.line(468, 392, 290, 392, INK2, 1.6, end='arrow'); s.label_bg(379, 410, 'recipe, warnings, steps, places', 11.5)
    s.line(580, 298, 580, 192, '#257de0', 1.6, end='arrow'); s.label_bg(580, 250, 'ID token, profile', 11.5, '#257de0')
    s.line(660, 192, 660, 298, '#257de0', 1.6, end='arrow'); s.label_bg(660, 228, 'history, meals', 11.5, '#257de0')
    s.line(770, 350, 948, 350, '#e2672a', 1.6, end='arrow'); s.label_bg(859, 340, 'prompt + JSON schema', 11.5, '#e2672a')
    s.line(948, 392, 770, 392, '#e2672a', 1.6, end='arrow'); s.label_bg(859, 410, 'structured JSON', 11.5, '#e2672a')
    s.line(1075, 430, 1075, 558, '#e2672a', 1.6, end='arrow', start='arrow'); s.label_bg(1075, 500, 'Maps tool', 11.5, '#e2672a')
    s.line(290, 150, 520, 298, '#00a37f', 1.6, start='arrow'); s.label_bg(395, 205, 'title, creator, thumbnail', 11.5, '#00a37f')
    s.line(290, 610, 500, 432, INK2, 1.6, end='arrow'); s.label_bg(380, 530, 'images, audio, location', 11.5)
    s.line(620, 432, 620, 598, '#00a37f', 1.6, end='arrow'); s.label_bg(620, 520, 'directions link', 11.5, '#00a37f')
    s.save('fig_context')


# ───────────────────────── Fig: use case diagram ─────────────────────────
def actor(s, x, y, name, sub=None):
    s.circle(x, y - 46, 13, '#ffffff', INK, 1.6)
    s.line(x, y - 33, x, y + 2, INK, 1.6)
    s.line(x - 20, y - 20, x + 20, y - 20, INK, 1.6)
    s.line(x, y + 2, x - 16, y + 30, INK, 1.6)
    s.line(x, y + 2, x + 16, y + 30, INK, 1.6)
    ls = wrap(name, 150, 13, 700)
    s.lines(x, y + 50, ls, size=13, weight=700, anchor='middle')
    if sub:
        s.text(x, y + 50 + len(ls) * 17, sub, size=11.5, anchor='middle', color=INK2)


def usecase(s, cx, cy, t, ref, theme='blue', rx=128, ry=29):
    fill, stroke = THEMES[theme]
    s.ellipse(cx, cy, rx, ry, fill, stroke, 1.4)
    ls = wrap(t, rx * 1.65, 12.5, 600)
    yy = cy - (len(ls) - 1) * 8 + (0 if not ref else -5)
    s.lines(cx, yy + 4, ls, size=12.5, weight=600, anchor='middle', lh=15.5)
    if ref:
        s.text(cx, yy + 4 + len(ls) * 15.5, ref, size=10.5, anchor='middle', color=stroke)


def fig_usecase():
    s = Svg(1560, 1010)
    s.text(30, 32, 'Use case diagram: Recipe Genie (implemented scope)', size=17, weight=700)
    s.rect(250, 50, 1000, 940, '#fbfbfc', MUTED, rx=6, sw=1.4)
    s.text(270, 76, 'Recipe Genie', size=14, weight=700, color=INK2)
    P = [('Register and log in', 'F1.1', 105), ('Manage allergies and consent', 'F1.2, F1.4', 175),
         ('Set diet type and routine', 'F1.3', 245), ('Get recipe from a video link', 'F2.1 to F2.4', 345),
         ('Get recipe from a food photo', 'F3.1', 415), ('Get dish ideas by mood', 'F3.2, F3.3', 485),
         ('Cook step by step', 'F5.1, F5.3', 625), ('Save, rate and log the meal', 'F5.5', 695),
         ('Find shops for missing items', 'F6.1, F6.2', 800), ('Find restaurants for the dish', 'F6.3', 870),
         ('Delete health data or account', 'NF3, BR3', 950)]
    PX, SX = 520, 975
    for t, r, y in P:
        usecase(s, PX, y, t, r)
    S = {'ai': ('Analyse input with Gemini', 'F2.2, F3.1', 350), 'allergy': ('Check allergies and diet', 'F4.1, F4.2, BR1', 450),
         'swap': ('Apply a safe swap', 'F4.3', 535), 'timer': ('Time each step', 'F5.2', 625),
         'ask': ('Ask Genie mid-cook', 'F5.4', 715), 'dir': ('Get directions', 'F6.4', 800)}
    for k, (t, r, y) in S.items():
        usecase(s, SX, y, t, r, 'amber')
    actor(s, 120, 520, 'Cook', 'primary actor')
    for t, r, y in P:
        s.line(146, 500, PX - 128, y, INK2, 1.2)
    RX, LX = PX + 128, SX - 128

    def dep(x1, y1, x2, y2):
        s.line(x1, y1, x2, y2, INK2, 1.2, dash='6 4', end='open')
    # inputs include analysis (one label for the bundle)
    for y in (345, 415, 485):
        dep(RX, y, LX - 2, 350)
    s.label_bg(780, 366, '«include»', 11, INK2, italic=True)
    # analysis includes the allergy check; a safe swap extends it
    dep(SX, 379, SX, 420)
    s.label_bg(SX + 46, 404, '«include»', 11, INK2, italic=True)
    dep(SX, 506, SX, 480)
    s.label_bg(SX + 44, 498, '«extend»', 11, INK2, italic=True)
    # cooking includes timers; asking Genie extends cooking
    dep(RX, 625, LX - 2, 625)
    s.label_bg(748, 621, '«include»', 11, INK2, italic=True)
    dep(LX + 10, 710, RX - 6, 636)
    s.label_bg(760, 683, '«extend»', 11, INK2, italic=True)
    # directions extend both searches
    dep(LX, 800, RX + 2, 800)
    dep(LX + 12, 812, RX - 4, 862)
    s.label_bg(748, 796, '«extend»', 11, INK2, italic=True)
    # secondary actors
    actor(s, 1400, 205, 'Social media platform', 'secondary')
    actor(s, 1400, 475, 'Gemini (Firebase AI Logic)', 'secondary')
    actor(s, 1400, 905, 'Google Maps', 'secondary')
    s.line(RX - 8, 334, 1376, 190, INK2, 1.2)
    s.line(SX + 128, 350, 1376, 460, INK2, 1.2)
    s.line(SX + 128, 715, 1376, 475, INK2, 1.2)
    s.line(RX - 4, 810, 1376, 885, INK2, 1.2)
    s.line(RX - 4, 878, 1376, 893, INK2, 1.2)
    s.line(SX + 128, 805, 1376, 878, INK2, 1.2)
    s.save('fig_usecase')


# ───────────────────────── Fig: class diagram ─────────────────────────
def uml(s, x, y, w, name, attrs=(), ops=(), stereo=None, theme='white', size=12):
    fill, stroke = THEMES[theme]
    lh = size * 1.38
    head = 30 + (16 if stereo else 0)
    h = head + 10 + len(attrs) * lh + (10 + len(ops) * lh if ops else 0) + 6
    s.rect(x, y, w, h, '#ffffff', stroke, rx=6, sw=1.4)
    s.add(f'<rect x="{x}" y="{y}" width="{w}" height="{head}" rx="6" fill="{fill}" stroke="{stroke}" stroke-width="1.4"/>')
    if stereo:
        s.text(x + w / 2, y + 17, f'«{stereo}»', size=11, anchor='middle', color=INK2, italic=True)
    s.text(x + w / 2, y + head - 10, name, size=13.5, weight=700, anchor='middle')
    yy = y + head + 6 + size
    for a in attrs:
        s.text(x + 10, yy, a, size=size, color=INK, family='Menlo, monospace')
        yy += lh
    if ops:
        s.line(x, yy - size + 4, x + w, yy - size + 4, stroke, 1.1)
        yy += 10
        for o in ops:
            s.text(x + 10, yy, o, size=size, color=INK, family='Menlo, monospace')
            yy += lh
    return (x, y, w, h)


def fig_class():
    s = Svg(1760, 1250)
    s.text(30, 32, 'UML class diagram: main services and domain model (as implemented in lib/)', size=17, weight=700)
    A = uml(s, 30, 60, 330, 'AppState', ['- repo: UserRepository?', '- genie: GenieService', '- places: PlaceFinder',
            '+ profile: DietProfile', '+ saved, history: List<RecipeRecord>', '+ hasConsent: bool'],
            ['+ signUp() / signIn() / signOut()', '+ setConsent(value)', '+ upsertAllergy(a) / removeAllergy(x)',
             '+ deleteHealthData()', '+ deleteAccount(password)'], 'ChangeNotifier', 'violet', 11.5)
    G = uml(s, 400, 60, 400, 'GenieService', ['- config: GenieConfig', '- resolver: LinkResolver', '- _ideaPrefetch: Map<String, Future<Recipe>>'],
            ['+ fromVideo(link, profile): Future<Recipe>', '+ fromPhoto(bytes, profile): Future<Recipe>',
             '+ suggestByMood(text, profile): Future<MoodResult>', '+ prefetchIdea(idea, text, profile)',
             '+ recipeForIdea(idea, text, profile): Future<Recipe>', '- _generate(content, tools): Future<Map>'], 'service', 'aqua', 11.5)
    C = uml(s, 840, 60, 410, 'AllergyChecker', [],
            ['+ check(recipe, profile): List<AllergyWarning>', '+ safeSwapsFor(recipe, ing, clash, avoid): List<SafeSwap>',
             '+ applySwaps(recipe, chosen): Recipe', '+ hasSevere(recipe, profile): bool'], 'service', 'aqua', 11.5)
    L = uml(s, 840, 262, 410, 'AllergenLexicon', ['- _keywords, _exclusions, _freeFrom'],
            ['+ detect(name): Set<Allergen>  {static}', '+ allergensOf(i): Set<Allergen>  {static}'], 'utility', 'aqua', 11.5)
    PF = uml(s, 1290, 60, 440, 'PlaceFinder', ['- _cache: Map<String, (DateTime, PlaceResult)>', '- _inFlight: Map<String, Future<PlaceResult>>'],
             ['+ findShops(area, missing): Future<PlaceResult>', '+ findRestaurants(area, dish): Future<PlaceResult>',
              '+ directionsUri(place): Uri', '+ clearCache()'], 'service', 'aqua', 11.5)
    R = uml(s, 30, 400, 330, 'UserRepository', ['- uid: String'],
            ['+ setConsent(value)', '+ saveDiet(profile)', '+ recordOpened(recipe)', '+ finishCooking(recipe, rating, save)',
             '+ logMeal(recipe, slot)', '+ deleteHealthData()', '+ deleteEverything()'], 'repository', 'aqua', 11.5)
    LR = uml(s, 400, 400, 300, 'LinkParser / LinkResolver', [],
             ['+ parse(text): VideoLink?  {static}', '+ resolve(link): Future<VideoMeta>'], 'service', 'aqua', 11.5)
    P = uml(s, 1290, 330, 440, 'Place', ['name, address: String', 'kind: PlaceKind', 'distanceKm, rating: double?',
            'openingHours, cuisine: String?', 'openNow: bool?', 'stocks: List<String>', 'mapsUri: Uri?'], [], None, 'amber', 11.5)
    D = uml(s, 30, 700, 300, 'DietProfile', ['dietType: DietType', 'dailyCalorieGoal: int', 'routine: MealRoutine', 'allergies: List<Allergy>'],
            [], None, 'amber', 11.5)
    RC = uml(s, 660, 640, 380, 'Recipe', ['id, title, cuisine: String', 'servings, totalMinutes: int', 'difficulty: Difficulty',
             'nutrition: Nutrition', 'source: RecipeSource', 'ingredients: List<RecipeIngredient>', 'steps: List<RecipeStep>'],
             ['+ toJson() / fromJson(json)'], None, 'amber', 11.5)
    RS = uml(s, 1090, 640, 300, 'RecipeSource', ['kind: SourceKind', 'platform: SourcePlatform?', 'url, creator: String?', 'inputMode: InputMode'],
             [], None, 'amber', 11.5)
    W = uml(s, 1440, 640, 290, 'AllergyWarning', ['item: RecipeIngredient', 'allergen: Allergen', 'severity: Severity', 'swaps: List<SafeSwap>'],
            [], None, 'amber', 11.5)
    AL = uml(s, 30, 930, 300, 'Allergy', ['allergen: Allergen', 'severity: Severity'], [], None, 'amber', 11.5)
    EN = uml(s, 360, 880, 250, 'Allergen', ['peanuts, treeNuts, milk, eggs,', 'gluten, soya, fish, crustaceans,',
             'molluscs, sesame, mustard,', 'celery, lupin, sulphites'], [], 'enumeration', 'amber', 11.5)
    RI = uml(s, 660, 960, 300, 'RecipeIngredient', ['ingredient: Ingredient', 'quantity: double', 'unit: String'], [], None, 'amber', 11.5)
    ST = uml(s, 1090, 870, 300, 'RecipeStep', ['instruction: String', 'durationSec: int', 'videoTimestampSec: int?'], [], None, 'amber', 11.5)
    SW = uml(s, 1440, 890, 290, 'SafeSwap', ['replacement: Ingredient', 'why: String'], [], None, 'amber', 11.5)
    IG = uml(s, 660, 1120, 300, 'Ingredient', ['id, name: String', 'allergens: Set<Allergen>'], [], None, 'amber', 11.5)

    def mult(x, y, t):
        s.text(x, y, t, size=11.5, color=INK2)
    # services
    s.line(360, 120, 398, 120, INK2, 1.3, end='open')                       # AppState -> GenieService
    s.line(195, A[1] + A[3], 195, 398, INK2, 1.3, end='open')               # AppState -> UserRepository
    s.poly([(195, 60), (195, 42), (1510, 42), (1510, 58)], INK2, 1.3, end='open')   # AppState -> PlaceFinder
    s.line(800, 120, 838, 120, INK2, 1.3, end='open')                       # GenieService -> AllergyChecker
    s.line(550, G[1] + G[3], 550, 398, INK2, 1.3, end='open')               # GenieService -> LinkParser
    s.line(1045, C[1] + C[3], 1045, 260, INK2, 1.3, end='open')             # AllergyChecker -> Lexicon
    s.label_bg(1045, 233, 'uses', 11, INK2, italic=True)
    s.line(1510, PF[1] + PF[3], 1510, 328, INK2, 1.3, dash='6 4', end='open')
    s.label_bg(1510, 284, '«returns»', 11, INK2, italic=True)
    s.line(760, G[1] + G[3], 760, 638, INK2, 1.3, dash='6 4', end='open')   # GenieService creates Recipe
    s.label_bg(760, 600, '«creates»', 11, INK2, italic=True)
    s.poly([(1250, 180), (1270, 180), (1270, 600), (1585, 600), (1585, 638)], INK2, 1.3, dash='6 4', end='open')
    s.label_bg(1430, 604, '«creates»', 11, INK2, italic=True)
    s.line(180, R[1] + R[3], 180, 698, INK2, 1.3, dash='6 4', end='open')   # repository persists profile
    s.label_bg(180, 652, '«persists»', 11, INK2, italic=True)
    # domain associations
    s.line(180, D[1] + D[3], 180, 928, INK2, 1.3, start='diamond', end='open'); mult(188, 922, '0..*')
    s.line(330, 968, 358, 968, INK2, 1.3, end='open')                       # Allergy -> Allergen
    s.line(800, RC[1] + RC[3], 800, 958, INK2, 1.3, start='diamond', end='open'); mult(808, 950, '1..*')
    s.poly([(1040, 800), (1240, 800), (1240, 868)], INK2, 1.3, start='diamond', end='open'); mult(1248, 862, '1..*')
    s.line(1040, 690, 1088, 690, INK2, 1.3, start='diamond', end='open')    # Recipe -> RecipeSource
    s.line(810, RI[1] + RI[3], 810, 1118, INK2, 1.3, end='open')            # RecipeIngredient -> Ingredient
    s.poly([(660, 1160), (485, 1160), (485, EN[1] + EN[3] + 2)], INK2, 1.3, end='open'); mult(494, 1030, '0..*')
    s.line(1585, W[1] + W[3], 1585, 888, INK2, 1.3, start='diamond', end='open'); mult(1592, 882, '0..*')
    s.poly([(1585, SW[1] + SW[3]), (1585, 1172), (962, 1172)], INK2, 1.3, end='open')   # SafeSwap -> Ingredient
    s.poly([(1440, 735), (1415, 735), (1415, 1010), (962, 1010)], INK2, 1.3, end='open')  # warning item
    # legend
    s.rect(30, 1040, 290, 190, '#ffffff', MUTED, rx=8, sw=1.0)
    s.text(46, 1064, 'Notation', size=12.5, weight=700)
    s.line(46, 1086, 110, 1086, INK2, 1.3, end='open'); s.text(120, 1090, 'association / uses', size=11.5)
    s.line(46, 1112, 110, 1112, INK2, 1.3, dash='6 4', end='open'); s.text(120, 1116, 'dependency', size=11.5)
    s.line(46, 1138, 110, 1138, INK2, 1.3, start='diamond'); s.text(120, 1142, 'composition', size=11.5)
    s.rect(46, 1158, 18, 14, THEMES['aqua'][0], THEMES['aqua'][1], rx=3, sw=1); s.text(72, 1170, 'service / repository', size=11.5)
    s.rect(46, 1182, 18, 14, THEMES['amber'][0], THEMES['amber'][1], rx=3, sw=1); s.text(72, 1194, 'domain model', size=11.5)
    s.rect(46, 1206, 18, 14, THEMES['violet'][0], THEMES['violet'][1], rx=3, sw=1); s.text(72, 1218, 'application state', size=11.5)
    s.save('fig_class')


# ───────────────────────── Fig: Firestore data model ─────────────────────────
def fig_datamodel():
    s = Svg(1500, 860)
    s.text(30, 32, 'Data model: Cloud Firestore and Cloud Storage, with the security rule on each path', size=17, weight=700)
    def coll(x, y, w, path, fields, rule, theme='blue'):
        fill, stroke = THEMES[theme]
        lh = 18
        h = 44 + len(fields) * lh + 46
        s.rect(x, y, w, h, '#ffffff', stroke, rx=8, sw=1.5)
        s.add(f'<rect x="{x}" y="{y}" width="{w}" height="34" rx="8" fill="{fill}" stroke="{stroke}" stroke-width="1.5"/>')
        s.text(x + 12, y + 22, path, size=13.5, weight=700, family='Menlo, monospace')
        yy = y + 54
        for f in fields:
            s.text(x + 14, yy, f, size=12, family='Menlo, monospace', color=INK)
            yy += lh
        s.line(x, yy - 6, x + w, yy - 6, THEMES['gray'][1], 1)
        for i, l in enumerate(wrap('Rule: ' + rule, w - 24, 11.5)):
            s.text(x + 12, yy + 12 + i * 15, l, size=11.5, color=RED if 'consent' in rule else INK2)
        return (x, y, w, h)
    U = coll(40, 70, 470, 'users/{uid}', ['name: string', 'email: string', 'healthConsent: bool', 'consentUpdatedAt: timestamp',
             'setupComplete: bool', 'settings: {readAloud, voiceCommands, keepAwake}', 'createdAt, updatedAt: timestamp'],
             'owner only; field names limited to this whitelist', 'violet')
    DI = coll(620, 70, 520, 'users/{uid}/private/diet', ['dietType: string', 'dailyCalorieGoal: int', 'allergies: [{allergen, severity}]',
              'routine: {goal, mealsPerDay, weekdayMinutes, ...}', 'updatedAt: timestamp'],
              'owner only; writes need healthConsent == true (UK GDPR Art. 9)', 'red')
    RE = coll(620, 330, 520, 'users/{uid}/recipes/{recipeId}', ['recipe: map (full Recipe JSON)', 'saved: bool, savedAt: timestamp',
              'rating: int (1-5), timesCooked: int', 'lastOpenedAt: timestamp'], 'owner only (library and history)', 'blue')
    ME = coll(620, 560, 520, 'users/{uid}/meals/{mealId}', ['title, emoji, imageUrl, recipeId: string', 'calories: int', 'slot: string, at: timestamp'],
              'owner only; needs consent; calories must be an int from 0 to 19999', 'red')
    SE = coll(40, 500, 470, 'users/{uid}/sessions/{sessionId}', ['recipeId, title: string', 'startedAt, finishedAt: timestamp',
              'stepTimers: [{stepNo, elapsedSec}]'], 'owner only (cooking journey log)', 'blue')
    ST = coll(1170, 70, 300, 'Storage: users/{uid}/images/{file}', ['image bytes (photo input)'],
              'owner only; image/* only; under 10 MB', 'orange')
    DEN = coll(1170, 330, 300, '/{document=**}', ['anything else'], 'deny all reads and writes', 'gray')
    for b in (DI, RE, ME):
        s.poly([(510, 140), (570, 140), (570, b[1] + 17), (618, b[1] + 17)], INK2, 1.3, end='open')
    s.poly([(275, U[1] + U[3]), (275, 498)], INK2, 1.3, end='open')
    s.label_bg(570, 120, 'subcollections', 11.5)
    s.rect(40, 740, 1430, 90, '#fbfbfc', MUTED, rx=8, sw=1.0)
    s.para(58, 768, 'Every path is keyed by the Firebase Auth uid, so BR3 (only the owner can read or change a profile) is enforced on the '
           'server by security rules, not only by the app. Turning consent off or choosing "Delete health data" removes private/diet and '
           'all meals (right to erasure); "Delete account" removes every document, the stored images and the Auth user.', 1390, 12.5, color=INK)
    s.save('fig_datamodel')


# ───────────────────────── Fig: CI pipeline ─────────────────────────
def fig_ci():
    s = Svg(1560, 420)
    s.text(30, 32, 'Continuous integration: .github/workflows/ci.yml (runs on every push and pull request)', size=17, weight=700)
    steps = [('Trigger', 'push or pull request to main'), ('Checkout', 'actions/checkout'), ('Set up Flutter', 'pinned stable 3.47.x, cached'),
             ('Install', 'flutter pub get'), ('Format check', 'dart format (advisory for now)'), ('Static analysis', 'flutter analyze (lints, zero issues)'),
             ('Unit tests', 'flutter test --coverage'), ('Coverage report', 'lcov uploaded as an artefact')]
    x = 30
    for i, (t, b) in enumerate(steps):
        theme = 'gray' if i == 0 else ('aqua' if i in (5, 6) else 'blue')
        card(s, x, 70, 170, 110, t, [b], theme, 14, 12, center=True)
        if i < len(steps) - 1:
            s.line(x + 170, 125, x + 190, 125, INK2, 1.6, end='arrow')
        x += 190
    s.rect(30, 220, 1500, 170, '#fbfbfc', MUTED, rx=10, sw=1.0)
    s.text(50, 248, 'Outside the hosted pipeline (needs a device and the project\'s App Check debug token)', size=13.5, weight=700)
    card(s, 50, 266, 350, 104, 'backend_smoke_test', ['sign-up, rules, consent, recipe, Maps, clean-up'], 'white', 13.5, 12)
    card(s, 420, 266, 350, 104, 'genie_debug_test', ['video and mood regression checks'], 'white', 13.5, 12)
    card(s, 790, 266, 350, 104, 'perf_eval_test', ['repeated latency and grounding trials (NF1)'], 'white', 13.5, 12)
    card(s, 1160, 266, 350, 104, 'Merge rule (repository setting)', ['pull request needs green CI and one review'], 'violet', 13.5, 12)
    s.save('fig_ci')


# ───────────────────────── Fig: Gantt ─────────────────────────
def fig_gantt():
    import datetime as dt
    start, end = dt.date(2026, 10, 12), dt.date(2026, 12, 27)
    days = (end - start).days
    L, R, T = 330, 1540, 92
    s = Svg(1580, 760)
    s.text(30, 32, 'Project schedule, 16 October to 22 December 2026 (planned)', size=17, weight=700)
    def X(d): return L + (R - L) * ((d - start).days / days)
    # week grid
    d = start
    wk = 1
    while d < end:
        x = X(d)
        s.line(x, T - 10, x, 712, '#e6e8eb', 1)
        s.text(x + 4, T - 18, f'w/c {d.day} {d.strftime("%b")}', size=11, color=INK2)
        d += dt.timedelta(days=7)
        wk += 1
    rows = [
        ('Task 1  Select and evaluate baseline', dt.date(2026, 10, 16), dt.date(2026, 11, 6), 'gray'),
        ('Market research and problem framing', dt.date(2026, 10, 19), dt.date(2026, 11, 6), 'gray'),
        ('Task 2  Requirements and SRS v1', dt.date(2026, 11, 2), dt.date(2026, 11, 22), 'blue'),
        ('Task 3  Architecture and UML', dt.date(2026, 11, 9), dt.date(2026, 11, 27), 'blue'),
        ('Task 4  Plan, risks, COCOMO', dt.date(2026, 11, 16), dt.date(2026, 11, 27), 'blue'),
        ('Sprint 1  F1 account, consent, F4 allergy guard', dt.date(2026, 11, 23), dt.date(2026, 11, 29), 'aqua'),
        ('Sprint 2  F2 video, F3 photo and mood', dt.date(2026, 11, 30), dt.date(2026, 12, 6), 'aqua'),
        ('Sprint 3  F5 cooking, F6 nearby', dt.date(2026, 12, 7), dt.date(2026, 12, 13), 'aqua'),
        ('Task 7  CI pipeline and rules', dt.date(2026, 11, 23), dt.date(2026, 12, 13), 'violet'),
        ('Task 6  Testing and defect fixing', dt.date(2026, 11, 26), dt.date(2026, 12, 20), 'violet'),
        ('Performance tuning (NF1)', dt.date(2026, 12, 14), dt.date(2026, 12, 21), 'violet'),
        ('Task 8  Metrics and evaluation', dt.date(2026, 12, 14), dt.date(2026, 12, 21), 'amber'),
        ('Task 9  Legal, social, ethical review', dt.date(2026, 12, 10), dt.date(2026, 12, 18), 'amber'),
        ('Task 10  Report and submission', dt.date(2026, 12, 7), dt.date(2026, 12, 22), 'orange'),
    ]
    for i, (name, a, b, theme) in enumerate(rows):
        y = T + 8 + i * 42
        s.text(30, y + 20, name, size=12.5, weight=600 if name.startswith(('Task', 'Sprint')) else 400)
        fill, stroke = THEMES[theme]
        s.rect(X(a), y + 4, max(8, X(b + dt.timedelta(days=1)) - X(a)), 24, stroke, stroke, rx=5, sw=0, opacity=0.85)
    ms = [(dt.date(2026, 11, 6), 'Lab 4: leader and topic'), (dt.date(2026, 11, 27), 'Week 7: formative feedback'),
          (dt.date(2026, 12, 22), 'Submission 23:59')]
    for d, t in ms:
        x = X(d)
        s.line(x, T - 6, x, 712, RED, 1.4, dash='5 4')
        s.add(f'<path d="M{x},{T + 600 - 8} l9,9 l-9,9 l-9,-9 z" fill="{RED}"/>')
        s.label_bg(x, 736, t, 11.5, RED, weight=600)
    s.save('fig_gantt')


# ───────────────────────── Sequence diagram helpers ─────────────────────────
def tag(s, x, y, text, size=12, anchor='middle', color=INK, maxw=None, valign='bottom'):
    ls = wrap(text, maxw, size) if maxw else [text]
    lh = size * 1.3
    w = max(text_w(l, size) for l in ls) + 10
    h = len(ls) * lh + 4
    first = y - (len(ls) - 1) * lh if valign == 'bottom' else y
    x0 = x - w / 2 if anchor == 'middle' else (x - 5 if anchor == 'start' else x - w + 5)
    s.add(f'<rect x="{x0:.1f}" y="{first - size - 1:.1f}" width="{w:.1f}" height="{h:.1f}" rx="3" fill="#ffffff" fill-opacity="0.95"/>')
    for i, l in enumerate(ls):
        s.text(x, first + i * lh, l, size=size, anchor=anchor, color=color)


def lifeline(s, x, top, bottom, title, sub=None, theme='white', w=176, is_actor=False):
    if is_actor:
        actor(s, x, top + 62, title)
        y0 = top + 124
    else:
        fill, stroke = THEMES[theme]
        h = 58
        s.rect(x - w / 2, top, w, h, fill, stroke, rx=8, sw=1.4)
        ls = wrap(title, w - 14, 13, 700)
        block = len(ls) * 16 + (15 if sub else 0)
        yy = top + (h - block) / 2 + 12
        yy = s.lines(x, yy, ls, size=13, weight=700, anchor='middle', lh=16)
        if sub:
            s.text(x, yy + 1, sub, size=11, anchor='middle', color=INK2)
        y0 = top + h
    s.line(x, y0, x, bottom, MUTED, 1.2, dash='4 5')


def msg(s, x1, x2, y, label, ret=False, maxw=None):
    s.line(x1, y, x2, y, INK2, 1.4, dash='6 4' if ret else None, end='open' if ret else 'arrow')
    tag(s, (x1 + x2) / 2, y - 7, label, 12, maxw=maxw or max(130, abs(x2 - x1) - 20))


def self_msg(s, x, y, label, maxw=300, h=24):
    s.poly([(x, y), (x + 34, y), (x + 34, y + h), (x + 2, y + h)], INK2, 1.4, end='arrow')
    tag(s, x + 44, y + 4, label, 12, anchor='start', maxw=maxw, valign='top')


def frag(s, x, y, w, h, kind, guard=None):
    s.rect(x, y, w, h, 'none', INK2, rx=3, sw=1.2)
    tw = text_w(kind, 12, 700) + 20
    s.add(f'<path d="M{x},{y} h{tw:.1f} v14 l-7,7 h-{tw - 7:.1f} z" fill="#f4f5f7" stroke="{INK2}" stroke-width="1.2"/>')
    s.text(x + 8, y + 15, kind, size=12, weight=700)
    if guard:
        s.text(x + tw + 10, y + 16, f'[{guard}]', size=12, italic=True, color=INK2)


def frag_sep(s, x, w, y, guard=None):
    s.line(x, y, x + w, y, INK2, 1.1, dash='6 4')
    if guard:
        s.text(x + 10, y + 17, f'[{guard}]', size=12, italic=True, color=INK2)


def fig_seq_video():
    s = Svg(1680, 1010)
    s.text(30, 32, 'Sequence diagram: video link to a safe recipe card (F2, F4, BR1, BR2)', size=17, weight=700)
    top, bottom = 56, 990
    X = {'cook': 80, 'ui': 290, 'parser': 500, 'genie': 720, 'res': 940, 'ai': 1160, 'chk': 1370, 'repo': 1560}
    frag(s, 630, 352, 640, 190, 'par', 'YouTube link')
    frag_sep(s, 630, 640, 450)
    frag(s, 200, 612, 610, 132, 'alt', 'no recipe in the video')
    frag_sep(s, 200, 610, 684, 'recipe found')
    frag(s, 200, 884, 1460, 84, 'opt', 'signed in')
    lifeline(s, X['cook'], top, bottom, 'Cook', is_actor=True)
    lifeline(s, X['ui'], top, bottom, 'Recipe screens', 'home, Genie flow, card', 'blue')
    lifeline(s, X['parser'], top, bottom, 'LinkParser', 'static', 'aqua')
    lifeline(s, X['genie'], top, bottom, 'GenieService', None, 'aqua')
    lifeline(s, X['res'], top, bottom, 'LinkResolver', None, 'aqua')
    lifeline(s, X['ai'], top, bottom, 'Firebase AI Logic', 'Gemini model', 'orange')
    lifeline(s, X['chk'], top, bottom, 'AllergyChecker', None, 'aqua')
    lifeline(s, X['repo'], top, bottom, 'UserRepository', 'Cloud Firestore', 'orange', w=170)
    msg(s, X['cook'], X['ui'], 214, 'share or paste a video link (F2.1)')
    msg(s, X['ui'], X['parser'], 254, 'parse(text)')
    msg(s, X['parser'], X['ui'], 290, 'VideoLink: platform, id', ret=True)
    msg(s, X['ui'], X['genie'], 330, 'fromVideo(link, profile)')
    msg(s, X['genie'], X['res'], 392, 'resolve(link)')
    msg(s, X['res'], X['genie'], 428, 'title, creator, thumbnail', ret=True)
    msg(s, X['genie'], X['ai'], 490, 'generateContentStream(video URL, diet, response schema)')
    msg(s, X['ai'], X['genie'], 526, 'JSON chunks, streamed', ret=True)
    self_msg(s, X['genie'], 562, 'check required fields; attach the link and creator (BR2)', maxw=330)
    msg(s, X['genie'], X['ui'], 660, '"No recipe in this video" (F2.4)', ret=True)
    msg(s, X['genie'], X['ui'], 728, 'Recipe', ret=True)
    msg(s, X['ui'], X['chk'], 784, 'check(recipe, profile) (F4.1)')
    msg(s, X['chk'], X['ui'], 820, 'warnings: ingredient, allergen, severity, safe swaps (F4.2, F4.3)', ret=True)
    msg(s, X['ui'], X['cook'], 862, 'card: warning first (BR1), creator credit', ret=True, maxw=200)
    msg(s, X['ui'], X['repo'], 940, 'recordOpened(recipe): users/{uid}/recipes (BR3)')
    # UML note for the TikTok / Instagram path
    nx, ny, nw, nh = 1300, 362, 360, 108
    s.add(f'<path d="M{nx},{ny} h{nw - 16} l16,16 v{nh - 16} h-{nw} z" fill="#fffbe6" stroke="{INK2}" stroke-width="1.2"/>')
    s.add(f'<path d="M{nx + nw - 16},{ny} v16 h16" fill="none" stroke="{INK2}" stroke-width="1.2"/>')
    s.para(nx + 12, ny + 24, 'TikTok and Instagram: resolve() finishes first, then its caption and cover frame go to Gemini '
           'with the URL context and Google Search tools.', nw - 30, 12, color=INK)
    s.save('fig_seq_video')


def fig_seq_nearby():
    s = Svg(1400, 1010)
    s.text(30, 32, 'Sequence diagram: nearby shops with cache, shared requests and a grounding retry (F6, BR5)', size=17, weight=700)
    top, bottom = 56, 990
    X = {'cook': 80, 'nb': 300, 'loc': 520, 'pf': 760, 'ai': 1030, 'maps': 1270}
    frag(s, 210, 412, 920, 420, 'alt', 'same search in the last 10 minutes')
    frag_sep(s, 210, 920, 482, 'same search already running')
    frag_sep(s, 210, 920, 546, 'otherwise')
    frag(s, 680, 648, 430, 92, 'opt', 'no Google Maps sources')
    lifeline(s, X['cook'], top, bottom, 'Cook', is_actor=True)
    lifeline(s, X['nb'], top, bottom, 'NearbyScreen', None, 'blue')
    lifeline(s, X['loc'], top, bottom, 'LocationService', None, 'aqua')
    lifeline(s, X['pf'], top, bottom, 'PlaceFinder', None, 'aqua')
    lifeline(s, X['ai'], top, bottom, 'Firebase AI Logic', 'Gemini + Google Maps tool', 'orange', w=200)
    lifeline(s, X['maps'], top, bottom, 'Maps app', 'Apple or Google Maps', 'gray')
    msg(s, X['cook'], X['nb'], 214, 'open Nearby with missing items (F6.1)')
    msg(s, X['nb'], X['loc'], 254, 'currentArea()')
    self_msg(s, X['loc'], 274, 'last fix if under 5 min old, else a low-accuracy fix (8 s limit); read only while Nearby is open (BR5)', maxw=300)
    msg(s, X['loc'], X['nb'], 350, 'SearchArea(lat, lng)', ret=True)
    msg(s, X['nb'], X['pf'], 390, 'findShops(area, missing)')
    msg(s, X['pf'], X['nb'], 462, 'cached PlaceResult (0.00 s)', ret=True)
    msg(s, X['pf'], X['nb'], 528, 'the same in-flight Future', ret=True)
    msg(s, X['pf'], X['ai'], 598, 'generateContent(prompt, Maps tool, latLng, thinking: medium)')
    msg(s, X['ai'], X['pf'], 634, 'answer + grounding sources', ret=True)
    msg(s, X['pf'], X['ai'], 690, 'retry with default thinking')
    msg(s, X['ai'], X['pf'], 726, 'grounded answer', ret=True)
    self_msg(s, X['pf'], 756, 'parse places, attach Maps links, cache for 10 min', maxw=300)
    msg(s, X['pf'], X['nb'], 816, 'PlaceResult', ret=True)
    msg(s, X['nb'], X['cook'], 886, 'shops: distance, open now, rating, Maps credit (F6.2)', ret=True, maxw=200)
    msg(s, X['cook'], X['nb'], 926, 'tap Directions')
    msg(s, X['nb'], X['maps'], 962, 'open a deep link to the place (F6.4)')
    s.save('fig_seq_nearby')


# ───────────────────────── Charts (dataviz palette) ─────────────────────────
C_NEW, C_OLD = '#257de0', '#f47230'
T1, T2, GRID = '#191919', '#666666', '#e7e7e7'


def hbar(s, x0, y, length, h, color):
    r = min(4, length / 2, h / 2)
    if length <= 0.5:
        s.add(f'<rect x="{x0}" y="{y}" width="1.5" height="{h}" fill="{color}"/>')
        return
    s.add(f'<path d="M{x0},{y} h{length - r:.1f} a{r},{r} 0 0 1 {r},{r} v{h - 2 * r:.1f} a{r},{r} 0 0 1 -{r},{r} h-{length - r:.1f} z" fill="{color}"/>')


def legend(s, x, y, items):
    for label, color in items:
        s.add(f'<rect x="{x}" y="{y - 11}" width="14" height="14" rx="3" fill="{color}"/>')
        s.text(x + 22, y + 1, label, size=13, color=T1)
        x += 22 + text_w(label, 13) + 30


def fig_metrics():
    s = Svg(1500, 630)
    s.text(30, 32, 'Code metrics: baseline sample against Recipe Genie (lib/ only, generated code excluded)', size=17, weight=700, color=T1)
    legend(s, 30, 66, [('Baseline (ai_recipe_generation)', C_OLD), ('Recipe Genie', C_NEW)])
    panels = [('Source lines of code', 'size, not quality', 3198, 9842, '{:,.0f}'),
              ('Functions and methods', 'size, not quality', 113, 418, '{:,.0f}'),
              ('Automated test cases', 'higher is better', 0, 31, '{:,.0f}'),
              ('Mean cyclomatic complexity', 'per function; lower is better', 2.35, 3.44, '{:.2f}'),
              ('Functions with complexity above 10', 'lower is better', 2, 25, '{:,.0f}'),
              ('Mean maintainability index', 'per function, 0 to 100; higher is better', 63.7, 64.4, '{:.1f}')]
    for i, (title, note, old, new, fmt) in enumerate(panels):
        col, row = i % 3, i // 3
        x, y = 30 + col * 490, 100 + row * 285
        s.text(x, y + 20, title, size=14.5, weight=700, color=T1)
        s.text(x, y + 40, note, size=12, color=T2)
        x0, maxlen = x + 120, 300
        top = max(old, new) * 1.0
        scale = maxlen / top if top else 0
        for j, (lab, val, color) in enumerate([('Baseline', old, C_OLD), ('Recipe Genie', new, C_NEW)]):
            by = y + 68 + j * 56
            s.text(x, by + 23, lab, size=12.5, color=T2)
            hbar(s, x0, by, val * scale, 36, color)
            s.text(x0 + val * scale + 8, by + 23, fmt.format(val), size=13, weight=600, color=T1)
        s.line(x0, y + 60, x0, y + 190, T2, 1)
        if title.startswith('Automated'):
            s.text(x0, y + 214, '21 unit tests and 10 integration tests', size=12, color=T2)
        if title.startswith('Mean maintainability'):
            s.text(x0, y + 214, 'Coleman et al. (1994) formula, 171-scale rescaled to 100', size=12, color=T2)
    s.save('fig_metrics')


def fig_latency(perf):
    S = perf['summary']
    def vals(*keys):
        out = []
        for k in keys:
            out += S[k]['values']
        return out
    rows = [
        ('Video link to recipe', '"low" thinking (current), n = 9', vals('video|low|lowfirst', 'video|low|medium'), C_NEW, 30),
        ('Video link to recipe', 'default thinking, n = 9', vals('video|default|lowfirst', 'video|default|medium'), C_OLD, 30),
        ('Mood text to three ideas', 'flash-lite (current), n = 9', vals('mood|app-defaults|lowfirst', 'mood|app-defaults|medium'), C_NEW, 5),
        ('Idea to full recipe, cold', '"low" thinking (current), n = 9', vals('idea|low|lowfirst', 'idea|low|medium'), C_NEW, None),
        ('Idea to full recipe, prefetched', 'tap 5 s after the ideas appear, n = 3', vals('idea-tap|prefetched-after-5s|lowfirst', 'idea-tap|prefetched-after-5s|medium'), C_NEW, None),
        ('Nearby shops, first version', '"low" thinking + retry, n = 3', vals('shops-e2e|app-defaults|lowfirst'), C_OLD, 3),
        ('Nearby shops, current', '"medium" thinking, n = 6', vals('shops-e2e|app-defaults|medium'), C_NEW, 3),
        ('Nearby shops, repeated', 'within 10 min (cache), n = 3', vals('shops-e2e|cache-hit|lowfirst', 'shops-e2e|cache-hit|medium'), C_NEW, 3),
    ]
    s = Svg(1500, 790)
    s.text(30, 32, 'Measured response times on the iPhone 18 Pro simulator, live Firebase project (December 2026)', size=17, weight=700, color=T1)
    legend(s, 30, 66, [('current setting', C_NEW), ('earlier or alternative setting', C_OLD)])
    lx = 30 + 22 + text_w('current setting', 13) + 30 + 22 + text_w('earlier or alternative setting', 13) + 30
    s.line(lx + 7, 52, lx + 7, 70, T1, 2.2)
    s.text(lx + 22, 67, 'NF1 target (SRS v1)', size=13, color=T1)
    L, R, T = 400, 1360, 100
    xmax = 55
    def X(v): return L + (R - L) * v / xmax
    rh = 76
    for t in range(0, xmax + 1, 5):
        s.line(X(t), T, X(t), T + rh * len(rows), GRID, 1)
        s.text(X(t), T + rh * len(rows) + 22, f'{t}', size=12, anchor='middle', color=T2)
    s.text((L + R) / 2, T + rh * len(rows) + 46, 'seconds from request to result', size=12.5, anchor='middle', color=T2)
    for i, (task, cfg, v, color, target) in enumerate(rows):
        y = T + i * rh + rh / 2
        s.text(30, y - 3, task, size=13.5, weight=700, color=T1)
        s.text(30, y + 15, cfg, size=12, color=T2)
        if target is not None:
            s.line(X(target), y - 24, X(target), y + 24, T1, 2.2)
        placed = []
        for val in sorted(v):
            cx = X(val)
            for dy in (0, -10, 10, -20, 20):
                if all((cx - px) ** 2 + (y + dy - py) ** 2 >= 11.5 ** 2 for px, py in placed):
                    break
            placed.append((cx, y + dy))
            s.circle(cx, y + dy, 5.5, color, '#ffffff', 2)
        med = sorted(v)[len(v) // 2] if len(v) % 2 else (sorted(v)[len(v) // 2 - 1] + sorted(v)[len(v) // 2]) / 2
        s.text(R + 14, y + 5, f'median {med:.1f} s', size=12.5, color=T1)
    s.text(X(30) + 6, T + 16, 'target 30 s', size=11.5, color=T1)
    s.text(X(5) + 6, T + 2 * rh + 16, 'target 5 s', size=11.5, color=T1)
    s.text(X(3) + 6, T + 5 * rh + 16, 'target 3 s', size=11.5, color=T1)
    s.save('fig_latency')


def fig_cocomo(est):
    rows = [('COCOMO 81 Basic, organic', est['basic']['organic']['effort']),
            ('COCOMO 81 Basic, semi-detached', est['basic']['semi-detached']['effort']),
            ('COCOMO 81 Basic, embedded', est['basic']['embedded']['effort']),
            ('COCOMO 81 Intermediate (EAF 1.38)', est['intermediate']['effort']),
            ('COCOMO II Post-Architecture (EAF 1.52)', est['cocomo2']['effort'])]
    cap = est['labour']['capacity_pm']
    s = Svg(1400, 470)
    s.text(30, 32, 'Effort estimates for 9.84 KSLOC against the team\'s planned capacity (person-months)', size=17, weight=700, color=T1)
    L, R, T = 360, 1290, 70
    xmax = 60
    def X(v): return L + (R - L) * v / xmax
    rh = 58
    for t in range(0, xmax + 1, 10):
        s.line(X(t), T, X(t), T + rh * len(rows), GRID, 1)
        s.text(X(t), T + rh * len(rows) + 22, f'{t}', size=12, anchor='middle', color=T2)
    for i, (name, v) in enumerate(rows):
        y = T + i * rh + 12
        s.text(30, y + 22, name, size=13.5, color=T1)
        hbar(s, L, y, X(v) - L, 34, C_NEW)
        s.text(X(v) + 8, y + 23, f'{v:.1f} PM', size=13, weight=600, color=T1)
    s.line(X(cap), T - 8, X(cap), T + rh * len(rows) + 4, T1, 2.2, dash='6 4')
    s.text(X(cap) + 8, T + rh * len(rows) + 44, f'planned capacity {cap:.1f} PM (4 students x 10 weeks x 12 h, an assumption)', size=12.5, color=T1)
    s.text(L, T + rh * len(rows) + 70, 'One person-month = 152 hours (Boehm et al., 2000).', size=12, color=T2)
    s.save('fig_cocomo')


fig_baseline()
fig_architecture()
fig_context()
fig_usecase()
fig_class()
fig_datamodel()
fig_ci()
fig_gantt()
fig_seq_video()
fig_seq_nearby()
fig_metrics()
DATA = sys.argv[2] if len(sys.argv) > 2 else '.'
fig_latency(json.load(open(os.path.join(DATA, 'perf.json'))))
fig_cocomo(json.load(open(os.path.join(DATA, 'estimates.json'))))
json.dump(sizes, open(os.path.join(OUT, 'sizes.json'), 'w'))
print('ok', len(sizes))
