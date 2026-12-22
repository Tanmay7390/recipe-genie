"""Lexical Dart metrics: SLOC, comments, functions, McCabe CC (approx.), Halstead volume, MI.

Usage: python3 -I dart_metrics.py <lib_dir> <out_json>
The lexer understands comments (incl. nested block comments), raw/triple strings and
string interpolation, so decisions inside ${...} are counted and string text is not.
"""
import json, math, os, re, sys

KEYWORDS = set("""abstract as assert async await base break case catch class const continue covariant default
deferred do dynamic else enum export extends extension external factory false final finally for Function get hide
if implements import in interface is late library mixin new null on operator part required rethrow return sealed set
show static super switch sync this throw true try type typedef var void when while with yield""".split())
OPS = sorted(""">>>= ...? ??= ~/= >>= <<= >>> ... ?.. => == != <= >= && || ?? ?. .. ++ -- += -= *= /= %= &= |= ^= ~/ << >>
{ } ( ) [ ] ; , . : ? + - * / % < > = ! & | ^ ~ @ #""".split(), key=len, reverse=True)

class Lexer:
    def __init__(self, src):
        self.s = src; self.i = 0; self.line = 1
        self.toks = []          # (kind, text, line, space_before)
        self.comment_lines = set(); self.code_lines = set()
    def peek(self, k=0):
        j = self.i + k
        return self.s[j] if j < len(self.s) else ''
    def adv(self, n=1):
        for _ in range(n):
            if self.i < len(self.s) and self.s[self.i] == '\n': self.line += 1
            self.i += 1
    def run(self, stop_on_brace=False):
        depth = 0
        while self.i < len(self.s):
            c = self.peek()
            if c in ' \t\r\n':
                self.adv(); continue
            if c == '/' and self.peek(1) == '/':
                self.comment_lines.add(self.line)
                while self.i < len(self.s) and self.peek() != '\n': self.adv()
                continue
            if c == '/' and self.peek(1) == '*':
                nest = 0
                while self.i < len(self.s):
                    self.comment_lines.add(self.line)
                    if self.peek() == '/' and self.peek(1) == '*': nest += 1; self.adv(2); continue
                    if self.peek() == '*' and self.peek(1) == '/':
                        nest -= 1; self.adv(2)
                        if nest == 0: break
                        continue
                    self.adv()
                continue
            sp = self.i > 0 and self.s[self.i - 1] in ' \t\r\n'
            if c in '\'"' or (c == 'r' and self.peek(1) in '\'"'):
                self.string(sp); continue
            m = re.match(r'[A-Za-z_$][A-Za-z0-9_$]*', self.s[self.i:self.i + 200])
            if m:
                w = m.group(0); self.emit('kw' if w in KEYWORDS else 'id', w, sp); self.adv(len(w)); continue
            m = re.match(r'0[xX][0-9a-fA-F]+|\d+(\.\d+)?([eE][+-]?\d+)?|\.\d+', self.s[self.i:self.i + 100])
            if m:
                self.emit('num', m.group(0), sp); self.adv(len(m.group(0))); continue
            for op in OPS:
                if self.s.startswith(op, self.i):
                    if stop_on_brace:
                        if op == '{': depth += 1
                        elif op == '}':
                            if depth == 0: self.adv(); return
                            depth -= 1
                    self.emit('op', op, sp); self.adv(len(op)); break
            else:
                self.adv()
    def emit(self, kind, text, sp):
        self.toks.append((kind, text, self.line, sp)); self.code_lines.add(self.line)
    def string(self, sp):
        raw = self.peek() == 'r'
        if raw: self.adv()
        q = self.peek()
        triple = self.s.startswith(q * 3, self.i)
        delim = q * 3 if triple else q
        start_line = self.line
        self.adv(len(delim))
        self.emit('str', 'S', sp)
        while self.i < len(self.s):
            self.code_lines.add(self.line)
            if not raw and self.peek() == '\\': self.adv(2); continue
            if self.s.startswith(delim, self.i): self.adv(len(delim)); break
            if not raw and self.peek() == '$' and self.peek(1) == '{':
                self.adv(2); self.run(stop_on_brace=True); continue
            if not raw and self.peek() == '$' and re.match(r'[A-Za-z_]', self.peek(1) or ' '):
                self.adv()
                m = re.match(r'[A-Za-z_$][A-Za-z0-9_$]*', self.s[self.i:self.i + 200])
                self.emit('id', m.group(0), False); self.adv(len(m.group(0))); continue
            if not triple and self.peek() == '\n': break
            self.adv()
        for l in range(start_line, self.line + 1): self.code_lines.add(l)

