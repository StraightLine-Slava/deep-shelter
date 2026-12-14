#!/usr/bin/env python3
"""Rebuild the editable M3 placeholder kit, textures, ambience and room data.
Requires Pillow; content and proportions live in data/authoring/m3.json.
Preserves an existing LightmapGI bake; rebake it after architecture changes.
"""
import json, math, random, re, struct, wave
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
ROOT=Path(__file__).resolve().parents[1]
D=json.loads((ROOT/'data/authoring/m3.json').read_text())
OUT=ROOT/'assets/placeholder/pantry';OUT.mkdir(parents=True,exist_ok=True)
rng=random.Random(1986)
image=Image.new('RGB',(256,256));image.putdata([(v,v,v) for v in [rng.randint(230,250) for _ in range(256*256)]]);image.filter(ImageFilter.GaussianBlur(.7)).save(OUT/'grain.png')
font=str(ROOT/'assets/ui/fonts/JetBrainsMono.ttf')
for key,size,lines in [('title',(1024,176),['DEEP SHELTER  /  1986','02   П Р О Д О В О Л Ь С Т В И Е   /   PANTRY']),('warning',(384,512),['ВНИМАНИЕ','KEEP CLOSED','— 02 —','AIRLOCK','ЗАКРЫВАТЬ']),('manifest',(384,512),['INVENTORY / 86','01  CONSERVES','02  SUPPLIES','03  FIELD NOTES','','ПОРЯДОК —','ЭТО ЗАБОТА']),('crt',(512,320),['SHELTER OS  /  1986','--------------------','POWER: RESTORED','STORES: ONLINE','','WELCOME HOME.'])]:
 im=Image.new('RGB',size,(36,51,42) if key!='crt' else (6,18,13));dr=ImageDraw.Draw(im)
 dr.rectangle((8,8,size[0]-9,size[1]-9),outline=(181,164,112),width=3)
 for i,line in enumerate(lines):
  fs=26 if key!='title' else (43 if i==0 else 23)
  dr.text((24,24+i*(size[1]-40)//len(lines)),line,font=ImageFont.truetype(font,fs),fill=(150,210,156) if key=='crt' else (216,205,164))
 im.save(OUT/(key+'.png'))
# Preserve small lettering; disable the editor's automatic lossy 3D recompression.
for name in ['title','warning','manifest','crt']:
 import_path=OUT/(name+'.png.import')
 if import_path.exists():
  settings=import_path.read_text().replace('compress/mode=2','compress/mode=0')
  settings=settings.replace('detect_3d/compress_to=1','detect_3d/compress_to=0')
  import_path.write_text(settings)
# Alpha scuff/stain texture for projected decals (procedural original artwork).
im=Image.new('RGBA',(256,256));dr=ImageDraw.Draw(im)
for _ in range(180):
 x,y=rng.randrange(256),rng.randrange(256);r=rng.randrange(3,24)
 dr.ellipse((x-r,y-r,x+r,y+r),fill=(50,40,27,rng.randrange(5,45)))
im.save(OUT/'scuff.png')
# Original generated placeholder loops; no external recordings.
for key,seconds in [('hum',2),('radio',8),('relay',.16)]:
 path=ROOT/('assets/audio/music' if key=='radio' else 'assets/audio/ambience')/(key+'.wav');path.parent.mkdir(parents=True,exist_ok=True)
 rate=22050;values=[]
 for i in range(round(rate*seconds)):
  t=i/rate
  if key=='hum':v=.08*math.sin(2*math.pi*50*t)+.02*math.sin(2*math.pi*100*t)
  elif key=='relay':v=(rng.random()*2-1)*math.exp(-t*40)*.25
  else:
   # Four two-second chords, softened attack/release. 1980s electric-piano placeholder.
   chord=[[130.813,164.814,195.998],[110,130.813,164.814],[87.307,110,130.813],[97.999,123.471,146.832]][int(t//2)%4]
   env=min((t%2)*8,1)*min((2-t%2)*8,1)
   v=sum(math.sin(2*math.pi*f*t)+.12*math.sin(4*math.pi*f*t) for f in chord)*.06*env
  values.append(struct.pack('<h',int(max(-1,min(1,v))*32767)))
 with wave.open(str(path),'wb') as w:w.setparams((1,2,rate,0,'NONE','not compressed'));w.writeframes(b''.join(values))
 # Source importer settings are committed, so looping is reproducible on a clean import.
 if key!='relay' and not Path(str(path)+'.import').exists():
  (Path(str(path)+'.import')).write_text('[remap]\nimporter="wav"\ntype="AudioStreamWAV"\n\n[deps]\nsource_file="res://'+str(path.relative_to(ROOT))+'"\n\n[params]\nforce/8_bit=false\nforce/mono=false\nforce/max_rate=false\nedit/trim=false\nedit/normalize=false\nedit/loop_mode=2\nedit/loop_begin=0\nedit/loop_end=-1\ncompress/mode=0\n')

def v(a):return 'Vector3('+','.join(str(x) for x in a)+')'
def c(a):return 'Color('+','.join(str(x) for x in a)+',1)'
res=[];nodes=[]
def ext(t,path,k):res.append(f'[ext_resource type="{t}" path="res://{path}" id="{k}"]')
def sub(t,k,p):res.append(f'[sub_resource type="{t}" id="{k}"]\n{p}')
def node(n,t,p,props=''):nodes.append(f'[node name="{n}" type="{t}"'+(f' parent="{p}"' if p is not None else '')+']\n'+props)
ext('Texture2D','assets/placeholder/pantry/grain.png','grain')
ext('Texture2D','assets/placeholder/pantry/scuff.png','scuff')
ext('Shader','shaders/crt.gdshader','crtshader')
ext('Shader','shaders/dust_layer.gdshader','dustshader')
for m,col in D['materials'].items():sub('StandardMaterial3D',m,'albedo_color='+c(col)+'\nalbedo_texture=ExtResource("grain")\nuv1_scale=Vector3(3,3,3)\nroughness='+('.45' if m in ['steel','floor'] else '.85')+'\nmetallic='+('.6' if m in ['steel','pipe'] else '0'))
sub('Environment','Env','resource_local_to_scene=true\nbackground_mode=1\nbackground_color=Color(.09,.12,.1,1)\nambient_light_source=2\nambient_light_color=Color(.6,.65,.55,1)\nambient_light_energy=.2\ntonemap_mode=4\nreflected_light_source=2\nadjustment_enabled=true\nfog_enabled=true\nfog_density=.02\nfog_light_color=Color(.2,.25,.24,1)')
sub('ShaderMaterial','Dust','resource_local_to_scene=true\nshader=ExtResource("dustshader")\nshader_parameter/grain_texture=ExtResource("grain")\nshader_parameter/base_color=Color(.36,.25,.14,1)\nshader_parameter/dust_amount=.5')
node('PantryKit','Node3D',None)
node('Environment','WorldEnvironment','.','environment=SubResource("Env")')
node('Architecture','Node3D','.')
for part in D['parts']:
 n=re.sub(r'[^A-Za-z0-9_]', '_', part['name']);kind=part['kind'];mat=part['material']
 meshprops='size='+v(part['size']) if kind=='box' else f'top_radius={part["radius"]}\nbottom_radius={part["radius"]}\nheight={part["height"]}\nradial_segments=16\nrings=1'
 sub('BoxMesh' if kind=='box' else 'CylinderMesh',n+'Mesh',meshprops+'\nadd_uv2=true')
 node(n,'MeshInstance3D','Architecture','position='+v(part['position'])+'\nrotation_degrees='+v(part.get('rotation',[0,0,0]))+f'\nmesh=SubResource("{n}Mesh")\nmaterial_override=SubResource("'+('Dust' if n=='Worktop' else mat)+'")\ngi_mode=1')
 if part['solid']:
  sub('BoxShape3D',n+'Shape','size='+v(part['size']))
  node('Body','StaticBody3D','Architecture/'+n,'collision_layer=1\ncollision_mask=7');node('Collision','CollisionShape3D','Architecture/'+n+'/Body',f'shape=SubResource("{n}Shape")')
# Static low-energy bounce exists at all restoration stages.
for i,x in enumerate([-2,2]):node('BaseBounce'+str(i),'OmniLight3D','.',f'position=Vector3({x},2.95,0)\nlight_color=Color(.5,.6,.55,1)\nlight_energy=.12\nomni_range=6\nlight_bake_mode=1\nshadow_enabled=true')
for i,l in enumerate(D['lights']):
 node('Practical'+str(i),'OmniLight3D','.','position='+v(l['position'])+'\nlight_color='+c(l['color'])+f'\nlight_energy=0\nomni_range={l["range"]}\nlight_bake_mode=0\nshadow_enabled='+str(l['shadow']).lower())
 sub('StandardMaterial3D','BulbMat'+str(i),'resource_local_to_scene=true\nalbedo_color='+c(l['color'])+'\nemission_enabled=true\nemission='+c(l['color'])+'\nemission_energy_multiplier=0')
 sub('BoxMesh','BulbMesh'+str(i),'size='+v([1 if i in [1,2] else .2,.045,.1]))
 node('Bulb'+str(i),'MeshInstance3D','.','position='+v(l['position'])+f'\nmesh=SubResource("BulbMesh{i}")\nmaterial_override=SubResource("BulbMat{i}")\ncast_shadow=0')
for sign in D['signs']:
 n=sign['name'];ext('Texture2D','assets/placeholder/pantry/'+sign['texture']+'.png','tex'+n)
 if n=='CRT':sub('ShaderMaterial','Mat'+n,'resource_local_to_scene=true\nshader=ExtResource("crtshader")\nshader_parameter/screen_texture=ExtResource("texCRT")')
 else:sub('StandardMaterial3D','Mat'+n,f'albedo_texture=ExtResource("tex{n}")\nroughness=.85')
 sub('QuadMesh','Mesh'+n,'size=Vector2('+','.join(map(str,sign['size']))+')')
 node(n,'MeshInstance3D','.','position='+v(sign['position'])+'\nrotation_degrees='+v(sign.get('rotation',[0,0,0]))+f'\nmesh=SubResource("Mesh{n}")\nmaterial_override=SubResource("Mat{n}")\ncast_shadow=0')
node('Reflection','ReflectionProbe','.','position=Vector3(0,1.7,0)\nsize=Vector3(8,3.5,8)\nbox_projection=true\ninterior=true\nambient_mode=1\nintensity=.55\nmax_distance=12')
sub('ParticleProcessMaterial','DustProcess','direction=Vector3(0,-1,0)\nspread=50\ngravity=Vector3(0,-.015,0)\ninitial_velocity_min=.015\ninitial_velocity_max=.04\nscale_min=.006\nscale_max=.012\nemission_shape=3\nemission_box_extents=Vector3(3,1.1,3)\ncolor=Color(.8,.75,.52,.3)')
sub('StandardMaterial3D','DustMote','transparency=1\nshading_mode=0\nalbedo_color=Color(.7,.66,.48,.25)\nbillboard_mode=1\nbillboard_keep_scale=true')
sub('QuadMesh','DustMesh','size=Vector2(0.6,0.6)\nmaterial=SubResource("DustMote")')
node('Dust','GPUParticles3D','.','position=Vector3(0,1.7,0)\nemitting=false\namount=200\nlifetime=12\npreprocess=2\nvisibility_aabb=AABB(-4,-2,-4,8,4,8)\nprocess_material=SubResource("DustProcess")\ndraw_pass_1=SubResource("DustMesh")\ncast_shadow=0')
for i,(x,z) in enumerate([(-2.5,-2),(1.8,1),(0,-1.5)]):node('Scuff'+str(i),'Decal','.',f'position=Vector3({x},.03,{z})\nsize=Vector3(1.4,.12,1.4)\ntexture_albedo=ExtResource("scuff")\nmodulate=Color(.4,.35,.27,.4)\ndistance_fade_enabled=true\ndistance_fade_begin=12\ndistance_fade_length=4')
node('Fan','Node3D','.','position=Vector3(3.6,2.8,-3.75)')
sub('BoxMesh','Blade','size=Vector3(.55,.06,.03)')
for i,angle in enumerate([0,90]):node('Blade'+str(i),'MeshInstance3D','Fan',f'rotation_degrees=Vector3(0,0,{angle})\nmesh=SubResource("Blade")\nmaterial_override=SubResource("steel")')
# Explicit wall occluders; generated from the same modular envelope data.
for name,position,rotation,size in [('Back',[0,1.75,-4],[0,0,0],[8,3.5]),('Front',[0,1.75,4],[0,0,0],[8,3.5]),('Left',[-4,1.75,0],[0,90,0],[8,3.5]),('Right',[4,1.75,0],[0,90,0],[8,3.5])]:
 sub('QuadOccluder3D','Occ'+name,'size=Vector2('+','.join(map(str,size))+')')
 node('Occluder'+name,'OccluderInstance3D','.','position='+v(position)+'\nrotation_degrees='+v(rotation)+f'\noccluder=SubResource("Occ{name}")')
lightmap='assets/placeholder/pantry/pantry.lmbake'
if (ROOT/lightmap).exists():ext('LightmapGIData',lightmap,'bake')
node('LightmapGI','LightmapGI','.','quality=0\nbounces=2\nuse_denoiser=false\ninterior=true\nenvironment_mode=3\nenvironment_custom_color=Color(.2,.25,.22,1)\nenvironment_custom_energy=.15\ngenerate_probes_subdiv=1\n'+('light_data=ExtResource("bake")' if (ROOT/lightmap).exists() else ''))
(ROOT/'scenes/props/kit/pantry_kit.tscn').write_text('[gd_scene format=3]\n'+'\n\n'.join([r for r in res if r.startswith('[ext_resource')]+[r for r in res if not r.startswith('[ext_resource')]+nodes)+'\n')
# Restoration Resource.
r=['[gd_resource type="Resource" script_class="RestorationProfile" format=3]','[ext_resource type="Script" path="res://scripts/data/restoration_profile.gd" id="profile"]','[ext_resource type="Script" path="res://scripts/data/restoration_stage.gd" id="stage"]']
for key in ['radio','hum','relay']:r.append(f'[ext_resource type="AudioStream" path="res://assets/audio/{"music" if key=="radio" else "ambience"}/{key}.wav" id="{key}"]')
for i,stage in enumerate(D['stages']):
 r.append(f'[sub_resource type="Resource" id="stage{i}"]\nscript=ExtResource("stage")\nname_key=&"RESTORE_{i}"')
 for key,val in stage.items():r.append(key+'='+('PackedFloat32Array('+','.join(map(str,val))+')' if key=='light_energy' else c(val) if isinstance(val,list) else str(val)))
r.append('[resource]\nscript=ExtResource("profile")\nstages=Array[ExtResource("stage")](['+','.join(f'SubResource("stage{i}")' for i in range(4))+'])\nrelay_sound=ExtResource("relay")\nambience=ExtResource("hum")\nradio=ExtResource("radio")\nradio_position=Vector3(2.72,1.07,-2.12)\nambience_position=Vector3(0,2.8,0)\nrelay_position=Vector3(-3.2,2.5,-3.5)')
(ROOT/'data/restoration/pantry.tres').write_text('\n'.join(r)+'\n')
# Keep the proven 30-item game loop, with a denser, physically supported table layout.
room=(ROOT/'data/rooms/training.tres').read_text().replace('id = &"training"','id = &"pantry_slice"').replace('id=&"training"','id=&"pantry_slice"').replace('ROOM_TRAINING','ROOM_PANTRY')
itemdefs=json.loads((ROOT/'data/authoring/m1.json').read_text())['items'];index=[0]
scatter=D['scatter'];scatter_rng=random.Random(scatter['seed'])
def pose(m):
 i=index[0];index[0]+=1;x=scatter['origin'][0]+(i%scatter['columns'])*scatter['spacing'][0]+scatter_rng.uniform(-scatter['jitter'][0],scatter['jitter'][0]);z=scatter['origin'][2]+(i//scatter['columns'])*scatter['spacing'][1]+scatter_rng.uniform(-scatter['jitter'][1],scatter['jitter'][1]);y=scatter['origin'][1]+itemdefs[i%10]['size'][1]/2
 angle=math.radians(scatter_rng.uniform(-scatter['yaw_degrees'],scatter['yaw_degrees']));co=math.cos(angle);si=math.sin(angle)
 return f'transform=Transform3D({co},0,{-si},0,1,0,{si},0,{co},{x},{y},{z})'
room=re.sub(r'transform=Transform3D\([^\n]+',pose,room)
room=room.replace('[sub_resource type="Resource" id="spawn0"]','[ext_resource type="Resource" path="res://data/restoration/pantry.tres" id="restoration"]\n[sub_resource type="Resource" id="spawn0"]')
room+='restoration=ExtResource("restoration")\n'
(ROOT/'data/rooms/pantry.tres').write_text(room)
# Reuse HUD/player/shelf setup without modifying previous milestone fixtures.
source=(ROOT/'scenes/rooms/training_room.tscn').read_text();resource_text,first=source.split('[node ',1)
resource_text=resource_text.replace('scripts/gameplay/training_room.gd','scripts/gameplay/pantry_room.gd').replace('data/rooms/training.tres','data/rooms/pantry.tres')
resource_text+='\n[ext_resource type="PackedScene" path="res://scenes/props/kit/pantry_kit.tscn" id="kit"]\n[ext_resource type="Script" path="res://scripts/rendering/room_atmosphere.gd" id="atmosphere"]\n[ext_resource type="Resource" path="res://data/restoration/pantry.tres" id="restoration"]\n'
blocks=['[node '+b for b in first.split('[node ')];kept=[]
for b in blocks:
 header=b.split('\n')[0]
 if any(x in header for x in ['name="Architecture"','parent="Architecture','name="Environment"','name="RoomSign"','name="Practical']):continue
 if 'name="TrainingRoom"' in header:b=b.replace('TrainingRoom','PantryRoom')
 if 'name="Player"' in header:b=re.sub(r'position=Vector3\([^\n]+','position='+v(D['player']),b)
 for i,pos in enumerate(D['shelves']):
  if f'name="Shelf{i}"' in header:b=re.sub(r'position=Vector3\([^\n]+','position='+v(pos),b)
 if 'name="RoomTitle"' in header:b=b.replace('ROOM_TRAINING','ROOM_PANTRY')
 kept.append(b)
# Atmosphere references kit resources by NodePath; environment/material wired in PantryRoom before ready.
kept.append('[node name="Kit" parent="." instance=ExtResource("kit")]\n')
kept.append('[node name="Atmosphere" type="Node3D" parent="." node_paths=PackedStringArray("lights", "bulbs", "dust", "fan")]\nscript=ExtResource("atmosphere")\nprofile=ExtResource("restoration")\nlights=Array[NodePath](['+','.join('NodePath("../Kit/Practical'+str(i)+'")' for i in range(5))+'])\nbulbs=Array[NodePath](['+','.join('NodePath("../Kit/Bulb'+str(i)+'")' for i in range(5))+'])\ndust=NodePath("../Kit/Dust")\nfan=NodePath("../Kit/Fan")\n')
resource_blocks=re.split(r'(?=\[ext_resource|\[sub_resource)',resource_text)
resource_text=resource_blocks[0]+''.join(b for b in resource_blocks[1:] if b.startswith('[ext_resource'))+''.join(b for b in resource_blocks[1:] if b.startswith('[sub_resource'))
(ROOT/'scenes/rooms/pantry_room.tscn').write_text(resource_text+'\n'.join(kept))
for generated in ['scenes/props/kit/pantry_kit.tscn', 'scenes/rooms/pantry_room.tscn']:
 p=ROOT/generated;p.write_text(re.sub(r'(?<![\w])\.(\d)', r'0.\1', p.read_text()))
print('Built M3 kit, pantry, restoration, textures and original audio.')
