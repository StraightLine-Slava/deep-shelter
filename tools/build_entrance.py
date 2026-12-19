"""Rebuild only the menu night exterior. Distances are metres."""
import math
import random
from pathlib import Path

rng = random.Random(1986)
root = Path(__file__).resolve().parents[1]
assets = ['''[gd_scene format=3]
[ext_resource type="Script" path="res://scripts/ui/entrance.gd" id="script"]
[ext_resource type="Shader" path="res://shaders/night_sky.gdshader" id="sky"]
[ext_resource type="FontFile" path="res://assets/ui/fonts/JetBrainsMono.ttf" id="font"]
[sub_resource type="ShaderMaterial" id="sky_mat"]
shader=ExtResource("sky")
[sub_resource type="Sky" id="sky"]
sky_material=SubResource("sky_mat")
[sub_resource type="Environment" id="env"]
background_mode=2
sky=SubResource("sky")
ambient_light_source=3
ambient_light_color=Color(0.36,0.48,0.61,1)
ambient_light_sky_contribution=0.0
ambient_light_energy=0.58
fog_enabled=true
fog_density=0.014
fog_light_color=Color(0.16,0.27,0.33,1)
fog_sky_affect=0.12
tonemap_mode=2
tonemap_exposure=1.12''']
scene = ['''[node name="Entrance" type="Node3D"]
script=ExtResource("script")
[node name="Environment" type="WorldEnvironment" parent="."]
environment=SubResource("env")
[node name="Camera" type="Camera3D" parent="."]
position=Vector3(0,1.64,9.6)
fov=53.0
current=true
[node name="Moonlight" type="DirectionalLight3D" parent="."]
rotation_degrees=Vector3(-43,-55,0)
light_color=Color(0.51,0.65,0.89,1)
light_energy=0.56
shadow_enabled=true''']

def vector(numbers):
    return "Vector3(" + ",".join(f"{n:.5f}" for n in numbers) + ")"

for name, color in {
    'snow': '859999', 'path': '454f51', 'rock': '343f45', 'spruce': '15292a',
    'concrete': '777667', 'rim': '414442', 'frame': '222e30', 'door': '315552',
    'iron': '253839', 'gold': 'dc932c', 'lamp': 'ffbb56', 'red': 'ff4934',
    'glass': 'ffdf8a', 'wood': '62574b', 'frost': 'bac2bd'
}.items():
    rgb = ','.join(str((int(color[i:i+2], 16) / 255) ** 2.2) for i in (0, 2, 4))
    mat = f'[sub_resource type="StandardMaterial3D" id="{name}"]\nalbedo_color=Color({rgb},1)'
    if name in ('glass', 'lamp', 'red'):
        mat += f'\nemission_enabled=true\nemission=Color({rgb},1)\nemission_energy_multiplier=2.7'
    assets.append(mat)

meshes = {}
def prop(kind, mat, pos, size, rot=(0,0,0)):
    key = (kind,mat)
    if key not in meshes:
        uid = "mesh" + str(len(meshes))
        meshes[key] = uid
        geometry = {"box": 'BoxMesh', "fir": 'CylinderMesh', "rock": 'SphereMesh', "wheel": 'TorusMesh', "pipe": 'CylinderMesh'}[kind]
        props = {"box": "", "fir":"top_radius=0.0\nbottom_radius=0.5\nheight=1\nradial_segments=7","rock":"radial_segments=7\nrings=3","wheel":"inner_radius=0.405\nouter_radius=0.5\nring_segments=8\nrings=24","pipe":"height=1\nradial_segments=10"}[kind]
        assets.append(f'[sub_resource type="{geometry}" id="{uid}"]\nmaterial=SubResource("{mat}")\n{props}'.rstrip())
    scene.append(f'[node name="Prop{len(scene)}" type="MeshInstance3D" parent="."]\nposition={vector(pos)}\nrotation_degrees={vector(rot)}\nscale={vector(size)}\nmesh=SubResource("{meshes[key]}")')

def box(mat,pos,size,rot=(0,0,0)):
    prop('box',mat,pos,size,rot)

def light(pos,energy,radius):
    scene.append(f'[node name="Bulb{len(scene)}" type="OmniLight3D" parent="."]\nposition={vector(pos)}\nlight_color=Color(1,0.58,0.24,1)\nlight_energy={energy}\nomni_range={radius}\nshadow_enabled=true')

