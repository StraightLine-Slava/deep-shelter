#!/usr/bin/env python3
"""Build the editable M1 room scene from authored room/section data."""
import json
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
D=json.loads((ROOT/'data/authoring/m1.json').read_text())
resources=[];nodes=[]
def ext(typ,path,key):resources.append(f'[ext_resource type="{typ}" path="res://{path}" id="{key}"]')
def sub(typ,key,props):resources.append(f'[sub_resource type="{typ}" id="{key}"]\n{props}')
def node(name,typ,parent,props=''):nodes.append(f'[node name="{name}" type="{typ}"'+(f' parent="{parent}"' if parent is not None else '')+f']\n{props}')
def v(x):return 'Vector3('+','.join(str(a) for a in x)+')'
def box(name,size,pos,mat,parent='Architecture',solid=True):
    sub('BoxMesh',name+'Mesh','size='+v(size))
    node(name,'MeshInstance3D',parent,'position='+v(pos)+f'\nmesh=SubResource("{name}Mesh")\nmaterial_override=SubResource("{mat}")')
    if solid:
        sub('BoxShape3D',name+'Shape','size='+v(size))
        node('Body','StaticBody3D',parent+'/'+name,'collision_layer=1\ncollision_mask=7')
        node('Collision','CollisionShape3D',parent+'/'+name+'/Body',f'shape=SubResource("{name}Shape")')
ext('Script','scripts/gameplay/training_room.gd','game')
ext('Resource','data/rooms/training.tres','room')
ext('Resource','data/tuning/interaction.tres','tuning')
ext('PackedScene','scenes/player/player.tscn','player')
ext('Script','scripts/gameplay/shelf_view.gd','shelfscript')
ext('Theme','assets/ui/foundation_theme.tres','theme')
ext('FontFile','assets/ui/fonts/JetBrainsMono.ttf','font')
for i,s in enumerate(D['sections']):ext('Resource',f'data/shelves/{s["id"]}.tres','section'+str(i))
for key,col in [('Concrete',(0.55,0.58,0.48)),('Cream',(0.73,0.72,0.59)),('Green',(0.29,0.43,0.35)),('Wood',(0.38,0.29,0.18)),('Metal',(0.22,0.29,0.24)),('Yellow',(0.73,0.56,0.24))]:
    sub('StandardMaterial3D',key,'albedo_color=Color('+','.join(map(str,col))+',1)\nroughness=0.85')
sub('Environment','Environment','background_mode=1\nbackground_color=Color(0.12,0.18,0.15,1)\nambient_light_source=3\nambient_light_color=Color(0.68,0.74,0.63,1)\nambient_light_energy=0.7\ntonemap_mode=2')
node('TrainingRoom','Node3D',None,'process_mode=3\nscript=ExtResource("game")\ndefinition=ExtResource("room")\ntuning=ExtResource("tuning")')
node('Environment','WorldEnvironment','.','environment=SubResource("Environment")')
node('Architecture','Node3D','.')
w,h,d=D['room']['size']
box('Floor',(w,.2,d),(0,-.1,0),'Concrete')
box('Ceiling',(w,.15,d),(0,h,0),'Cream')
for name,pos,size in [('Back',(0,.7,-d/2),(w,1.4,.2)),('Front',(0,.7,d/2),(w,1.4,.2)),('Left',(-w/2,.7,0),(.2,1.4,d)),('Right',(w/2,.7,0),(.2,1.4,d))]:
    box(name+'Lower',size,pos,'Green')
    upper=(size[0],h-1.4,size[2]); up=(pos[0],1.4+(h-1.4)/2,pos[2])
    box(name+'Upper',upper,up,'Cream')
box('Worktop',(5.2,.12,3.65),(0,.64,1.0),'Wood')
for i,x in enumerate([-2.3,2.3]):
    for j,z in enumerate([-.5,2.5]):box('TableLeg'+str(i)+str(j),(.1,.6,.1),(x,.3,z),'Metal')
box('LowCrate',(1,.2,.7),(-4,.1,1.8),'Yellow')
box('LowBeam',(1.3,.2,.7),(4,1.25,1),'Metal')
box('BeamPost',(.1,1.25,.7),(4.6,.625,1),'Metal')
for i,x in enumerate([-3,0,3]):
    box('LightFixture'+str(i),(1.5,.06,.12),(x,3.05,-.3),'Cream',solid=False)
    node('Practical'+str(i),'OmniLight3D','.',f'position=Vector3({x},2.8,-0.3)\nlight_color=Color(1,0.85,0.64,1)\nlight_energy=1.2\nomni_range=5.0\nshadow_enabled=false')
node('RoomSign','Label3D','.','position=Vector3(0,2.6,-4.37)\nfont=ExtResource("font")\nfont_size=64\npixel_size=0.005\ntext="ROOM_TRAINING"\nmodulate=Color(0.2,0.3,0.23,1)\noutline_size=0')
node('Items','Node3D','.')
node('Shelves','Node3D','.')
for i,s in enumerate(D['sections']):
    pos=s['position'].copy();pos[0]-=s['grid'][0]*s['cell'][0]/2
    node('Shelf'+str(i),'Node3D','Shelves',f'position={v(pos)}\nscript=ExtResource("shelfscript")\ndefinition=ExtResource("section{i}")\ntuning=ExtResource("tuning")')