def analyse(path):
    src = open(path, encoding='utf-8').read()
    lx = Lexer(src); lx.run()
    toks = lx.toks
    lines = src.split('\n')
    blank = sum(1 for l in lines if not l.strip())
    sloc = len(lx.code_lines)
    comment_only = len(lx.comment_lines - lx.code_lines)

    # decisions
    dec = [0] * len(toks)
    stack = []  # brace kinds
    pending_switch = False
    paren_at_switch = []
    for k, (kind, t, ln, sp) in enumerate(toks):
        if kind == 'kw' and t in ('if', 'for', 'while', 'catch', 'when'): dec[k] = 1
        elif kind == 'kw' and t == 'case': dec[k] = 1
        elif kind == 'op' and t in ('&&', '||', '??', '??='): dec[k] = 1
        elif kind == 'op' and t == '?' and sp: dec[k] = 1
        elif kind == 'kw' and t == 'on' and k + 1 < len(toks) and toks[k + 1][0] == 'id':
            # `on Type {` without catch
            j = k + 1
            while j < len(toks) and toks[j][1] not in ('{', 'catch'): j += 1
            if j < len(toks) and toks[j][1] == '{': dec[k] = 1
        if kind == 'kw' and t == 'switch': pending_switch = True
        if kind == 'op' and t == '{':
            stack.append(['switch', 0] if pending_switch else ['b', 0]); pending_switch = False
        elif kind == 'op' and t == '}':
            if stack: stack.pop()
        elif kind == 'op' and t in ('(', '['):
            if stack: stack[-1][1] += 1
        elif kind == 'op' and t in (')', ']'):
            if stack: stack[-1][1] -= 1
        elif kind == 'op' and t == '=>' and stack and stack[-1][0] == 'switch' and stack[-1][1] == 0:
            # switch-expression arm; `case` arms in statements already counted
            dec[k] = 1

    # functions: headers at depth 0 (top level) or 1 inside a type body
    funcs = []
    depth = 0; kinds = []; header = []; paren = 0
    open_funcs = []  # (start_tok, depth_at_open, kind)
    arrow_funcs = []
    for k, (kind, t, ln, sp) in enumerate(toks):
        in_type = depth == 0 or (depth == 1 and kinds and kinds[0] == 'type')
        if kind == 'op' and t in ('(', '['): paren += 1
        if kind == 'op' and t in (')', ']'): paren -= 1
        in_arrow = bool(arrow_funcs) and arrow_funcs[-1][3] == depth
        if in_type and in_arrow and kind == 'op' and t == ';' and paren == 0:
            name, s0, l0, _ = arrow_funcs.pop()
            funcs.append((name, l0, ln, sum(dec[s0:k + 1]), s0, k))
            header = []
            continue
        if in_type and not in_arrow and paren == 0 and kind == 'op' and t in ('{', '=>', ';'):
            htxt = [x[1] for x in header]
            is_type = any(w in ('class', 'enum', 'mixin', 'extension') for w in htxt[:6])
            first_eq = next((i for i, x in enumerate(htxt) if x == '='), None)
            first_par = next((i for i, x in enumerate(htxt) if x == '('), None)
            is_getter = len(htxt) >= 2 and htxt[-2] == 'get'
            is_fn = (not is_type) and t in ('{', '=>') and (is_getter or (first_par is not None and (first_eq is None or first_par < first_eq)))
            name = None
            if is_fn:
                if is_getter: name = 'get ' + htxt[-1]
                else:
                    j = first_par - 1
                    while j >= 0 and htxt[j] in ('>',):  # generic method name<T>(
                        while j >= 0 and htxt[j] != '<': j -= 1
                        j -= 1
                    name = htxt[j] if j >= 0 else '?'
                    if j >= 2 and htxt[j - 1] == '.': name = htxt[j - 2] + '.' + name
            if t == '{':
                kinds.append('type' if is_type else ('fn' if is_fn else 'other')); depth += 1
                if is_fn: open_funcs.append([name, header[0][3] if header else k, depth, header[0][2] if header else ln])
            elif t == '=>' and is_fn:
                arrow_funcs.append([name, header[0][3] if header else k, header[0][2] if header else ln, depth])
            header = []
            continue
        if kind == 'op' and t == '{':
            depth += 1; kinds.append('blk'); continue
        if kind == 'op' and t == '}':
            if open_funcs and open_funcs[-1][2] == depth:
                name, s0, d, l0 = open_funcs.pop()
                funcs.append((name, l0, ln, sum(dec[s0:k + 1]), s0, k))
            depth -= 1
            if kinds: kinds.pop()
            if depth <= 1: header = []
            continue
        if in_type and paren >= 0:
            header.append((kind, t, ln, k))
    def halstead(seg):
        ops = [t for (kind, t, ln, sp) in seg if kind in ('kw', 'op') and t not in (')', ']', '}')]
        opnds = [t if kind != 'str' else 'S%d' % i for i, (kind, t, ln, sp) in enumerate(seg) if kind in ('id', 'num', 'str')]
        n1, n2, N1, N2 = len(set(ops)), len(set(opnds)), len(ops), len(opnds)
        return (N1 + N2) * math.log2(max(2, n1 + n2)), n1, n2, N1, N2
    def mi_of(V, G, L):
        return max(0.0, (171 - 5.2 * math.log(max(V, 1)) - 0.23 * G - 16.2 * math.log(max(L, 1))) * 100 / 171)
    fmi = []
    for (n, l0, l1, d, s0, e0) in funcs:
        seg = toks[s0:e0 + 1]
        V = halstead(seg)[0]; L = len({x[2] for x in seg})
        fmi.append((n, l0, l1, d + 1, round(V, 1), L, round(mi_of(V, d + 1, L), 1)))

    total_dec = sum(dec)
    V, n1, n2, N1, N2 = halstead(toks)
    G = total_dec + max(1, len(funcs))
    mi = mi_of(V, G, sloc)
    return dict(file=path, lines=len(lines), blank=blank, sloc=sloc, comment_lines=comment_only,
                functions=len(funcs), decisions=total_dec, cc_total=G,
                cc_funcs=fmi,
                halstead=dict(n1=n1, n2=n2, N1=N1, N2=N2, V=round(V, 1)), mi=round(mi, 1),
                todo=len(re.findall(r'\b(TODO|FIXME|HACK)\b', src)),
                prints=len(re.findall(r'\bprint\(', src)))

