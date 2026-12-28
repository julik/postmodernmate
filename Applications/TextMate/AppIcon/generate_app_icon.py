#!/usr/bin/env python3
"""Generate AppIcon.icon, PostmodernMate’s app icon (an Icon Composer document),
and the cog of the document icons (DocumentIcons/cog.svg).

The rounded square is a tablet with a white rim and a plum screen, with a large
cog on it and a silver pen. No small details: they are noise at Dock size.

It is drawn as three SVG layers, front to back: pen, cog and screen, each with a
dark mode variant. The rim is the icon’s background fill. Only the cog is Liquid
Glass, the pen has its own highlights. macOS cuts it to the rounded square.

The output is checked in; change this script and run it again rather than editing
the SVGs:

    python3 Applications/TextMate/AppIcon/generate_app_icon.py

Preview with Icon Composer, or render a rendition (Default, Dark, …) with
    "$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool" \\
        AppIcon.icon --export-image --output-file out.png --platform macOS \\
        --rendition Dark --width 512 --height 512 --scale 1

Note: icon.json uses only the *-specializations keys (fill-specializations,
image-name-specializations). A plain ‘fill’ or ‘image-name’ next to them
wins over the dark mode specialization.
"""
import json, math, os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT  = os.path.join(HERE, 'AppIcon.icon')
COG  = os.path.join(HERE, '..', 'DocumentIcons', 'cog.svg')
SIZE = 1024

PALETTES = {
	'light': {
		'screen': ('#43105f', '#6b1a6c', '#96307c'),
		'cog':    ('#f6eff8', '#d2b3d8', '#b583bd'),
		'ring':   ('#8f5299', '#f3e6f5'),
		'edge':   ('#ffffff', 0.75),
	},
	'dark': {
		'screen': ('#2c0a42', '#4c1250', '#701f5e'),
		'cog':    ('#e6d9ea', '#bd9ac5', '#9a69a4'),
		'ring':   ('#74407e', '#dccbe0'),
		'edge':   ('#ffffff', 0.5),
	},
}

def gradient (name, stops, x1, y1, x2, y2):
	body = ''.join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in stops)
	return f'<linearGradient id="{name}" gradientUnits="userSpaceOnUse" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{body}</linearGradient>'

def svg (defs, body):
	return f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" viewBox="0 0 {SIZE} {SIZE}"><defs>' + ''.join(defs) + '</defs>' + ''.join(body) + '</svg>\n'

def circle (cx, cy, r):
	return f'M {cx - r:.2f} {cy:.2f} a {r:.2f} {r:.2f} 0 1 0 {2 * r:.2f} 0 a {r:.2f} {r:.2f} 0 1 0 {-2 * r:.2f} 0 Z'

def cog_outline (cx, cy, R, teeth=8):
	"""Flat teeth with round valleys between them."""
	step, half, soft = 360 / teeth, 6.6, 1.7
	def at (r, deg):
		a = math.radians(deg)
		return cx + r * math.cos(a), cy + r * math.sin(a)
	chord  = R * math.sin(math.radians(step / 2 - half))
	sag    = R * math.cos(math.radians(step / 2 - half)) - 0.785 * R
	valley = (chord ** 2 + sag ** 2) / (2 * sag)
	d = []
	for i in range(teeth):
		mid = step / 2 + i * step
		vx, vy = at(0.785 * R + valley, mid + step / 2)     # center of the next valley
		def on_valley (corner, turn):
			px, py = at(R, corner)
			a = math.atan2(py - vy, px - vx) + turn
			return vx + valley * math.cos(a), vy + valley * math.sin(a)
		t = math.radians(5.5)
		a0, a1 = at(R, mid - half + soft), at(R, mid + half - soft)
		c0, c1 = at(R, mid - half), at(R, mid + half)
		v0, v1 = on_valley(mid + half, -t), on_valley(mid + step - half, t)
		n0     = at(R, mid + step - half)
		n1     = at(R, mid + step - half + soft)
		d.append(('M' if i == 0 else 'L') + f' {a0[0]:.2f} {a0[1]:.2f}')
		d.append(f'A {R} {R} 0 0 1 {a1[0]:.2f} {a1[1]:.2f} Q {c1[0]:.2f} {c1[1]:.2f} {v0[0]:.2f} {v0[1]:.2f}')
		d.append(f'A {valley:.2f} {valley:.2f} 0 0 0 {v1[0]:.2f} {v1[1]:.2f} Q {n0[0]:.2f} {n0[1]:.2f} {n1[0]:.2f} {n1[1]:.2f}')
	return ' '.join(d) + ' Z'