nodes.append('[node name="Player" parent="." instance=ExtResource("player")]\nposition='+v(D['room']['player']))
node('Hand','Node3D','Player/Camera','position=Vector3(0.32,-0.32,-0.65)')
node('HUD','CanvasLayer','.')
node('Layout','Control','HUD','layout_mode=3\nanchors_preset=15\nanchor_right=1.0\nanchor_bottom=1.0\ngrow_horizontal=2\ngrow_vertical=2\nmouse_filter=2\ntheme=ExtResource("theme")')
def label(name,text,props):node(name,'Label','HUD/Layout','unique_name_in_owner=true\nmouse_filter=2\ntext="'+text+'"\n'+props)

node('TopShade','ColorRect','HUD/Layout','mouse_filter=2\nanchor_right=1.0\noffset_bottom=92.0\ncolor=Color(0.035,0.06,0.045,0.78)')
node('BottomShade','ColorRect','HUD/Layout','mouse_filter=2\nanchor_top=1.0\nanchor_bottom=1.0\nanchor_right=1.0\noffset_top=-130.0\ncolor=Color(0.035,0.06,0.045,0.78)')
node('TargetShade','ColorRect','HUD/Layout','mouse_filter=2\nanchor_left=0.5\nanchor_right=0.5\nanchor_top=1.0\nanchor_bottom=1.0\noffset_left=-380.0\noffset_right=380.0\noffset_top=-200.0\noffset_bottom=-156.0\ncolor=Color(0.035,0.06,0.045,0.8)')

label('RoomTitle','ROOM_TRAINING','offset_left=32.0\noffset_top=24.0\noffset_right=550.0\noffset_bottom=55.0\ntheme_override_font_sizes/font_size=20')
label('Counter','','anchor_left=1.0\nanchor_right=1.0\noffset_left=-600.0\noffset_right=-32.0\noffset_top=24.0\noffset_bottom=55.0\nhorizontal_alignment=2')
label('Crosshair','·','anchor_left=0.5\nanchor_right=0.5\nanchor_top=0.5\nanchor_bottom=0.5\noffset_left=-10.0\noffset_right=10.0\noffset_top=-15.0\noffset_bottom=15.0\nhorizontal_alignment=1\ntheme_override_font_sizes/font_size=30')
label('TargetText','','anchor_left=0.5\nanchor_right=0.5\nanchor_top=1.0\nanchor_bottom=1.0\noffset_left=-370.0\noffset_right=370.0\noffset_top=-192.0\noffset_bottom=-162.0\nhorizontal_alignment=1\ntheme_override_font_sizes/font_size=18')
label('Feedback','','anchor_left=0.5\nanchor_right=0.5\nanchor_top=0.5\nanchor_bottom=0.5\noffset_left=-480.0\noffset_right=480.0\noffset_top=80.0\noffset_bottom=120.0\nhorizontal_alignment=1\ntheme_override_colors/font_color=Color(1,0.8,0.43,1)')
label('CarryText','','anchor_top=1.0\nanchor_bottom=1.0\noffset_left=90.0\noffset_right=700.0\noffset_top=-110.0\noffset_bottom=-75.0')
node('CarryIcon','TextureRect','HUD/Layout','unique_name_in_owner=true\nmouse_filter=2\nanchor_top=1.0\nanchor_bottom=1.0\noffset_left=32.0\noffset_right=80.0\noffset_top=-116.0\noffset_bottom=-68.0\nexpand_mode=1\nstretch_mode=5')
label('Prompt','GAME_KEY_PROMPT','anchor_top=1.0\nanchor_bottom=1.0\noffset_left=32.0\noffset_right=1248.0\noffset_top=-56.0\noffset_bottom=-24.0\ntheme_override_font_sizes/font_size=13')
label('Monitor','','visible=false\nanchor_left=1.0\nanchor_right=1.0\noffset_left=-400.0\noffset_right=-32.0\noffset_top=60.0\noffset_bottom=90.0\nhorizontal_alignment=2')
node('PauseMenu','PanelContainer','HUD/Layout','unique_name_in_owner=true\nvisible=false\nanchor_left=0.5\nanchor_right=0.5\nanchor_top=0.5\nanchor_bottom=0.5\noffset_left=-250.0\noffset_right=250.0\noffset_top=-325.0\noffset_bottom=325.0')
node('Options','VBoxContainer','HUD/Layout/PauseMenu','layout_mode=2\ntheme_override_constants/separation=12')
p='HUD/Layout/PauseMenu/Options'
for name,typ,text,props in [
('Title','Label','GAME_PAUSED',''),('Resume','Button','GAME_RESUME',''),
('FovLabel','Label','GAME_FOV',''),('Fov','HSlider','', 'min_value=70.0\nmax_value=110.0\nstep=1.0\nvalue=85.0'),
('SensitivityLabel','Label','GAME_SENSITIVITY',''),('Sensitivity','HSlider','', 'min_value=0.01\nmax_value=2.0\nstep=0.01\nvalue=0.15'),
('StickSensitivityLabel','Label','GAME_STICK_SENSITIVITY',''),('StickSensitivity','HSlider','', 'min_value=0.1\nmax_value=5.0\nstep=0.1\nvalue=1.0'),
('HeadBob','CheckButton','GAME_HEAD_BOB',''),('ReduceMotion','CheckButton','GAME_REDUCE_MOTION',''),('InvertY','CheckButton','GAME_INVERT_Y',''),('Return','Button','GAME_RETURN','')]:
    node(name,typ,p,'unique_name_in_owner=true\nlayout_mode=2\n'+('text="'+text+'"\n' if text else '')+props)
(ROOT/'scenes/rooms/training_room.tscn').write_text('[gd_scene format=3]\n'+'\n\n'.join(resources+nodes)+'\n')
print('Built editable graybox scene.')
