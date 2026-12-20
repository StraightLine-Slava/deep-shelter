"""Original, metre-scaled supply designs for the production catalog.

Positions below use fractions of the authored pickup envelope. The vertical
coordinate starts at its bottom. No shape changes the Jolt body or storage grid.
"""
import csv
from math import pi
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
with (ROOT / 'data/authoring/supply_styles.csv').open() as stream:
    STYLES = {row['id']: row for row in csv.DictReader(stream)}
PALETTE = dict(amber='F29837', red='D84638', rust='B95530', yellow='EEC64D',
               teal='268E90', pine='438555', blue='447FC0', ice='9ACDDA',
               mint='86BA87', marine='314B79', plum='91526C', olive='868F44',
               wood='975737', black='384049', copper='C76A41', sand='DAB477',
               steel='A2B4B7', ivory='F1E2B6')


def tint(name):
    return tuple(int(PALETTE[name][i:i+2], 16) for i in (0, 2, 4))


def print_label(item, style):
    """Two-language package print with a chapter number and a stamped emblem."""
    ink, stock = (33, 45, 49), (251, 231, 181)
    pigment = tint(style['enamel'])
    number = int(item['id'][-2:])
    path = f'assets/placeholder/bunker/labels/{item["id"]}.png'
    image = Image.new('RGB', (256, 256), pigment)
    pen = ImageDraw.Draw(image)
    face = str(ROOT / 'assets/ui/fonts/JetBrainsMono.ttf')

    def text(y, line, height, color):
        font = ImageFont.truetype(face, height)
        while font.getlength(line) > 226:
            height -= 1
            font = ImageFont.truetype(face, height)
        pen.text((128, y), line, color, font=font, anchor='mm', stroke_width=1)

    pen.rectangle((4, 4, 251, 251), outline=stock, width=4)
    pen.rectangle((9, 56, 246, 201), fill=stock)
    for x in (18, 175):
        pen.rectangle((x, 28, x + 63, 34), fill=stock)
    pen.ellipse((104, 9, 151, 54), fill=ink)
    text(31, f'{number:02d}', 23, stock)
    for i, lang in enumerate(('en', 'ru')):
        words = item[lang].upper().split()
        lines = ['']
        for word in words:
            if len(lines[-1]) + len(word) > 13 and lines[-1]:
                lines.append('')
            lines[-1] = (lines[-1] + ' ' + word).strip()
        step = 63 // len(lines)
        for n, line in enumerate(lines):
            text(92 + 71*i + (n-(len(lines)-1)/2)*step, line, min(46, step-3), ink)
    pen.line((23, 128, 232, 128), pigment, width=3)
    if item['category'] == 'b_medicine':
        pen.rectangle((109, 219, 147, 232), fill=stock)
        pen.rectangle((122, 208, 134, 242), fill=stock)
    else:
        for x in range(24, 230, 20):
            pen.polygon([(x, 233), (x+10, 213), (x+19, 213), (x+9, 233)], fill=ink)
    (ROOT / path).parent.mkdir(parents=True, exist_ok=True)
    image.save(ROOT / path)
    return path


