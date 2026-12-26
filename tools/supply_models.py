"""Original, metre-scaled supply designs for the production catalog.

Positions below use fractions of the authored pickup envelope. The vertical
coordinate starts at its bottom. No shape changes the Jolt body or storage grid.
"""
import csv
from math import cos, pi, sin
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
    if item['id'].startswith('d_'):
        v.resources += ['[sub_resource type="StandardMaterial3D" id="redmark"]',
                        'albedo_color=Color(0.83,0.18,0.12,1)', 'roughness=0.45']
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

    if kind == 'binoculars':
        box(0,.48,0,.56,.18,.2,edge)
        for x in (-.236,.236):
            cyl(.4,.49,.8,body,x,taper=.72)
            cyl(.09,.51,.18,dark,x)
            cyl(.88,.32,.19,dark,x)
            cyl(.98,.25,.03,edge,x)
        cyl(.63,.13,.16,gold)
    elif kind == 'lantern':
        cyl(.105,.89,.21)
        cyl(.45,.62,.49,cream)
        cyl(.73,.88,.13,body,taper=.49)
        cyl(.84,.32,.12,dark)
        for x in (-.41,.41):
            box(x,.53,0,.047,.86,.075,edge)
        box(0,.96,0,.86,.055,.09,dark)
    elif kind == 'camera':
        box(0,.4,0,.94,.78,.45)
        for y in (.085,.72):
            box(0,y,0,.95,.11,.46,edge)
        box(-.14,.86,0,.42,.18,.28,edge)
        cyl(.83,.15,.1,gold,.31)
        disc(-.08,.41,.27,.58,.16,dark)
        disc(-.08,.41,.37,.49,.11,edge)
        disc(-.08,.41,.44,.38,.05,dark)
        disc(-.12,.46,.47,.14,.02,cream)
    elif kind == 'drill':
        box(-.19,.32,0,.25,.57,.31)
        box(-.2,.09,0,.36,.18,.39,dark)
        box(-.06,.42,0,.12,.13,.19,gold)
        box(-.09,.67,0,.72,.38,.4)
        box(.31,.67,0,.18,.26,.25,dark)
        box(.43,.67,0,.14,.065,.067,edge)
        for x in (-.37,-.30,-.23):
            box(x,.68,.21,.034,.19,.03,dark)
    elif kind == 'vice':
        cyl(.105,.73,.21,dark)
        box(0,.38,0,.75,.43,.53)
        for x in (-.26,.26):
            box(x,.69,0,.19,.43,.5)
            box(x,.92,0,.22,.13,.58,edge)
        box(.4,.37,0,.14,.14,.13,gold)
        box(.45,.4,0,.05,.63,.06,edge)
    elif kind in ('toolbox','medcase','canister'):
        box(0,.38,0,.92,.75,.63)
        box(0,.64,0,.94,.058,.65,dark)
        for x in (-.21,.21):
            box(x,.82,0,.063,.19,.1,dark)
        box(0,.925,0,.49,.09,.117,dark)
        if kind == 'medcase':
            box(0,.36,.33,.43,.13,.04,'redmark')
            box(0,.36,.335,.11,.46,.04,'redmark')
        elif kind == 'toolbox':
            for x in (-.31,.31):
                box(x,.6,.34,.097,.25,.064,gold)
            box(0,.29,.33,.36,.11,.046,edge)
        else:
            cyl(.81,.22,.12,dark,-.33)
            for angle in (-.72,.72):
                box(0,.34,.33,.6,.055,.05,gold,angle)
    elif kind == 'clamp':
        box(-.26,.48,0,.17,.91,.19)
        for y in (.19,.90):
            box(-.01,y,0,.64,.14,.24)
        cyl(.36,.11,.71,edge,.22)
        cyl(.72,.27,.07,dark,.22)
        box(.22,.046,0,.48,.065,.07,edge)
    elif kind in ('radio','recorder'):
        box(0,.35,0,.97,.7,.45)
        for x in (-.38,.38):
            box(x,.79,0,.048,.36,.085,edge)
        box(0,.96,0,.8,.072,.11,dark)
        if kind == 'radio':
            for n in range(5):
                box(-.18,.14+.096*n,.24,.46,.046,.025,dark)
            box(.245,.515,.24,.31,.123,.046,cream)
            disc(.24,.24,.28,.22,.12,gold)
        else:
            box(0,.405,.24,.81,.41,.046,dark)
            for x in (-.205,.205):
                disc(x,.404,.278,.29,.046,cream)
                disc(x,.404,.31,.12,.027,edge)
            for x in range(5):
                box((x-2)*.128,.10,.27,.11,.08,.06,gold if x == 0 else cream)
    elif kind == 'typewriter':
        box(0,.115,0,.96,.22,.89)
        box(0,.35,-.21,.94,.38,.43)
        box(0,.63,-.21,.96,.19,.18,dark)
        box(0,.8,-.27,.67,.38,.03,cream)
        for i in range(3):
            box(0,.24+i*.032,.345-i*.13,.83,.07,.085,dark)
            for j in (-.24,0,.24):
                box(j,.28+i*.032,.345-i*.13,.177,.039,.07,cream)
    elif kind == 'inhaler':
        cyl(.59,.48,.82,edge,-.09)
        box(-.09,.36,0,.58,.72,.58)
        box(.25,.16,0,.44,.31,.5,dark)
        box(.398,.18,0,.18,.34,.53,cream)
        box(-.09,.54,.31,.4,.13,.043,cream)
    elif kind == 'pills':
        box(0,.48,0,.75,.96,.073,edge)
        for x in (-.173,.173):
            for y in (.17,.39,.61,.83):
                disc(x,y,.09,.219,.146,cream if y < .7 else body)
    elif kind == 'clock':
        disc(0,.45,0,.79,.41,body)
        disc(0,.45,.216,.69,.055,cream)
        box(.057,.528,.253,.035,.22,.024,dark,-.61)
        box(-.075,.468,.255,.18,.037,.024,dark,-.25)
        for s in (-1,1):
            box(s*.19,.089,0,.066,.14,.09,edge,-.22*s)
            box(s*.23,.865,0,.3,.13,.25,body,-.4*s)
        disc(0,.45,.272,.073,.026,gold)
    elif kind == 'phone':
        box(0,.27,0,.84,.46,.65)
        box(0,.045,0,.88,.08,.69,dark)
        box(0,.516,-.07,.79,.058,.45)
        disc(0,.27,.34,.435,.065,edge)
        disc(0,.27,.38,.392,.036,cream)
        for i in range(10):
            angle = (i+1) * pi/6
            box(.13*cos(angle), .27+.151*sin(angle), .402, .043, .05, .011, dark, angle)
        disc(0,.27,.408,.194,.035,dark)
        disc(0,.27,.43,.14,.016,cream)
        box(.151,.181,.415,.089,.027,.03,gold,-.42)
        for side in (-1,1):
            cyl(.668,.264,.234,dark,side*.318,-.046)
            cyl(.576,.28,.047,edge,side*.318,-.046)
            box(side*.319,.787,-.046,.209,.118,.212,dark)
            box(side*.214,.819,-.046,.143,.101,.184,dark,side*-.39)
        box(0,.847,-.046,.409,.109,.177,dark)
        box(-.455,.545,-.065,.046,.307,.054,dark)
        box(-.423,.695,-.065,.108,.048,.054,dark)
        box(-.433,.406,-.065,.076,.054,.062,edge)
    elif kind == 'kettle':
        cyl(.30,.794,.6)
        cyl(.62,.77,.073,edge)
        cyl(.699,.18,.107,dark)
        for side in (-1,1):
            box(side*.335,.69,0,.043,.52,.08,edge)
        box(0,.944,0,.716,.107,.105,dark)
        box(.355,.478,.16,.15,.36,.162,edge,-.41)
        cyl(.11,.812,.071,'redmark')
    elif kind == 'iron':
        box(0,.095,0,.97,.175,.57,edge)
        box(-.04,.271,0,.85,.26,.55)
        for x in (-.32,.21):
            box(x,.55,0,.09,.36,.17,dark)
        box(-.06,.74,0,.64,.136,.2,dark)
        cyl(.467,.22,.124,cream)
    elif kind == 'loaf':
        box(0,.25,0,.95,.5,.71)
        box(0,.565,0,.87,.146,.6,'brass')
        for x in (-.29,-.1,.1,.29):
            box(x,.653,0,.065,.031,.52,cream)
        box(.145,.31,0,.19,.62,.73,cream)
    elif kind == 'thermos':
        cyl(.36,.81,.72)
        cyl(.072,.84,.14,edge)
        cyl(.754,.85,.095,edge)
        cyl(.892,.806,.18,dark)
        box(.403,.49,0,.126,.41,.18,dark)
        sleeve(.43,.356,diameter*.405)
    elif kind == 'crate':
        for x in (-.284,0,.284):
            cyl(.59,.283,.63,'trim',x)
            cyl(.91,.24,.1,'redmark',x)
        for y in (.116,.38):
            box(0,y,0,.96,.212,.664)
        for x in (-.424,.424):
            box(x,.275,0,.11,.55,.692,gold)
        badge(.254,.55,.28,d*.332)
    elif kind == 'helmet':
        cyl(.16,.97,.144)
        cyl(.42,.89,.42,body,taper=.83)
        cyl(.71,.745,.18,body,taper=.72)
        box(0,.792,0,.093,.117,.525)
        cyl(.06,.73,.119,dark)
    elif kind == 'mask':
        box(0,.521,0,.76,.68,.42)
        for side in (-1,1):
            disc(side*.17,.644,.234,.323,.07,dark)
            disc(side*.17,.644,.278,.238,.032,edge)
        disc(0,.248,.274,.467,.228,dark)
        disc(0,.248,.393,.346,.034,gold)
    elif kind == 'boots':
        for x in (-.23,.23):
            box(x,.066,.045,.417,.132,.864,dark)
            box(x,.203,.045,.405,.216,.834)
            box(x,.528,-.14,.405,.745,.455)
            box(x,.926,-.14,.431,.061,.478,gold)
            box(x,.961,-.14,.323,.017,.351,dark)
    elif kind == 'shield':
        box(0,.51,0,.839,.956,.36)
        box(0,.612,.21,.752,.331,.073,edge)
        box(0,.612,.26,.649,.22,.066,dark)
        for x in (-.436,.436):
            box(x,.57,-.12,.097,.774,.64)
    elif kind == 'motor':
        box(0,.082,0,.88,.147,.66,dark)
        disc(0,.535,0,.84,.62,body)
        disc(0,.535,.335,.656,.072,edge)
        disc(0,.535,.418,.238,.142,gold)
        for x in (-.25,-.13,0,.13,.25):
            box(x,.836,0,.031,.201,.6,dark)
    elif kind == 'coil':
        cyl(.41,.74,.82)
        for n in range(6):
            cyl(.14+.12*n,.798,.031,dark)
        for y in (.045,.877):
            cyl(y,.967,.09,edge)
        for x in (-.2,.2):
            cyl(.946,.113,.106,gold,x)
    elif kind == 'breaker':
        box(0,.458,0,.67,.916,.619,cream)
        box(0,.529,.32,.523,.522,.076,dark)
        box(0,.624,.411,.476,.191,.142)
        for x in (-.188,.188):
            disc(x,.124,.32,.134,.034,edge)
            cyl(.96,.153,.073,gold,x)
    elif kind in ('can', 'tin', 'jar', 'cell', 'roll', 'filter', 'tape', 'reel'):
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
