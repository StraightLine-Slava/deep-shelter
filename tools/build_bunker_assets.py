#!/usr/bin/env python3
"""Generate M5 visual/content Resources from authored JSON. Does not overwrite M1–M4."""
import csv, json, math, struct, sys, wave
from pathlib import Path
import supply_models
from PIL import Image, ImageDraw, ImageFont
ROOT=Path(__file__).resolve().parents[1]
DATA=json.loads((ROOT/'data/authoring/m5.json').read_text())
dispatch = '--dispatch' in sys.argv
render_dir = 'dispatch' if dispatch else 'bunker'
catalog_name = 'dispatch_catalog' if dispatch else 'bunker_catalog'
if dispatch:
    sizes = {'wide':[.21,.18,.18], 'large':[.26,.18,.2], 'tall':[.14,.24,.14],
             'book':[.18,.25,.1], 'narrow':[.12,.23,.14]}
    with (ROOT/'data/authoring/dispatch.csv').open() as source:
        supplies = list(csv.DictReader(source))
    supply_models.STYLES = {row['id']:row for row in supplies}
    DATA['items'] = [dict(row, kind=row['model'], size=sizes[row['shape']],
                          sound=int(row['sound']), subcategory='dispatch') for row in supplies]
    for key in ('robots','lore','achievements','rooms','ui'):
        DATA[key] = []
def write(path, text):
    p=ROOT/path;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(text)
def vec(v):return 'Vector3('+','.join(map(str,v))+')'
def color(v):return 'Color('+','.join(map(str,v))+',1)'
def ext(kind,path,id):return f'[ext_resource type="{kind}" path="res://{path}" id="{id}"]'
def resource(cls,script,props,refs=()):return '\n'.join([f'[gd_resource type="Resource" script_class="{cls}" format=3]',ext('Script','scripts/data/'+script+'.gd','script'),*refs,'[resource]','script=ExtResource("script")',*props])+'\n'
translations={}
for category in DATA['categories']:
    cid=category['id'];key='CAT_'+cid.upper();translations[key]=[category['en'],category['ru']]
    write(f'data/categories/bunker/{cid}.tres',resource('CategoryDef','category_def',[f'id=&"{cid}"',f'name_key=&"{key}"',f'color={color(category["color"])}',f'icon_shape={category["shape"]}',f'floor_zone=&"{category["floor"]}"',f'achievement_metric=&"{category["achievement_metric"]}"']))
for entry in DATA['lore']:
    lid=entry['id'];title='LORE_'+lid.upper();text=title+'_TEXT'
    translations[title]=[entry['en'],entry['ru']];translations[text]=[entry['text_en'],entry['text_ru']]
    refs=[];props=[f'id=&"{lid}"',f'title_key=&"{title}"',f'transcript_key=&"{text}"',f'medium={entry["medium"]}']
    if entry['medium']==1:
        # Original tape-bed tone. Text carries the story; voice is optional.
        path=ROOT/f'assets/audio/lore/{lid}.wav';path.parent.mkdir(parents=True,exist_ok=True)
        with wave.open(str(path),'wb') as f:
            f.setparams((1,2,16000,0,'NONE','not compressed'))
            f.writeframes(b''.join(struct.pack('<h',int(900*math.sin(2*math.pi*110*t/16000)*min(t/1600,1,(96000-t)/1600))) for t in range(96000)))
        refs=[ext('AudioStream',str(path.relative_to(ROOT)),'audio')];props+=['recording=ExtResource("audio")']
    write(f'data/lore/{lid}.tres',resource('LoreEntry','lore_entry',props,refs))

