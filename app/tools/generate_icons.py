"""Writes lib/ui/icons/app_icons.dart from SVG sources.

Sources (see THIRD_PARTY_LICENSES.md): lucide-static (ISC) and healthicons
(CC0). Usage, with the two npm packages unpacked side by side:

    pip install svgelements
    python tools/generate_icons.py <lucide/icons dir> <healthicons svg dir> [out]
"""
import re
import sys
from pathlib import Path as File

from svgelements import Arc, Circle, Close, CubicBezier, Line, Move, Path, QuadraticBezier

LUCIDE = File(sys.argv[1])
HEALTH = File(sys.argv[2])
OUT = File(sys.argv[3] if len(sys.argv) > 3 else 'lib/ui/icons/app_icons.dart')


def num(value):
    text = f'{value:.3f}'.rstrip('0').rstrip('.')
    return '0' if text in ('-0', '') else text


def commands(d):
    out = []
    for seg in Path(d):
        if isinstance(seg, Move):
            out.append(f'..moveTo({num(seg.end.x)}, {num(seg.end.y)})')
        elif isinstance(seg, Close):
            out.append('..close()')
        elif isinstance(seg, Line):
            out.append(f'..lineTo({num(seg.end.x)}, {num(seg.end.y)})')
        elif isinstance(seg, CubicBezier):
            points = (seg.control1, seg.control2, seg.end)
            out.append(f'..cubicTo({", ".join(num(v) for p in points for v in (p.x, p.y))})')
        elif isinstance(seg, QuadraticBezier):
            points = (seg.control, seg.end)
            out.append(f'..quadraticBezierTo({", ".join(num(v) for p in points for v in (p.x, p.y))})')
        elif isinstance(seg, Arc):
            for curve in seg.as_cubic_curves():
                points = (curve.control1, curve.control2, curve.end)
                out.append(f'..cubicTo({", ".join(num(v) for p in points for v in (p.x, p.y))})')
        else:
            raise ValueError(type(seg))
    return out


def lucide(name):
    text = (LUCIDE / f'{name}.svg').read_text()
    parts = []
    for tag, attrs in re.findall(r'<(path|circle)\b([^>]*?)/>', text, re.S):
        values = dict(re.findall(r'([\w-]+)="([^"]*)"', attrs))
        if tag == 'path':
            parts.append(values['d'])
        else:
            cx, cy, r = (float(values[k]) for k in ('cx', 'cy', 'r'))
            parts.append(Path(Circle(cx=cx, cy=cy, r=r)).d())
    return parts


def health(name):
    text = (HEALTH / f'{name}.svg').read_text()
    return re.findall(r'<path[^>]*?\sd="([^"]+)"', text, re.S)


# name: (view box, [(paths, style, stroke width, colour role)])
# style is 'stroke' or 'fill'; role is 'main' or 'accent'.
def stroke(paths, width=2, role='main'):
    return (paths, 'stroke', width, role)


def fill(paths, role='main'):
    return (paths, 'fill', 0, role)


HEART = ('M2 9.5a5.5 5.5 0 0 1 9.591-3.676.56.56 0 0 0 .818 0A5.49 5.49 0 0 1 22 9.5'
         'c0 2.29-1.5 4-3 5.5l-5.492 5.313a2 2 0 0 1-3 .019L5 15c-1.5-1.5-3-3.200-3-5.5z')

