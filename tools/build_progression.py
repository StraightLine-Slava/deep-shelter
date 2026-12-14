#!/usr/bin/env python3
"""Generate typed M4 upgrade/achievement resources and bilingual catalog strings."""
import csv,json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
source=ROOT/'data/authoring/m4.json'
d=json.loads(source.read_text())
strings={}
refs=[]
for u in d['upgrades']:
    uid=u['id'];strings['UP_'+uid.upper()]=u['name'];strings['UP_'+uid.upper()+'_DESC']=u['description']
    lines=['[gd_resource type="Resource" script_class="UpgradeDef" format=3]', '[ext_resource type="Script" path="res://scripts/data/upgrade_def.gd" id="def"]','[ext_resource type="Script" path="res://scripts/data/upgrade_level.gd" id="level"]','[ext_resource type="Script" path="res://scripts/data/upgrade_effect.gd" id="effect"]']
    for i,level in enumerate(u['levels']):
        lines += [f'[sub_resource type="Resource" id="effect{i}"]','script=ExtResource("effect")',f'kind={u["kind"]}',f'amount={level["amount"]}']
        if 'color' in level:lines += ['color=Color('+','.join(map(str,level['color']))+')']
        lines += [f'[sub_resource type="Resource" id="level{i}"]','script=ExtResource("level")',f'cost={level["cost"]}',f'effect=SubResource("effect{i}")']
    lines += ['[resource]','script=ExtResource("def")',f'id=&"{uid}"',f'name_key=&"UP_{uid.upper()}"',f'description_key=&"UP_{uid.upper()}_DESC"',f'tier={u["tier"]}', 'prerequisites=Array[StringName](['+','.join('&"'+x+'"' for x in u.get('prerequisites',[]))+'])','levels=Array[ExtResource("level")](['+','.join(f'SubResource("level{i}")' for i in range(len(u['levels'])))+'])']
    (ROOT/f'data/upgrades/{uid}.tres').write_text('\n'.join(lines)+'\n')
    refs.append(f'[ext_resource type="Resource" path="res://data/upgrades/{uid}.tres" id="{uid}"]')
lines=['[gd_resource type="Resource" script_class="ProgressionCatalog" format=3]','[ext_resource type="Script" path="res://scripts/data/progression_catalog.gd" id="catalog"]','[ext_resource type="Script" path="res://scripts/data/achievement_def.gd" id="achievement"]','[ext_resource type="Script" path="res://scripts/data/upgrade_def.gd" id="upgrade"]','[ext_resource type="Script" path="res://scripts/data/economy_def.gd" id="economy"]']+refs
lines += ['[sub_resource type="Resource" id="economy"]','script=ExtResource("economy")']
for key,val in d['economy'].items(): lines.append(key+'='+('PackedFloat32Array('+','.join(map(str,val))+')' if isinstance(val,list) else str(val)))
for i,a in enumerate(d['achievements']):
    key='ACH_'+a['id'].upper();strings[key]=a['name']
    lines += [f'[sub_resource type="Resource" id="a{i}"]','script=ExtResource("achievement")',f'id=&"{a["id"]}"',f'name_key=&"{key}"',f'metric=&"{a["metric"]}"',f'threshold={a["threshold"]}']
lines+=['[resource]','script=ExtResource("catalog")','economy=SubResource("economy")','upgrades=Array[ExtResource("upgrade")](['+','.join('ExtResource("'+u['id']+'")' for u in d['upgrades'])+'])','achievements=Array[ExtResource("achievement")](['+','.join(f'SubResource("a{i}")' for i in range(len(d['achievements'])))+'])']
(ROOT/'data/progression/catalog.tres').write_text('\n'.join(lines)+'\n')
p=ROOT/'data/localization/strings.csv'
rows=list(csv.reader(p.open()));existing={r[0]:r for r in rows[1:] if r}
for key,val in strings.items():existing[key]=[key,*val]
with p.open('w',newline='') as f:csv.writer(f,lineterminator='\n').writerows([rows[0],*existing.values()])
print('Generated',len(d['upgrades']),'upgrades and',len(d['achievements']),'achievements')
# A separate 60-item utility fixture retains the M3 lighting gallery unchanged.
import math,struct,wave,re
layout=d['layout'];items=json.loads((ROOT/'data/authoring/m1.json').read_text())['items']
for source in ['pantry','stores','library']:
    text=(ROOT/f'data/shelves/{source}.tres').read_text().replace(f'id=&"{source}"',f'id=&"{source}_upper"')
    (ROOT/f'data/shelves/progression_{source}_upper.tres').write_text(text)