class Visual:
    def __init__(self,ident,tint,label):
        self.id=ident;self.resources=[ext('Texture2D',label,'label')]
        self.resources+=['[sub_resource type="StandardMaterial3D" id="bodymat"]',f'albedo_color={color(tint)}','roughness=0.72','[sub_resource type="StandardMaterial3D" id="metal"]','albedo_color=Color(0.48,0.52,0.46,1)','metallic=0.55','roughness=0.5','[sub_resource type="StandardMaterial3D" id="paper"]','albedo_texture=ExtResource("label")','roughness=0.9']
        self.nodes=[f'[node name="{ident}" type="Node3D"]'];self.count=0
    def part(self,kind,size,point=(0,0,0),material='bodymat',angle=(0,0,0),taper=1):
        self.count+=1;id=f'p{self.count}'
        typ={'box':'BoxMesh','cylinder':'CylinderMesh','sphere':'SphereMesh','quad':'QuadMesh'}[kind]
        self.resources+=[f'[sub_resource type="{typ}" id="{id}"]']
        if kind=='box':self.resources+=['size='+vec(size)]
        elif kind=='quad':self.resources+=[f'size=Vector2({size[0]},{size[1]})']
        elif kind=='cylinder':self.resources += [f'top_radius={size[0]*taper/2}',f'bottom_radius={size[0]/2}',f'height={size[1]}','radial_segments=12','rings=0' if self.id in supply_models.STYLES else 'rings=1']
        else:self.resources += [f'radius={size[0]/2}',f'height={size[1]}','radial_segments=8','rings=4']
        self.nodes += [f'[node name="Part{self.count}" type="MeshInstance3D" parent="."]','gi_mode=2',f'position={vec(point)}',f'rotation={vec(angle)}',f'mesh=SubResource("{id}")',f'material_override=SubResource("{material}")']
    def text(self,size,z):self.part('quad',(size[0]*.8,size[1]*.6),(0,0,z),'paper')
    def save(self):write(f'scenes/props/bunker/{self.id}.tscn','\n'.join(['[gd_scene format=3]',*self.resources,*self.nodes])+'\n')