def build(item, visual_type):
    style = STYLES[item['id']]
    kind = style['model']
    paint = [round(c/255, 4) for c in tint(style['enamel'])]
    v = visual_type(item['id'], paint, print_label(item, style))
    for material, name in [('trim', 'ivory'), ('rubber', 'black'), ('brass', 'amber')]:
        rgb = ','.join(str(round(c/255, 4)) for c in tint(name))
        v.resources += [f'[sub_resource type="StandardMaterial3D" id="{material}"]',
                        f'albedo_color=Color({rgb},1)', 'roughness=0.51']
    w, h, d = item['size']
    diameter = min(w, d)
    body, edge, dark, cream, gold = 'bodymat', 'metal', 'rubber', 'trim', 'brass'

    def box(x, y, z, width, height, depth, mat=body, angle=0):
        v.part('box', (width*w, height*h, depth*d), (x*w, (y-.5)*h, z*d), mat, (0, 0, angle))

    def cyl(y, width, height, mat=body, x=0, z=0, taper=1):
        v.part('cylinder', (width*diameter, height*h, 0), (x*w, (y-.5)*h, z*d), mat,
               taper=taper)

    def badge(y, width, height, z, x=0):
        v.part('quad', (w*width, h*height), (x*w, (y-.5)*h, z+.0008), 'paper')

    def disc(x, y, z, width, depth, mat):
        v.part('cylinder', (width*min(w, h), depth*d, 0), (x*w, (y-.5)*h, z*d), mat,
               (pi/2, 0, 0))

    def sleeve(y, height, radius):
        v.resources.insert(1, '[ext_resource type="ArrayMesh" path="res://assets/placeholder/bunker/sleeve.obj" id="wrap"]')
        v.nodes += ['[node name="Sleeve" type="MeshInstance3D" parent="."]',
                    f'position=Vector3(0,{(y-.5)*h},0)',
                    f'scale=Vector3({radius+.0006},{height*h},{radius+.0006})',
                    'gi_mode=2', 'mesh=ExtResource("wrap")', 'material_override=SubResource("paper")']

    if kind in ('can', 'tin', 'jar', 'cell', 'roll', 'filter', 'tape', 'reel'):
        top = dict(tin=.63, jar=.88, tape=.54, filter=.7).get(kind, .97)
        radius = dict(cell=.79, roll=.86).get(kind, .96)
        rim = cream if kind == 'roll' else edge
        cyl(.5*top, radius*.96, top)
        for y in (.04, top-.04):
            cyl(y, radius, .073, rim)
        if kind == 'cell':
            cyl(.9, .8, .12, gold)
            cyl(.98, .28, .04, edge)
        elif kind == 'jar':
            cyl(.91, .92, .06, body, taper=.75)
            cyl(.968, .77, .06, gold)
        elif kind in ('reel', 'roll', 'tape', 'filter'):
            cyl(top+.005, .43, .018, dark)
            if kind == 'reel':
                for y in (.22, .44, .66):
                    cyl(y, radius, .027, dark)
        else:
            cyl(top+.005, .69, .021, dark)
            cyl(top+.018, .61, .01, edge)
            cyl(.135, radius*.98, .043, cream)
        sleeve(top*.51, top*.59, radius*.48*diameter)
    elif kind in ('bottle', 'flask', 'syrup', 'nozzle', 'pump', 'oiler', 'torch', 'candle', 'tube'):
        top, shoulder, neck, cap = {
            'bottle': (.58, .18, .35, .42), 'syrup': (.52, .12, .31, .36),
            'flask': (.70, .10, .5, .54), 'pump': (.67, .09, .29, .45),
            'nozzle': (.62, .12, .38, .28), 'torch': (.62, .14, .88, .93),
            'candle': (.79, .04, .12, .075), 'tube': (.68, .19, .25, .14),
            'oiler': (.45, .12, .22, .10)}[kind]
        width = .55 if kind in ('torch', 'candle', 'tube') else .85
        cyl(top/2, width, top)
        cyl(top+shoulder/2, width, shoulder, taper=neck/width)
        cyl((top+shoulder+.92)*.5, neck, .92-top-shoulder, dark if kind == 'torch' else body)
        cyl(.96, cap, .08, gold if kind in ('syrup', 'oiler') else cream)
        cyl(.065, width+.03, .055, dark if kind == 'torch' else cream)
        if kind == 'pump':
            box(.13, .97, 0, .58, .06, .14, cream)
        sleeve(top*.54, top*.64, width*.5*diameter)
    elif kind in ('wrench', 'hammer', 'brush', 'driver', 'file', 'ruler', 'starter', 'signal'):
        if kind == 'wrench':
            box(0, .4, 0, .22, .8, .32, edge)
            box(0, .36, 0, .25, .48, .37)
            box(0, .77, 0, .61, .16, .38, edge)
            for side in (-1, 1):
                box(.23*side, .89, 0, .18, .18, .38, edge, -.26*side)
        elif kind in ('hammer', 'brush', 'signal'):
            box(0, .38, 0, .22, .76, .32, dark if kind == 'signal' else body)
            box(0, .33, 0, .255, .39, .35, dark)
            if kind == 'brush':
                box(0, .84, 0, .6, .32, .34, cream)
                box(0, .72, 0, .63, .13, .4, edge)
            else:
                box(0, .82, 0, .84, .22, .48, edge if kind == 'hammer' else body)
                box(.39, .82, 0, .16, .28, .59, dark)
        elif kind in ('driver', 'file'):
            cyl(.2, .32, .4)
            cyl(.39, .34, .07, dark)
            box(0, .71, 0, .18 if kind == 'file' else .066, .56, .06, edge)
        else:
            box(0, .5, 0, .31, 1, .09, edge)
            for n in range(8):
                box(-.085, .1+n*.11, .05, .14 if n%2 else .07, .023, .018, dark)
    elif kind == 'pliers':
        for side in (-1, 1):
            box(.14*side, .31, 0, .105, .55, .15, body, .33*side)
            box(.075*side, .77, 0, .123, .4, .14, edge, -.14*side)
        disc(0, .57, 0, .25, .19, dark)
        disc(0, .57, .1, .105, .025, edge)
    elif kind == 'book':
        box(0, .5, 0, .88, .94, .91, cream)
        for z in (-.47, .47):
            box(0, .5, z, .99, 1, .06)
        box(-.45, .5, 0, .1, 1, .99)
        for y in (.12, .86):
            box(-.458, y, 0, .08, .04, 1, gold)
        badge(.56, .81, .56, .5*d)
    elif kind in ('compass', 'measure', 'meter', 'dial', 'mirror'):
        box(0, .47, 0, .93, .84, .44)
        disc(0, .55, .23, .78, .08, dark)
        disc(0, .55, .28, .65, .04, edge if kind == 'mirror' else cream)
        if kind != 'mirror':
            box(.049, .61, .31, .047, .29, .035, dark, -.54)
            disc(0, .55, .34, .11, .04, gold)
        if kind == 'measure':
            box(.32, .11, .23, .29, .13, .12, gold)
    elif kind in ('mug', 'bowl', 'strainer'):
        width = .67 if kind == 'mug' else .93
        top = dict(mug=.91, bowl=.47, strainer=.59)[kind]
        cyl(top/2, width*.79, top, taper=1.25)
        cyl(top, width, .07, cream)
        cyl(top+.035, width*.86, .014, dark)
        if kind == 'mug':
            for y in (.24, .72):
                box(.31, y, 0, .28, .065, .09, cream)
            box(.45, .48, 0, .07, .54, .09, cream)
        elif kind == 'strainer':
            box(0, .78, -.41, .11, .42, .07, edge)
    elif kind in ('ball', 'yarn'):
        v.part('sphere', (diameter, diameter, diameter), (0, (diameter-h)/2, 0))
        cyl(diameter/h*.5, .99, .11, cream)
    elif kind in ('goggles', 'muffs'):
        for side in (-1, 1):
            disc(.23*side, .39, 0, .45, .33, body)
            disc(.23*side, .39, .18, .34, .055, dark)
            if kind == 'muffs':
                box(.23*side, .72, 0, .075, .44, .12, dark)
        box(0, .9 if kind == 'muffs' else .39, 0, .48, .095, .11, dark)
    elif kind in ('plug', 'jack', 'fuse'):
        cyl(.28, .53, .56)
        cyl(.55, .56, .12, dark)
        if kind == 'plug':
            for x in (-.13, .13):
                cyl(.78, .087, .43, edge, x)
        else:
            cyl(.79, .21 if kind == 'jack' else .43, .4, gold)
            cyl(.86, .25 if kind == 'jack' else .47, .05, dark)
    elif kind in ('pegs', 'spoons', 'gloves'):
        for side in (-1, 1):
            box(.2*side, .35, 0, .29 if kind == 'gloves' else .13, .7, .11)
            if kind == 'gloves':
                for n in range(4):
                    box(.20*side + .075*(n-1.5), .77, 0, .068, .39-.04*abs(n-1.5), .11)
                box(.36*side, .54, 0, .11, .26, .13, body, -.38*side)
            elif kind == 'spoons':
                disc(.2*side, .78, 0, .32, .08, edge)
            else:
                box(.2*side, .8, 0, .17, .31, .13)
                box(.2*side, .52, 0, .18, .08, .14, edge)
    else:
        package(item, kind, box, badge, disc, cyl)
    v.save()


