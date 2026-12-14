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