room=['[gd_resource type="Resource" script_class="RoomDef" format=3]', '[ext_resource type="Script" path="res://scripts/data/room_def.gd" id="def"]','[ext_resource type="Script" path="res://scripts/data/item_spawn_def.gd" id="spawn"]','[ext_resource type="Script" path="res://scripts/data/shelf_section_def.gd" id="section"]','[ext_resource type="Resource" path="res://data/restoration/pantry.tres" id="restoration"]']
for i,item in enumerate(items):room.append(f'[ext_resource type="Resource" path="res://data/items/{item["id"]}.tres" id="i{i}"]')
section_files=['pantry','stores','library','progression_pantry_upper','progression_stores_upper','progression_library_upper']
for i,path in enumerate(section_files):room.append(f'[ext_resource type="Resource" path="res://data/shelves/{path}.tres" id="s{i}"]')
for i in range(layout['items']):
    x=layout['origin'][0]+(i%layout['columns'])*layout['spacing'][0];z=layout['origin'][2]+(i//layout['columns'])*layout['spacing'][1];y=layout['origin'][1]+items[i%len(items)]['size'][1]/2
    room += [f'[sub_resource type="Resource" id="spawn{i}"]','script=ExtResource("spawn")',f'instance_id={i}',f'item=ExtResource("i{i%len(items)}")',f'transform=Transform3D(1,0,0,0,1,0,0,0,1,{x},{y},{z})']
room += ['[resource]','script=ExtResource("def")','id=&"progression_pantry"','name_key=&"ROOM_PROGRESSION_PANTRY"','restoration=ExtResource("restoration")','spawns=Array[ExtResource("spawn")](['+','.join(f'SubResource("spawn{i}")' for i in range(layout['items']))+'])','sections=Array[ExtResource("section")](['+','.join(f'ExtResource("s{i}")' for i in range(6))+'])']
(ROOT/'data/rooms/progression.tres').write_text('\n'.join(room)+'\n')
scene=(ROOT/'scenes/rooms/pantry_room.tscn').read_text().replace('scripts/gameplay/pantry_room.gd','scripts/gameplay/progression_room.gd').replace('data/rooms/pantry.tres','data/rooms/progression.tres').replace('name="PantryRoom"','name="ProgressionRoom"').replace('text="ROOM_PANTRY"','text="ROOM_PROGRESSION_PANTRY"')
extra='[ext_resource type="Resource" path="res://data/tuning/progression.tres" id="progression"]\n'
for i,path in enumerate(section_files[3:]):extra+=f'[ext_resource type="Resource" path="res://data/shelves/{path}.tres" id="section{i+3}"]\n'
scene=scene.replace('[sub_resource',extra+'[sub_resource',1).replace('script=ExtResource("game")','script=ExtResource("game")\nprogression_tuning=ExtResource("progression")')
for i,point in enumerate(layout['sections']):
    if i<3:scene=re.sub(r'(\[node name="Shelf'+str(i)+r'"[^\n]+\n)position=[^\n]+',r'\1position=Vector3('+','.join(map(str,point))+')',scene)
    else:scene+=f'\n[node name="Shelf{i}" type="Node3D" parent="Shelves"]\nposition=Vector3('+','.join(map(str,point))+f')\nscript=ExtResource("shelfscript")\ndefinition=ExtResource("section{i}")\ntuning=ExtResource("tuning")\n'
(ROOT/'scenes/rooms/progression_room.tscn').write_text(scene)
for i,freqs in enumerate(d['radio_tracks']):
    path=ROOT/f'assets/audio/music/station{i+1}.wav';sample_rate=16000;duration=8
    with wave.open(str(path),'wb') as stream:
        stream.setparams((1,2,sample_rate,0,'NONE','not compressed'))
        frames=bytearray()
        for sample in range(sample_rate*duration):
            t=sample/sample_rate;fade=min(t*5,1,(duration-t)*5)
            value=sum(math.sin(2*math.pi*f*t) for f in freqs)*.055*fade*(.8+.2*math.sin(math.pi*t))
            frames.extend(struct.pack('<h',int(value*32767)))
        stream.writeframes(frames)
    imp=Path(str(path)+'.import')
    if not imp.exists():imp.write_text('[remap]\nimporter="wav"\ntype="AudioStreamWAV"\n[deps]\nsource_file="res://'+str(path.relative_to(ROOT))+'"\n[params]\nedit/loop_mode=2\nedit/loop_begin=0\nedit/loop_end=-1\ncompress/mode=0\n')
tuning=['[gd_resource type="Resource" script_class="ProgressionTuning" format=3]','[ext_resource type="Script" path="res://scripts/data/progression_tuning.gd" id="s"]','[ext_resource type="Resource" path="res://data/progression/catalog.tres" id="catalog"]']
for i in range(2):tuning.append(f'[ext_resource type="AudioStream" path="res://assets/audio/music/station{i+1}.wav" id="radio{i}"]')
tuning+=['[resource]','script=ExtResource("s")','catalog=ExtResource("catalog")','shelf_groups={"food":PackedStringArray("pantry","pantry_upper"),"supplies":PackedStringArray("stores","stores_upper"),"books":PackedStringArray("library","library_upper")}','radio_tracks=Array[AudioStream]([ExtResource("radio0"),ExtResource("radio1")])']
for key,value in d['tuning'].items():
    tuning.append(key+'='+('Vector3('+','.join(map(str,value))+')' if isinstance(value,list) else str(value)))
(ROOT/'data/tuning/progression.tres').write_text('\n'.join(tuning)+'\n')