def package(item, kind, box, badge, disc, cyl):
    """Folded cartons, lidded cases, switchgear and other rectangular packs."""
    d = item['size'][2]
    width, depth, height = {
        'map': (.84, .19, .95), 'paper': (.88, .12, .96),
        'matches': (.91, .45, .74), 'pouch': (.91, .51, .91),
        'kit': (.94, .76, .78), 'carton': (.81, .78, .84),
        'case': (.94, .59, .85), 'sponge': (.89, .65, .58),
        'soap': (.96, .75, .56), 'scrub': (.91, .55, .6),
        'whistle': (.77, .38, .48), 'paste': (.54, .4, .88),
        'fasteners': (.83, .69, .8), 'bundle': (.96, .88, .72)
    }.get(kind, (.92, .84, .92))
    face = d * depth / 2
    box(0, height/2, 0, width, height, depth)
    if kind in ('relay', 'switch', 'circuit', 'battery'):
        box(0, .84, 0, width+.03, .14, depth+.03, 'rubber')
        for x in (-.26, .26):
            cyl(.95, .15, .1, 'metal', x)
        if kind in ('switch', 'circuit'):
            box(0, .46, .42, .54, .52, .05, 'rubber')
            for x in (-.14, .14):
                box(x, .53, .46, .16, .22, .07, 'brass')
            return
    elif kind == 'carton':
        for side in (-1, 1):
            box(0, .9, .18*side, width, .12, .39, 'trim')
        box(0, .98, 0, width, .04, .07)
    elif kind == 'whistle':
        box(.28, .34, 0, .42, .24, .22, 'metal')
        disc(-.11, .24, .2, .26, .035, 'rubber')
        return
    elif kind == 'paste':
        cyl(.94, .22, .12, 'trim')
    elif kind in ('case', 'lockbox', 'kit', 'fasteners'):
        box(0, height*.84, 0, width+.044, .075, depth+.044, 'metal')
        for side in (-1, 1):
            box(width*.38*side, height*.84, depth*.5, .11, .175, .055, 'rubber')
    elif kind in ('bundle', 'pouch'):
        for side in (-1, 1):
            box(width*.405*side, height*.5, 0, .078, height+.015, depth+.02, 'rubber')
    elif kind == 'scrub':
        for x in range(-3, 4):
            box(x*.12, .69, 0, .085, .19, .47, 'trim')
    elif kind == 'sponge':
        box(0, .6, 0, width, .09, depth, 'rubber')
    elif kind in ('map', 'paper', 'box', 'matches', 'soap'):
        for y in (.08, .92):
            box(0, y*height, 0, width+.009, .042, depth+.012, 'trim')
    else:
        raise ValueError('Unknown supply model ' + kind)
    badge(height*.45, width*.7, height*.59, face)
