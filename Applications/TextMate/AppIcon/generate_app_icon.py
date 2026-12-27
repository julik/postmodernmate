#!/usr/bin/env python3
"""Generate AppIcon.icon, PostmodernMate’s app icon (an Icon Composer document).

A writing tablet and a pen, by way of postmodernism: the tablet has the broken
pediment of Philip Johnson’s AT&T Building and stands on a plinth, the pen is a
fluted column, and the squiggles come from Ettore Sottsass’ Bacterio laminate
for Memphis. The daisy in the pediment is a nod to TextMate’s icon.

It is drawn as three SVG layers so Liquid Glass gives them depth: pen, tablet
and squiggles, each with a dark mode variant, on a light or dark background.
macOS cuts it to the rounded square.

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
import json, math, os, random, sys

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), 'AppIcon.icon')
SIZE = 1024

INK = '#17131f'

PALETTES = {
	'light': {
		'squiggle': INK,
		'page':     '#fff6e0',
		'side':     '#8e3fd1',
		'cornice':  '#ff7fb2',
		'plinth':   ('#ff7fb2', '#3b6bff'),
		'text':     ('#ff4b3e', '#3b6bff', '#8e3fd1', '#12a594'),
		'petal':    '#d65cf0',
		'barrel':   ('#ffd02e', '#f59a00'),
		'capital':  '#3b6bff',
		'ball':     '#ff4b3e',
		'wood':     '#ffe2b8',
		'check':    '#ffffff',
	},
	'dark': {
		'squiggle': '#5ce0c6',
		'page':     '#efe3c8',
		'side':     '#7a2fc0',
		'cornice':  '#f0639b',
		'plinth':   ('#f0639b', '#3560ee'),
		'text':     ('#e93f33', '#3560ee', '#7a2fc0', '#0e8f80'),
		'petal':    '#c64be2',
		'barrel':   ('#ffc71f', '#e58a00'),
		'capital':  '#4a78ff',
		'ball':     '#ff4b3e',
		'wood':     '#f3d3a4',
		'check':    '#f4ecff',
	},
}

STROKE = 16  # outlines


def svg (body):
	return f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" viewBox="0 0 {SIZE} {SIZE}">' + ''.join(body) + '</svg>\n'

def rect (x, y, w, h, fill, stroke=STROKE):
	outline = f' stroke="{INK}" stroke-width="{stroke}" stroke-linejoin="round"' if stroke else ''
	return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}"{outline}/>'

def path (d, fill='none', stroke=INK, width=STROKE):
	return f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{width}" stroke-linejoin="round" stroke-linecap="round"/>'

def squiggles (pal):
	"""Bacterio: short fat worms on a jittered grid, some beyond the edge."""
	rnd  = random.Random(1978)
	step = 146
	body = []
	for row in range(-1, 9):
		for col in range(-1, 9):
			x = (col + 0.5 * (row % 2)) * step + rnd.uniform(-20, 20)
			y = row * step * 0.88 + rnd.uniform(-20, 20)
			a, b = rnd.uniform(30, 42), rnd.uniform(24, 36)
			d = f'M {-a:.0f} 0 C {-a*0.6:.0f} {-b*1.6:.0f} {-a*0.1:.0f} {-b*1.2:.0f} 0 0 S {a*0.7:.0f} {b*1.5:.0f} {a:.0f} {-b*0.2:.0f}'
			body.append(f'<g transform="translate({x:.0f} {y:.0f}) rotate({rnd.uniform(0, 360):.0f})">' + path(d, stroke=pal['squiggle'], width=19) + '</g>')
	return svg(body)

def daisy (pal, x, y, radius):
	petals = 8
	body = [f'<g transform="translate({x} {y})">']
	for i in range(petals):
		body.append(f'<ellipse cx="0" cy="{-radius*0.6:.0f}" rx="{radius*0.27:.0f}" ry="{radius*0.4:.0f}" transform="rotate({i * 360 / petals})" fill="{pal["petal"]}" stroke="{INK}" stroke-width="11"/>')
	body.append(f'<circle r="{radius*0.33:.0f}" fill="{pal["barrel"][0]}" stroke="{INK}" stroke-width="11"/></g>')
	return ''.join(body)

def tablet (pal):
	W, TOP, BOTTOM = 270, -170, 300  # half the width, shoulders, foot
	NOTCH, PEAK = 98, -335
	outline = f'M {-W} {BOTTOM} V {TOP} L {-NOTCH} {PEAK} A {NOTCH} {NOTCH} 0 0 0 {NOTCH} {PEAK} L {W} {TOP} V {BOTTOM} Z'
	red, blue, purple, green = pal['text']

	def wave (x, y, count, half, height, color):
		d = f'M {x} {y}' + ''.join(f' q {half/2} {-height if i % 2 == 0 else height} {half} 0' for i in range(count))
		return path(d, stroke=color, width=26)

	def zigzag (x, y, count, half, height, color):
		d = f'M {x} {y}' + ''.join(f' l {half} {-height if i % 2 == 0 else height}' for i in range(count))
		return path(d, stroke=color, width=24)

	def bar (x, y, length, color):
		return path(f'M {x} {y} h {length}', stroke=color, width=30)

	return svg([
		'<g transform="translate(468 534) rotate(-7) scale(0.97)">',
		# the hard shadow of the slab, and the plinth it stands on
		f'<g transform="translate(40 26)">{path(outline, fill=pal["side"])}</g>',
		rect(-W - 34, BOTTOM, 2*W + 108, 54, pal['plinth'][0]),
		rect(-W - 74, BOTTOM + 54, 2*W + 188, 58, pal['plinth'][1]),
		path(outline, fill=pal['page']),
		rect(-W, TOP, 2*W, 44, pal['cornice']),
		# text
		bar(-205, -70, 120, red), bar(-30, -70, 210, blue),
		wave(-145, 5, 6, 46, 46, purple),
		bar(-145, 75, 60, green), bar(-30, 75, 110, red),
		zigzag(-145, 162, 5, 34, 36, blue),
		bar(-205, 230, 170, INK),
		daisy(pal, 0, PEAK - 18, 104),
		'</g>',
	])

def pen (pal):
	H = 58  # half the width
	light, deep = pal['barrel']
	body = [
		'<g transform="translate(548 742) rotate(35)">',
		# nib
		path(f'M {-H} -128 L 0 0 L {H} -128 Z', fill=pal['wood']),
		path('M -19 -42 L 0 0 L 19 -42 Z', fill=INK),
	]
	# checked ferrule
	cell = 2 * H / 4
	body.append(rect(-H, -186, 2*H, 58, pal['check']))
	for row in range(2):
		for col in range(4):
			if (row + col) % 2 == 0:
				body.append(rect(-H + col*cell, -186 + row*29, cell, 29, INK, stroke=0))
	# fluted shaft
	body.append(rect(-H, -506, 2*H, 320, light))
	for x in (-30, 0, 30):
		body.append(path(f'M {x} -472 V -220', stroke=deep, width=15))
	# capital, and a ball because it is 1981
	body += [
		rect(-H - 14, -542, 2*H + 28, 36, pal['check']),
		rect(-H - 32, -586, 2*H + 64, 44, pal['capital']),
		f'<circle cx="0" cy="-640" r="54" fill="{pal["ball"]}" stroke="{INK}" stroke-width="{STROKE}"/>',
		'</g>',
	]
	return svg(body)

ASSETS = os.path.join(OUT, 'Assets')
os.makedirs(ASSETS, exist_ok=True)
for name, pal in PALETTES.items():
	suffix = '' if name == 'light' else '-dark'
	for layer_name, draw in { 'pen': pen, 'tablet': tablet, 'squiggles': squiggles }.items():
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
		group('Pen',       'pen',       True,  0.5),
		group('Tablet',    'tablet',    True,  0.4),
		group('Squiggles', 'squiggles', False, 0),
	],
	'supported-platforms': { 'squares': [ 'macOS' ] },
}
with open(os.path.join(OUT, 'icon.json'), 'w') as f:
	json.dump(icon, f, indent=2)
