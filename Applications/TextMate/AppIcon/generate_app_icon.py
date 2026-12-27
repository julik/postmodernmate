#!/usr/bin/env python3
"""Generate AppIcon.icon, PostmodernMate’s app icon (an Icon Composer document).

A writing tablet and a pen, by way of postmodernism: the tablet is a building
with the broken pediment of Philip Johnson’s AT&T Building, the pen is a fluted
column. Few, large, flat shapes and a plain background, so it stays readable at
Dock size and below.

It is drawn as two SVG layers so Liquid Glass gives them depth: pen and tablet,
each with a dark mode variant, on a light or dark background. macOS cuts it to
the rounded square.

AppIcon.icon is checked in; change this script and run it again rather than
editing the SVGs:

    python3 Applications/TextMate/AppIcon/generate_app_icon.py

Preview with Icon Composer, or render a rendition (Default, Dark, …) with
    "$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool" \
        AppIcon.icon --export-image --output-file out.png --platform macOS \
        --rendition Dark --width 512 --height 512 --scale 1

Note: icon.json uses only the *-specializations keys (fill-specializations,
image-name-specializations). A plain ‘fill’ or ‘image-name’ next to them
wins over the dark mode specialization.
"""
import json, os, sys

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), 'AppIcon.icon')
SIZE = 1024

PALETTES = {
	'light': {
		'page':    '#fff8e8',
		'side':    '#7b3fc4',
		'sphere':  '#c65be8',
		'cornice': '#ff7fa8',
		'text':    '#2b2350',
		'accent':  '#c65be8',
		'shaft':   ('#ffcf33', '#f2a900'),
		'capital': '#ff5a4a',
		'wood':    '#ffe3bd',
		'lead':    '#2b2350',
	},
	'dark': {
		'page':    '#f3e9d2',
		'side':    '#6a35b0',
		'sphere':  '#c65be8',
		'cornice': '#f0709a',
		'text':    '#2b2350',
		'accent':  '#b04bd4',
		'shaft':   ('#ffc928', '#e79f00'),
		'capital': '#ff5a4a',
		'wood':    '#f5d6aa',
		'lead':    '#2b2350',
	},
}

def svg (body):
	return f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" viewBox="0 0 {SIZE} {SIZE}">' + ''.join(body) + '</svg>\n'

def rect (x, y, w, h, fill, r=0):
	return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}"/>'

def shape (d, fill):
	return f'<path d="{d}" fill="{fill}"/>'

def line (d, color, width):
	return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"/>'

def tablet (pal):
	L, R, EAVES, FOOT = 186, 706, 372, 850
	MID, NOTCH, PEAK = (L + R) / 2, 92, 208
	front = f'M {L} {FOOT} V {EAVES} L {MID - NOTCH} {PEAK} A {NOTCH} {NOTCH} 0 0 0 {MID + NOTCH} {PEAK} L {R} {EAVES} V {FOOT} Z'
	depth = 48  # the side of the slab: the roof slope and the right wall, moved right
	side  = f'M {MID + NOTCH} {PEAK} h {depth} L {R + depth} {EAVES} V {FOOT} H {R} Z'
	return svg([
		shape(side, pal['side']),
		f'<circle cx="{MID}" cy="{PEAK - 8}" r="62" fill="{pal["sphere"]}"/>',
		shape(front, pal['page']),
		rect(L, EAVES, R - L, 46, pal['cornice']),
		line(f'M {L + 76} 512 H {L + 380}', pal['text'], 40),
		line(f'M {L + 76} 622 ' + ' '.join(f'q 32 {-62 if i % 2 == 0 else 62} 64 0' for i in range(4)), pal['accent'], 40),
		line(f'M {L + 76} 732 H {L + 216}', pal['text'], 40),
	])

def pen (pal):
	H = 66  # half the width
	light, deep = pal['shaft']
	body = [
		'<g transform="translate(520 800) rotate(38)">',
		shape(f'M {-H} -150 L 0 0 L {H} -150 Z', pal['wood']),
		shape(f'M {-H * 0.36:.0f} -54 L 0 0 L {H * 0.36:.0f} -54 Z', pal['lead']),
		rect(-H, -540, 2 * H, 392, light),
	]
	for x in (-H + 22, -11, H - 44):  # flutes
		body.append(rect(x, -506, 22, 324, deep, 11))
	body += [
		rect(-H - 16, -166, 2 * H + 32, 34, pal['capital'], 6),
		rect(-H - 16, -572, 2 * H + 32, 34, pal['capital'], 6),
		rect(-H - 38, -618, 2 * H + 76, 48, pal['capital'], 6),
		'</g>',
	]
	return svg(body)

ASSETS = os.path.join(OUT, 'Assets')
os.makedirs(ASSETS, exist_ok=True)
for name, pal in PALETTES.items():
	suffix = '' if name == 'light' else '-dark'
	for layer_name, draw in { 'pen': pen, 'tablet': tablet }.items():
		with open(os.path.join(ASSETS, f'{layer_name}{suffix}.svg'), 'w') as f:
			f.write(draw(pal))

def group (title, name, glass, shadow):
	return {
		'name': title,
		'layers': [ {
			'name': name,
			'glass': glass,
			'image-name-specializations': [ { 'value': f'{name}.svg' }, { 'appearance': 'dark', 'value': f'{name}-dark.svg' } ],
		} ],
		'shadow': { 'kind': 'neutral', 'opacity': shadow },
		'translucency': { 'enabled': False, 'value': 0.5 },
		'specular': glass,
	}

icon = {
	'fill-specializations': [
		{ 'value': { 'linear-gradient': [ 'display-p3:0.45,0.90,0.80,1.00', 'display-p3:0.25,0.76,0.70,1.00' ] } },
		{ 'appearance': 'dark', 'value': { 'linear-gradient': [ 'display-p3:0.17,0.10,0.30,1.00', 'display-p3:0.09,0.05,0.18,1.00' ] } },
	],
	'groups': [
		group('Pen',    'pen',    True, 0.5),
		group('Tablet', 'tablet', True, 0.4),
	],
	'supported-platforms': { 'squares': [ 'macOS' ] },
}
with open(os.path.join(OUT, 'icon.json'), 'w') as f:
	json.dump(icon, f, indent=2)
