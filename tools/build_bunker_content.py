#!/usr/bin/env python3
"""Author fixed-count pile inputs, shelf sections and room manifests from M5 data."""
import json,random,math
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];D=json.loads((ROOT/'data/authoring/m5.json').read_text())
def write(path,text):p=ROOT/path;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(text)
def ext(t,p,i):return f'[ext_resource type="{t}" path="res://{p}" id="{i}"]'
def vec(v):return 'Vector3('+','.join(map(str,v))+')'
def pose(x,y,z,angle=0):
 c=round(math.cos(angle),8);s=round(math.sin(angle),8)
 return f'Transform3D({c},0,{s},0,1,0,{-s},0,{c},{x},{y},{z})'
manifest=[];roomfiles=[];nextid=0
for ri,room in enumerate(D['rooms']):
 rid=room['id'];categories=[c for c in D['categories'] if c['room']==rid];sections=[];positions=[];groups={};configs=[]
 hookroom=rid in ['workshop','armory']
 # Allocate bays in pairs. Leave the north cabinet, doorways and corners clear.
 north=[(-3.55,-6.65,0),(-.4,-6.65,0),(2.75,-6.65,0)]
 west=[(-6.65,z,math.pi/2) for z in [3.05,0,6.1,-3.05]]
 east=[(6.65,z,-math.pi/2) for z in [-5.8,-2.75,.3,3.35]]
 bays=north+(west if room['origin'][0]<0 else east)
 if rid=='airlock':bays=[north[2],west[0],west[1],east[1]]
 if rid=='living':bays=[(-5.7,-6.65,0),north[2],*east[:3]]
 if hookroom:bays=[(2.4,-6.65,0),*west,east[0],east[3],(5.8,6.65,math.pi)]
 slots=[(x,y,z,angle) for x,z,angle in bays for y in [.25,1.85]]
 if hookroom:slots.insert(0,(-3.65,.25,-6.65,0))
 for category in categories:
  cid=category['id']
  for n in range(category['sections']):
   sid=f'{rid}_{cid}_{n:02}';hook=hookroom and len(sections)==0;pattern=3 if hook else category['pattern'];grid=[16,6,1] if hook else [8,3,4]
   path=f'data/shelves/bunker/{sid}.tres'
   text=['[gd_resource type="Resource" script_class="ShelfSectionDef" format=3]',ext('Script','scripts/data/shelf_section_def.gd','s'),ext('Resource',f'data/categories/bunker/{cid}.tres','c'),ext('Material','assets/placeholder/shelf_material.tres','m'),'[resource]','script=ExtResource("s")',f'id=&"{sid}"','accepted_category=ExtResource("c")','grid_size=Vector3i('+','.join(map(str,grid))+')','cell_size='+vec(D['tuning']['cell_size']),f'fill_pattern={pattern}','frame_material=ExtResource("m")','plate_min_width=1.5','label_font_size=32',f'interior_tiers={str(pattern in [0,2]).lower()}']
   write(path,'\n'.join(text)+'\n');sections.append((sid,path));positions.append(pose(*slots[len(sections)-1]));groups.setdefault(f'{cid}_{n//2}',[]).append(sid)
 optional=[r['id'] for r in D['robots'] if r['room']==rid]+['find_'+e['id'] for e in D['lore'] if e['room']==rid]
 for category in categories:
  entries=[i for i in D['items'] if i['category']==category['id']];sequence=[i['id'] for i in entries for _ in range(i['count'])]
  random.Random(D['seed']+ri+len(configs)*101).shuffle(sequence)
  for offset in range(0,len(sequence),D['tuning']['pile_size']):
   chosen=sequence[offset:offset+D['tuning']['pile_size']]
   if not configs:chosen+=optional;random.Random(D['seed']+ri).shuffle(chosen)
   types=list(dict.fromkeys(chosen));pid=f'{rid}_{len(configs):02}';config=f'data/pile_configs/bunker/{pid}.tres';output=f'data/piles/bunker/{pid}.tres'
   text=['[gd_resource type="Resource" script_class="PileBakeSettings" format=3]',ext('Script','scripts/data/pile_bake_settings.gd','s'),ext('Script','scripts/data/item_def.gd','item')]+[ext('Resource',f'data/items/bunker/{id}.tres',f'i{i}') for i,id in enumerate(types)]
   text+=['[resource]','script=ExtResource("s")',f'pile_id=&"{pid}"','items=Array[ExtResource("item")](['+','.join(f'ExtResource("i{i}")' for i in range(len(types)))+'])','type_sequence=PackedInt32Array('+','.join(str(types.index(id)) for id in chosen)+')',f'count={len(chosen)}',f'first_instance_id={nextid}',f'seed_value={D["seed"]+nextid}','area='+vec(D['tuning']['pile_area']),'maximum_frames=3600','sleep_confirmation_frames=30']
   write(config,'\n'.join(text)+'\n');nextid+=len(chosen);entry={'id':pid,'settings':'res://'+config,'output':'res://'+output,'count':len(chosen),'room':rid,'position':[[-4.3,0,4.3][len(configs)%3],0,[-3.4,.9,5.2][len(configs)//3]]};manifest.append(entry);configs.append(entry)
 roompath=f'data/rooms/bunker/{rid}.tres';refs=[ext('Script','scripts/data/room_def.gd','s'),ext('Script','scripts/data/shelf_section_def.gd','section'),ext('Script','scripts/data/pile_placement.gd','pile'),ext('Resource','data/restoration/bunker.tres','restoration')]+[ext('Resource',p,f's{i}') for i,(_,p) in enumerate(sections)]
 existing=[c for c in configs if (ROOT/c['output'].removeprefix('res://')).exists()]
 for i,c in enumerate(existing):refs += [ext('Resource',c['output'].removeprefix('res://'),f'p{i}')]
 for i,c in enumerate(existing):refs += [f'[sub_resource type="Resource" id="placement{i}"]','script=ExtResource("pile")',f'data=ExtResource("p{i}")','transform='+pose(*c['position'])]
 text=['[gd_resource type="Resource" script_class="RoomDef" format=3]',*refs,'[resource]','script=ExtResource("s")',f'id=&"{rid}"',f'name_key=&"ROOM_{rid.upper()}"','restoration=ExtResource("restoration")','sections=Array[ExtResource("section")](['+','.join(f'ExtResource("s{i}")' for i in range(len(sections)))+'])','piles=Array[ExtResource("pile")](['+','.join(f'SubResource("placement{i}")' for i in range(len(existing)))+'])']
 write(roompath,'\n'.join(text)+'\n')
 path=f'data/bunker/rooms/{rid}.tres';text=['[gd_resource type="Resource" script_class="BunkerRoomDef" format=3]',ext('Script','scripts/data/bunker_room_def.gd','s'),ext('Resource',roompath,'room'),'[resource]','script=ExtResource("s")','room=ExtResource("room")','origin='+vec(room['origin']),'size='+vec(D['tuning']['room_size']),f'floor_index={room["floor"]}','shelf_groups={'+','.join('"'+k+'":PackedStringArray('+','.join('"'+id+'"' for id in v)+')' for k,v in groups.items())+'}','shelf_poses=Array[Transform3D](['+','.join(positions)+'])','connections=PackedStringArray('+','.join('"'+v+'"' for v in room['connections'])+')','light_color=Color('+','.join(map(str,room['color']))+',1)']
 write(path,'\n'.join(text)+'\n');roomfiles.append('res://'+path)
write('data/bunker/bakes.json',json.dumps(manifest,indent=2)+'\n');write('data/bunker/rooms.json',json.dumps(roomfiles,indent=2)+'\n')
print(f'Authored {len(manifest)} pile inputs, {sum(c["sections"] for c in D["categories"])} sections and {nextid} item instances; regenerate after baking to link piles')

hubs={hub:[r['id'] for r in D['rooms'] if (r['floor']==0)==(hub=='upper_hub')]+['lower_hub' if hub=='upper_hub' else 'upper_hub'] for hub in ['upper_hub','lower_hub']}
text=['[gd_resource type="Resource" script_class="BunkerDef" format=3]',ext('Script','scripts/data/bunker_def.gd','s'),ext('Script','scripts/data/bunker_room_def.gd','room'),ext('Resource','data/bunker_catalog.tres','catalog')]+[ext('Resource',p.removeprefix('res://'),f'r{i}') for i,p in enumerate(roomfiles)]
text+=['[resource]','script=ExtResource("s")','catalog=ExtResource("catalog")','rooms=Array[ExtResource("room")](['+','.join(f'ExtResource("r{i}")' for i in range(len(roomfiles)))+'])',f'required_items={D["required_items"]}','hub_connections={'+','.join('"'+k+'":PackedStringArray('+','.join('"'+v+'"' for v in vals)+')' for k,vals in hubs.items())+'}']
write('data/bunker/world.tres','\n'.join(text)+'\n')

# Preserve the M4 fixture catalog while using optional-content achievements here.
import re
catalog=(ROOT/'data/progression/catalog.tres').read_text()
for achievement in D['achievements']:
 pattern=r'id=&"'+re.escape(achievement['replace'])+r'"\nname_key=&"[^"\n]+"\nmetric=&"[^"\n]+"\nthreshold=\d+'
 value=f'id=&"{achievement["id"]}"\nname_key=&"ACH_{achievement["id"].upper()}"\nmetric=&"{achievement["metric"]}"\nthreshold={achievement["threshold"]}'
 catalog,count=re.subn(pattern,value,catalog);assert count==1,achievement
write('data/bunker/progression.tres',catalog)
p=ROOT/'data/bunker/world.tres';text=p.read_text().replace('[resource]',ext('Resource','data/bunker/progression.tres','progression')+'\n[resource]').replace('catalog=ExtResource("catalog")','catalog=ExtResource("catalog")\nprogression_catalog=ExtResource("progression")');p.write_text(text)

p=ROOT/'data/bunker/world.tres';text=p.read_text()
positions={}
for room in D['rooms']:
 side='west' if room['origin'][0]<0 else 'east' if room['origin'][0]>0 else 'airlock'
 positions[room['id']]=[a+b for a,b in zip(room['origin'],D['world']['chute_offsets'][side])]
text+='chute_positions={'+','.join('"'+k+'":'+vec(v) for k,v in positions.items())+'}\n'
text+='vault_position='+vec(D['world']['vault_position'])+'\ndaylight_position='+vec(D['world']['daylight_position'])+'\n'
p.write_text(text)