ICONS = {
    'home': (24, [stroke(lucide('house'))]),
    'movement': (48, [fill(health('filled/exercise/running'))]),
    'brain': (24, [stroke(lucide('brain'), 1.8)]),
    'bars': (24, [stroke(['M4 20v-6', 'M9 20V9', 'M14.5 20v-9', 'M20 20V4'], 2.2)]),
    'settings': (24, [stroke(lucide('settings'))]),
    'bell': (24, [stroke(lucide('bell'), 1.9)]),
    'bluetooth': (24, [stroke(lucide('bluetooth'))]),
    'wifi': (24, [stroke(lucide('wifi'), 2.4)]),
    'wifiOff': (24, [stroke(lucide('wifi-off'), 2.2)]),
    'user': (24, [stroke(lucide('user'))]),
    'sun': (24, [stroke(lucide('sun'))]),
    'moon': (24, [stroke(lucide('moon'))]),
    'more': (24, [stroke(lucide('ellipsis-vertical'), 2.4)]),
    'chevronRight': (24, [stroke(lucide('chevron-right'), 2.3)]),
    'check': (24, [stroke(lucide('check'), 2.6)]),
    'checkCircle': (24, [stroke(lucide('circle-check'), 1.9)]),
    'alertTriangle': (24, [stroke(lucide('triangle-alert'), 1.9)]),
    'alertCircle': (24, [stroke(['M12 2a10 10 0 1 0 0.001 0z', 'M12 7.500v5.5', 'M12 16.5h.01'], 1.9)]),
    'checkBadge': (24, [fill(['M12 1a11 11 0 1 0 0.001 0z']),
                        stroke(['M17 8.5l-6.5 6.800-3.500-3.500'], 2.4, 'accent')]),
    'heartPulse': (24, [stroke(lucide('heart-pulse'), 1.5)]),
    'heartSolid': (24, [fill([HEART]),
                        stroke(['M3.200 12.200H9.300l1.200-2.300 2.300 4.800 1.800-3.900 1 1.400h5.200'], 1.5, 'accent')]),
    # The healthicons lobes, with a wider trachea and branches of our own.
    'lungs': (48, [fill(health('filled/body/lungs')[:2]),
                   stroke(['M24 7v14', 'M24 21l-5 4.500', 'M24 21l5 4.500'], 3),
                   stroke(['M20 24.500l-5.500 5m2.400-2.200-.4 5.700M28 24.500l5.500 5m-2.400-2.200 .4 5.700'], 2, 'accent')]),
    'pulse': (24, [stroke(['M2 13h4l3-6 5 11 3-7 1.500 2H22'], 2.4)]),
    'running': (48, [fill(health('filled/exercise/running'))]),
    'shieldCheck': (24, [stroke(lucide('shield-check'), 1.9)]),
    'shieldAlert': (24, [stroke(lucide('shield-alert'), 1.9)]),
    'shield': (24, [stroke(lucide('shield'), 1.9)]),
    'chartLine': (24, [stroke(lucide('chart-line'), 2.1)]),
    'gyroscope': (24, [stroke(lucide('rotate-3d'), 2)]),
}

lines = [
    '// GENERATED by tools/generate_icons.py. Do not edit by hand.',
    '// Icons from lucide (ISC) and healthicons (CC0); see THIRD_PARTY_LICENSES.md.',
    "import 'package:flutter/widgets.dart';",
    '',
    '/// One drawing layer of an icon.',
    'class GlyphLayer {',
    '  const GlyphLayer(this.path, {this.stroke = 0, this.accent = false});',
    '',
    '  final Path Function() path;',
    '',
    '  /// Line width in view box units; 0 means the path is filled.',
    '  final double stroke;',
    '',
    "  /// Drawn in the icon's second colour, for details cut out of a solid shape.",
    '  final bool accent;',
    '}',
    '',
    'enum AppGlyph {',
    *[f'  {name},' for name in ICONS],
    '}',
    '',
    'const Map<AppGlyph, (double, List<GlyphLayer>)> kGlyphs = {',
]
functions = []
for name, (box, layers) in ICONS.items():
    lines.append(f'  AppGlyph.{name}: ({box}, [')
    for index, (paths, style, width, role) in enumerate(layers):
        fn = f'_{name}{index}'
        args = [fn]
        if style == 'stroke':
            args.append(f'stroke: {num(width)}')
        if role == 'accent':
            args.append('accent: true')
        lines.append(f'    GlyphLayer({", ".join(args)}),')
        body = [c for d in paths for c in commands(d)]
        functions.append(f'Path {fn}() => Path()\n  ' + '\n  '.join(body) + ';\n')
    lines.append('  ]),')
lines += ['};', '']
OUT.write_text('\n'.join(lines) + '\n' + '\n'.join(functions))
print(f'{len(ICONS)} icons written to {OUT}')