def main():
    root, out = sys.argv[1], sys.argv[2]
    res = []
    for d, _, fs in os.walk(root):
        for f in sorted(fs):
            if f.endswith('.dart'):
                res.append(analyse(os.path.join(d, f)))
    json.dump(res, open(out, 'w'), indent=1)
    fn = [c for r in res for c in r['cc_funcs']]
    tot = lambda k: sum(r[k] for r in res)
    sloc = tot('sloc')
    print(f"{root}\n files {len(res)}  lines {tot('lines')}  SLOC {sloc}  comment-only {tot('comment_lines')}  blank {tot('blank')}")
    print(f" functions {len(fn)}  decisions {tot('decisions')}  decisions/100 SLOC {100*tot('decisions')/sloc:.1f}")
    ccs = sorted(c[3] for c in fn)
    if ccs:
        print(f" CC mean {sum(ccs)/len(ccs):.2f}  median {ccs[len(ccs)//2]}  max {ccs[-1]}  >10: {sum(1 for c in ccs if c>10)}  >20: {sum(1 for c in ccs if c>20)}")
    mis = sorted(c[6] for c in fn)
    print(f" function MI mean {sum(mis)/len(mis):.1f}  median {mis[len(mis)//2]}  min {mis[0]}  MI<20: {sum(1 for m in mis if m<20)}  MI<10: {sum(1 for m in mis if m<10)}  Halstead V total {sum(r['halstead']['V'] for r in res):.0f}")
    big_f = sorted(fn, key=lambda c: c[6])[:6]
    print(' lowest MI:', '; '.join(f"{c[0]} L{c[1]}-{c[2]} CC{c[3]} MI{c[6]}" for c in big_f))
    print(f" TODO {tot('todo')}  print() {tot('prints')}  comment density {100*tot('comment_lines')/(sloc+tot('comment_lines')):.1f}%")
    top = sorted(fn, key=lambda c: -c[3])[:8]
    print(' top CC:', '; '.join(f"{c[0]}={c[3]}" for c in top))
    big = sorted(res, key=lambda r: -r['sloc'])[:5]
    print(' biggest:', '; '.join(f"{os.path.relpath(r['file'], root)} {r['sloc']} (MI {r['mi']})" for r in big))

main()