box('snow',(0,-.18,-10),(105,.3,100))
for i in range(70):
    x,z = rng.uniform(-24,28),rng.uniform(-33,-6)
    h = rng.uniform(4.2,11.5)
    prop('pipe','wood',(x,h*.35,z),(.21,h*.7,.21))
    for j in range(3):
        prop('fir','spruce',(x,h*(.33+.21*j),z),(h*(.43-j*.075),h*.53,h*(.43-j*.075)))
for side in (-1,1):
    for i in range(34):
        x=3.2+side*rng.uniform(3.8,14)
        z=rng.uniform(-3.7,2.8)
        h=rng.uniform(1.2,3.1)
        prop('rock','rock',(x,0,z),(3,h*1.5,3))
        prop('rock','snow',(x,h*.49,z),(2.92,h*.63,2.97))
for i in range(12):
    box('path',(3.2,0,1+i*.86),(3.18,.09,.82))
    for side in (-1,1):
        x=3.2+side*1.62
        box('rim',(x,.08,1+i*.86),(.15,.19,.84))
        if i in [2,5,8]:
            box('iron',(x,.45,1+i*.86),(.16,.85,.16))
            box('lamp',(x,.76,1+i*.86),(.17,.13,.17))
            box('frost',(x,.89,1+i*.86),(.22,.04,.22))
            if i==2: light((x,.76,1+i*.86),1.5,2)
box('concrete',(3.2,1.86,-1.5),(7,3.72,3))
box('rim',(3.2,3.66,-1.49),(7.4,.29,3.65))
box('snow',(3.2,3.87,-1.48),(7.48,.18,3.7))
for x in [-.12,.9,5.5,6.52]:
    box('rim',(x,1.73,.16),(.29,3.46,.5))
    box('snow',(x,3.45,.18),(.3,.09,.56))
for y in [.38,2.95]:
    box('rim',(3.2,y,.01),(7,.045,.04))
for x in [1.44,4.96]:
    box('concrete',(x,1.6,.38),(.42,3.2,.84))
    box('gold',(x,1.2,.81),(.37,.18,.04))
box('rim',(3.2,3.23,.42),(4.05,.27,1.2))
box('snow',(3.2,3.42,.42),(4.14,.14,1.26))
box('frame',(3.2,1.45,.2),(3,2.9,.39))
box('lamp',(3.2,1.41,.41),(2.72,2.76,.04))
box('door',(3.15,1.41,.5),(2.6,2.72,.13))
for x in [2.05,4.25]:
    box('iron',(x,1.44,.6),(.12,2.61,.12))
    for y in [.44,2.38]:
        box('rim',(x,y,.68),(.45,.22,.18))
for y in [.25,.79,1.96,2.53]:
    box('iron',(3.15,y,.62),(2.15,.11,.11))
for i in range(3):
    box('gold',(3.15,1.39,.74),(.06,.74,.045),(0,0,60*i))
prop('wheel','gold',(3.15,1.39,.77),(.82,.82,.82),(90,0,0))
prop('pipe','iron',(3.15,1.39,.8),(.18,.22,.18),(90,0,0))
box('frame',(3.2,3.02,.74),(1.48,.19,.32))
box('glass',(3.2,2.96,.79),(1.32,.15,.32))
light((3.2,2.72,1.22),7.2,5.6)
light((4.77,.45,1.07),1.4,2.1)
for i in range(7):
    box('iron',(.43,1.35+i*.115,.1),(.59,.07,.12))
box('frame',(5.96,1.55,.1),(.61,.83,.17))
box('red',(5.96,1.74,.2),(.36,.09,.05))
for i in range(3):
    box('iron',(5.96,1.31+i*.09,.19),(.36,.03,.04))
for x in [6.12,6.35]:
    prop('pipe','iron',(x,3.96,-1.2),(.19,2.1,.19))
    prop('pipe','rim',(x,5,-1.2),(.31,.11,.31))
scene.append('''[node name="Mark" type="Label3D" parent="."]
position=Vector3(3.15,2.25,0.58)
font=ExtResource("font")
pixel_size=0.006
font_size=64
outline_size=0
modulate=Color(0.91,0.77,0.49,1)
text="–  86  –"''')
(root/'scenes/main/entrance.tscn').write_text('\n'.join(assets+scene)+'\n')