def cog (pal, cx, cy, R, edges=True):
	ring, hole = 0.53 * R, 0.345 * R
	hi, mid, lo = pal['cog']
	dark, light = pal['ring']
	color, alpha = pal['edge']
	defs = [
		gradient('face', [ (0, hi), (0.5, mid), (1, lo) ], cx - 0.6 * R, cy - R, cx + 0.5 * R, cy + R),
		gradient('ring', [ (0, dark), (1, light) ], cx - 0.35 * R, cy - ring, cx + 0.3 * R, cy + ring),
	]
	body = [
		f'<path fill="url(#face)" fill-rule="evenodd" d="{cog_outline(cx, cy, R)} {circle(cx, cy, ring)}"/>',
		f'<path fill="url(#ring)" fill-rule="evenodd" d="{circle(cx, cy, ring)} {circle(cx, cy, hole)}"/>',
	]
	if edges:
		body.append(f'<path fill="none" stroke="{color}" stroke-opacity="{alpha}" stroke-width="4" d="{circle(cx, cy, hole)}"/>')
	return defs, body

def app_cog (pal):
	return svg(*cog(pal, 452, 500, 318))

def screen (pal):
	a, b, c = pal['screen']
	inset, r = 66, 172
	body = [ f'<rect x="{inset}" y="{inset}" width="{SIZE - 2 * inset}" height="{SIZE - 2 * inset}" rx="{r}" fill="url(#screen)"/>' ]
	return svg([ gradient('screen', [ (0, a), (0.55, b), (1, c) ], 420, inset, 600, SIZE - inset) ], body)

def pen (pal):
	H = 47
	def metal (name, half, stops):
		return gradient(name, stops, -half, 0, half, 0)
	defs = [
		metal('barrel', H, [ (0, '#9b9ba3'), (0.12, '#d9d9de'), (0.34, '#ffffff'), (0.58, '#e9e9ee'), (0.82, '#a9a9b2'), (1, '#77777f') ]),
		metal('grip',   H, [ (0, '#66666e'), (0.15, '#a4a4ac'), (0.34, '#f2f2f5'), (0.55, '#b9b9c1'), (0.80, '#73737c'), (1, '#4b4b53') ]),
		metal('knob',  17, [ (0, '#6f6f78'), (0.38, '#f4f4f7'), (1, '#5d5d66') ]),
		metal('clip',  30, [ (0, '#19161c'), (0.4, '#5a545f'), (1, '#221f26') ]),
	]
	body = [
		'<g transform="translate(566 938) rotate(23.5) scale(1.1)">',
		'<rect x="-17" y="-760" width="34" height="80" rx="9" fill="url(#knob)"/>',
		f'<path fill="url(#barrel)" d="M {-H} -318 V -672 Q {-H} -704 {-H + 26} -704 H {H - 26} Q {H} -704 {H} -672 V -318 Z"/>',
		'<path fill="#2a2630" d="M -9 -34 L -6 -8 Q 0 2 6 -8 L 9 -34 Z"/>',
		f'<path fill="url(#grip)" d="M {-H} -312 C {-H} -210 -28 -110 -13 -30 H 13 C 28 -110 {H} -210 {H} -312 Z"/>',
		f'<rect x="{-H}" y="-320" width="{2 * H}" height="9" fill="#5c5c65"/>',
		'<g transform="translate(-44 0)"><path fill="url(#clip)" d="M -16 -440 V -640 Q -16 -690 34 -690 V -662 Q 14 -662 14 -636 V -440 Q 14 -424 -1 -424 Q -16 -424 -16 -440 Z"/></g>',
		'</g>',
	]
	return svg(defs, body)

ASSETS = os.path.join(OUT, 'Assets')
os.makedirs(ASSETS, exist_ok=True)
LAYERS = { 'pen': pen, 'cog': app_cog, 'screen': screen }
for name, pal in PALETTES.items():
	for layer, draw in LAYERS.items():
		with open(os.path.join(ASSETS, f'{layer}{"" if name == "light" else "-dark"}.svg'), 'w') as f:
			f.write(draw(pal))

DOC = { 'cog': ('#8a3a96', '#6b1a6c', '#4a1163'), 'ring': ('#3b0c50', '#b46bbd'), 'edge': ('#ffffff', 0.35) }
with open(COG, 'w') as f:
	f.write(svg(*cog(DOC, 512, 512, 500, edges=False)))

def group (title, name, glass, shadow):
	return {
		'name': title,
		'layers': [ { 'name': name, 'glass': glass, 'image-name-specializations': [ { 'value': f'{name}.svg' }, { 'appearance': 'dark', 'value': f'{name}-dark.svg' } ] } ],
		'shadow': { 'kind': 'neutral', 'opacity': shadow },
		'translucency': { 'enabled': False, 'value': 0.5 },
		'specular': glass,
	}

icon = {
	'fill-specializations': [
		{ 'value': { 'linear-gradient': [ 'display-p3:1.00,1.00,1.00,1.00', 'display-p3:0.90,0.89,0.92,1.00' ] } },
		{ 'appearance': 'dark', 'value': { 'linear-gradient': [ 'display-p3:0.27,0.25,0.30,1.00', 'display-p3:0.15,0.14,0.17,1.00' ] } },
	],
	'groups': [ group('Pen', 'pen', False, 0.6), group('Cog', 'cog', True, 0.5), group('Screen', 'screen', False, 0) ],
	'supported-platforms': { 'squares': [ 'macOS' ] },
}
with open(os.path.join(OUT, 'icon.json'), 'w') as f:
	json.dump(icon, f, indent=2)