def label(item):
    path=f'assets/placeholder/bunker/labels/{item["id"]}.png';image=Image.new('RGB',(256,256),(209,201,158));draw=ImageDraw.Draw(image);lines=[]
    for lang in ['en','ru']:
        current=''
        for word in item[lang].upper().split():
            if len(current+' '+word)>13 and current:lines.append(current);current=''
            current=(current+' '+word).strip()
        lines.append(current)
    font=ImageFont.truetype(str(ROOT/'assets/ui/fonts/JetBrainsMono.ttf'),min(26,210//len(lines)))
    for i,line in enumerate(lines):draw.text((128,(256-len(lines)*(font.size+5))/2+i*(font.size+5)),line,font=font,fill=(31,46,36),anchor='mt')
    p=ROOT/path;p.parent.mkdir(parents=True,exist_ok=True);image.save(p);return path

items=list(DATA['items'])
if set(supply_models.STYLES) != {i['id'] for i in items}:
    raise ValueError('Update supply_styles.csv to match the production supply IDs')
for robot in DATA['robots']:
    items.append(dict(robot,category='b_household',subcategory='tin_robots',kind='robot',sound=0,collectible=True))
for entry in DATA['lore']:
    items.append(dict(id='find_'+entry['id'],en=entry['en'],ru=entry['ru'],category='b_books',subcategory='personal_records',kind=['note','cassette','log'][entry['medium']],size=[.18,.12,.035],color=[.43,.49,.39],sound=3,lore=entry['id']))
for item in items:
    ident=item['id'];x,y,z=item['size'];kind=item['kind'];key='ITEM_'+ident.upper();translations[key]=[item['en'],item['ru']]
    if ident in supply_models.STYLES:
        supply_models.build(item,Visual)
        texture=f'assets/placeholder/bunker/labels/{ident}.png'
        visual=None
    else:
        texture=label(item);visual=Visual(ident,item['color'],texture)
    if kind=='robot':
        b=item['body'];h=item['head'];a=item['arms']
        visual.part('box' if b%2==0 else 'cylinder',(.10+b*.008,.14,.08),(0,-.025,0))
        visual.part(['box','sphere','cylinder'][h],(.075+h*.008,.075,.075),(0,.092,0))
        for side in [-1,1]:
            visual.part('box',(.034,.04,.07),(side*.037,-.145,.015),'metal')
            visual.part('box',(.025,.065,.025),(side*.037,-.10,0),'metal')
            visual.part('box',(.027,.07+a*.007,.03),(side*.087,[-.035,.02,.065,-.055][a],0),'metal',(0,0,side*(a-.8)*.25))
            visual.part('box',(.014,.012,.01),(side*.021,.105,.042),'paper')
        visual.part('box',(.012,.04,.012),((h-1)*.02,.147,0),'metal')
        if b>=2:visual.part('box',(.12,.022,.09),(0,.035,0),'metal')
    elif kind in ('note','log','cassette'):
        visual.part('box',(x,y,z))
        if kind in ['note','log']:visual.part('box',(x*.88,y*.94,z*.95),(x*.035,0,z*.04),'metal')
        visual.text((x,y),z*.5+.004)
    elif visual is not None:
        raise ValueError(f'Missing style for {ident}')
    if visual is not None: visual.save()
    icon=f'assets/placeholder/bunker/icons/{ident}.png';icon=icon if (ROOT/icon).exists() else texture
    refs=[ext('Resource',f'data/categories/bunker/{item["category"]}.tres','cat'),ext('PackedScene',item.get('scene_override',f'scenes/props/bunker/{ident}.tscn'),'visual'),ext('Texture2D',icon,'icon'),'[sub_resource type="BoxShape3D" id="shape"]','size='+vec([x,y,z+.03])]
    props=[f'id=&"{ident}"',f'display_name_key=&"{key}"','category=ExtResource("cat")',f'subcategory=&"{item["subcategory"]}"','scene=ExtResource("visual")','icon=ExtResource("icon")','collision_shape=SubResource("shape")','slot_footprint='+vec([x,y,z+.03]),'max_stack=20',f'material_sound={item["sound"]}','weight_feel=0.3']
    if item.get('collectible'):props+=['is_collectible=true',f'collection_index={item["index"]}']
    if item.get('lore'):refs.insert(0,ext('Resource',f'data/lore/{item["lore"]}.tres','lore'));props+=['lore=ExtResource("lore")']
    if (ROOT/f'data/render/{render_dir}/{ident}.res').exists():refs.insert(0,ext('Resource',f'data/render/{render_dir}/{ident}.res','render'));props+=['render_data=ExtResource("render")']
    write(f'data/items/bunker/{ident}.tres',resource('ItemDef','item_def',props,refs))
refs=[ext('Script','scripts/data/category_def.gd','category'),ext('Script','scripts/data/item_def.gd','item')]
for c in DATA['categories']:refs.append(ext('Resource',f'data/categories/bunker/{c["id"]}.tres',c['id']))
for item in items:refs.append(ext('Resource',f'data/items/bunker/{item["id"]}.tres',item['id']))
props=['categories=Array[ExtResource("category")](['+','.join('ExtResource("'+c['id']+'")' for c in DATA['categories'])+'])','items=Array[ExtResource("item")](['+','.join('ExtResource("'+i['id']+'")' for i in items)+'])']
write(f'data/{catalog_name}.tres',resource('ContentCatalog','content_catalog',props,refs))
for achievement in DATA['achievements']:translations['ACH_'+achievement['id'].upper()]=[achievement['en'],achievement['ru']]
for room in DATA['rooms']:translations['ROOM_'+room['id'].upper()]=[room['en'],room['ru']]
translations.update(DATA.get('ui',{}))
p=ROOT/'data/localization/strings.csv';rows=list(csv.reader(p.open()));existing={r[0]:r for r in rows[1:] if r}
for key,value in translations.items():existing[key]=[key,*value]
with p.open('w',newline='') as f:csv.writer(f,lineterminator='\n').writerows([rows[0],*existing.values()])
print(f'Generated {len(items)} bunker ItemDefs, {len(DATA["robots"])} robot silhouettes and {len(DATA["lore"])} lore entries')
