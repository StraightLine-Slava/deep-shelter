#!/usr/bin/env python3
"""Build the M2 stress room from authored dimensions and already baked PileData."""
import json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
d=json.loads((ROOT/'data/authoring/m2.json').read_text())
def ext(typ,path,key): return f'[ext_resource type="{typ}" path="res://{path}" id="{key}"]\n'
def vec(v):return 'Vector3('+','.join(map(str,v))+')'
def pose(v):return 'Transform3D(1,0,0,0,1,0,0,0,1,'+','.join(map(str,v))+')'
for s in d['sections']:
 text='[gd_resource type="Resource" script_class="ShelfSectionDef" format=3]\n'+ext('Script','scripts/data/shelf_section_def.gd','script')+ext('Resource',f'data/categories/{s["category"]}.tres','category')+ext('Material','assets/placeholder/shelf_material.tres','frame')
 text+=f'[resource]\nscript=ExtResource("script")\nid=&"{s["id"]}"\naccepted_category=ExtResource("category")\ngrid_size=Vector3i('+','.join(map(str,d['shelf_grid']))+')\ncell_size='+vec(d['shelf_cell'])+'\nframe_material=ExtResource("frame")\n'
 (ROOT/f'data/shelves/{s["id"]}.tres').write_text(text)
room='[gd_resource type="Resource" script_class="RoomDef" format=3]\n'+ext('Script','scripts/data/room_def.gd','script')+ext('Script','scripts/data/pile_placement.gd','placement')+ext('Script','scripts/data/shelf_section_def.gd','section')
for p in d['piles']:room+=ext('Resource',f'data/piles/{p["id"]}.tres',p['id'])
for s in d['sections']:room+=ext('Resource',f'data/shelves/{s["id"]}.tres',s['id'])
for p in d['piles']:room+=f'[sub_resource type="Resource" id="place_{p["id"]}"]\nscript=ExtResource("placement")\ndata=ExtResource("{p["id"]}")\ntransform='+pose(p['position'])+'\n'
room+='[resource]\nscript=ExtResource("script")\nid=&"stress"\nname_key=&"ROOM_STRESS"\npiles=Array[ExtResource("placement")](['+', '.join(f'SubResource("place_{p["id"]}")' for p in d['piles'])+'])\nsections=Array[ExtResource("section")](['+', '.join(f'ExtResource("{s["id"]}")' for s in d['sections'])+'])\n'
(ROOT/'data/rooms/stress.tres').write_text(room)
scene='[gd_scene format=3]\n'
for typ,path,key in [('Script','scripts/gameplay/training_room.gd','game'),('Resource','data/rooms/stress.tres','room'),('Resource','data/tuning/interaction.tres','tuning'),('PackedScene','scenes/player/player.tscn','player'),('Script','scripts/gameplay/shelf_view.gd','shelfscript'),('Theme','assets/ui/foundation_theme.tres','theme'),('FontFile','assets/ui/fonts/JetBrainsMono.ttf','font'),('Script','scripts/tools/pile_spawner.gd','spawner')]:scene+=ext(typ,path,key)
for s in d['sections']:scene+=ext('Resource',f'data/shelves/{s["id"]}.tres',s['id'])
for p in d['piles']:scene+=ext('Resource',f'data/piles/{p["id"]}_settings.tres',p['id'])
w,depth=d['room_size']
scene+='[sub_resource type="Environment" id="env"]\nbackground_mode=1\nbackground_color=Color(0.12,0.18,0.15,1)\nambient_light_source=3\nambient_light_color=Color(0.68,0.74,0.63,1)\nambient_light_energy=0.7\n'
scene+='[sub_resource type="StandardMaterial3D" id="floor_mat"]\nalbedo_color=Color(0.32,0.38,0.3,1)\nroughness=0.9\n'
scene+=f'[sub_resource type="BoxMesh" id="floor"]\nsize=Vector3({w},0.2,{depth})\n[sub_resource type="BoxShape3D" id="floor_shape"]\nsize=Vector3({w},0.2,{depth})\n'
scene+='[node name="StressRoom" type="Node3D"]\nprocess_mode=3\nscript=ExtResource("game")\ndefinition=ExtResource("room")\ntuning=ExtResource("tuning")\n'
scene+='[node name="Environment" type="WorldEnvironment" parent="."]\nenvironment=SubResource("env")\n[node name="Key" type="DirectionalLight3D" parent="."]\nrotation_degrees=Vector3(-60,-25,0)\nlight_color=Color(1,0.85,0.67,1)\nlight_energy=1.1\nshadow_enabled=false\n'
scene+='[node name="Floor" type="MeshInstance3D" parent="."]\nposition=Vector3(0,-0.1,0)\nmesh=SubResource("floor")\nmaterial_override=SubResource("floor_mat")\n[node name="Body" type="StaticBody3D" parent="Floor"]\n[node name="Shape" type="CollisionShape3D" parent="Floor/Body"]\nshape=SubResource("floor_shape")\n'
scene+='[node name="Items" type="Node3D" parent="."]\n[node name="Shelves" type="Node3D" parent="."]\n'
for s in d['sections']:scene+=f'[node name="{s["id"]}" type="Node3D" parent="Shelves"]\nscript=ExtResource("shelfscript")\ndefinition=ExtResource("{s["id"]}")\ntuning=ExtResource("tuning")\nposition='+vec(s['position'])+'\n'
scene+='[node name="Bakers" type="Node3D" parent="."]\n'
for p in d['piles']:scene+=f'[node name="{p["id"]}" type="Node3D" parent="Bakers"]\nscript=ExtResource("spawner")\nsettings=ExtResource("{p["id"]}")\noutput_path="res://data/piles/{p["id"]}.tres"\nposition='+vec(p['position'])+'\n'
scene+='[node name="Player" parent="." instance=ExtResource("player")]\nposition='+vec(d['player'])+'\n[node name="Hand" type="Node3D" parent="Player/Camera"]\nposition=Vector3(0.32,-0.32,-0.65)\n'
hud=(ROOT/'scenes/rooms/training_room.tscn').read_text().split('[node name="HUD"',1)[1]
scene+='[node name="HUD"'+hud.replace('ROOM_TRAINING','ROOM_STRESS')
(ROOT/'scenes/rooms/stress_room.tscn').write_text(scene)
