"""A small kit for the pictures of docs/developer/, in the style of architecture.svg (make.py runs them)."""
from xml.sax.saxutils import escape

K = {  # kind: (fill, stroke)
    'thalion': ('#e8eef7', '#5b7bb0'),
    'include': ('#fbe9e6', '#b04a3a'),
    'lib':     ('#f6f6f6', '#888888'),
    'am2cpu':  ('#fdf1dc', '#c08a2b'),
    'ours':    ('#e9f5ec', '#4f9a63'),
    'files':   ('#f1e9f7', '#8a5bb0'),
    'machine': ('#e3f0f4', '#3f8aa0'),
    'hw':      ('#ececec', '#666666'),
    'plain':   ('#ffffff', '#888888'),
    'note':    ('#fffbe6', '#c9b458'),
}


class Pic:
    def __init__(self, w, h, title):
        self.w, self.h, self.o = w, h, []
        self.text(24, 38, title, 20, bold=True)

    def text(self, x, y, s, size=12, bold=False, color='#333', anchor='start', mono=False):
        fw = ' font-weight="bold"' if bold else ''
        ff = ' font-family="Menlo, Consolas, monospace"' if mono else ''
        an = '' if anchor == 'start' else f' text-anchor="{anchor}"'
        self.o.append(f'  <text x="{x}" y="{y}" font-size="{size}"{fw}{ff}{an} fill="{color}" xml:space="preserve">{escape(s)}</text>')

    def box(self, x, y, w, h, kind, title=None, lines=(), size=12, tsize=14, center=False, dash=False, rx=6):
        f, s = K[kind]
        d = ' stroke-dasharray="4 3"' if dash else ''
        self.o.append(f'  <rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{f}" stroke="{s}"{d}/>')
        tx = x + w / 2 if center else x + 12
        an = 'middle' if center else 'start'
        ty = y + 20
        if title:
            self.text(tx, ty, title, tsize, bold=True, color='#222', anchor=an)
            ty += tsize + 4
        for ln in lines:
            mono = ln.startswith('`') and ln.endswith('`')
            self.text(tx, ty, ln.strip('`') if mono else ln, size, anchor=an, mono=mono)
            ty += size + 5
        return (x, y, w, h)

    def line(self, pts, arrow=True, dash=False, color='#555', width=1.5):
        d = 'M' + ' L'.join(f'{a},{b}' for a, b in pts)
        m = ' marker-end="url(#pfeil)"' if arrow else ''
        ds = ' stroke-dasharray="6 4"' if dash else ''
        self.o.append(f'  <path d="{d}" fill="none" stroke="{color}" stroke-width="{width}"{ds}{m}/>')

    def hline(self, x1, x2, y, label=None, color='#b04a3a'):
        self.o.append(f'  <line x1="{x1}" y1="{y}" x2="{x2}" y2="{y}" stroke="{color}" stroke-width="2" stroke-dasharray="8 5"/>')
        if label:
            wl = len(label) * 7 + 20
            mx = (x1 + x2) / 2
            self.o.append(f'  <rect x="{mx - wl / 2}" y="{y - 10}" width="{wl}" height="20" fill="#ffffff"/>')
            self.text(mx, y + 5, label, 13, bold=True, color=color, anchor='middle')

    def legend(self, x, y, items):
        for kind, label in items:
            f, s = K[kind]
            self.o.append(f'  <rect x="{x}" y="{y}" width="16" height="16" rx="3" fill="{f}" stroke="{s}"/>')
            self.text(x + 24, y + 13, label, 12)
            x += 24 + len(label) * 6.6 + 24

    def save(self, path):
        head = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {self.w} {self.h}" width="{self.w}" '
                f'height="{self.h}" font-family="Helvetica, Arial, sans-serif">\n'
                '  <defs>\n    <marker id="pfeil" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" '
                'markerHeight="7" orient="auto">\n      <path d="M0,0 L10,5 L0,10 z" fill="#555"/>\n'
                '    </marker>\n  </defs>\n'
                f'  <rect x="0" y="0" width="{self.w}" height="{self.h}" rx="12" fill="#ffffff"/>\n')
        open(path, 'w').write(head + '\n'.join(self.o) + '\n</svg>\n')
