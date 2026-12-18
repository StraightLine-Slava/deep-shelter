#!/usr/bin/env python3
"""Reproducible contiguous bunker kit and playable scene. Geometry changes require rebaking GI."""
import json,math,re
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];D=json.loads((ROOT/'data/authoring/m5.json').read_text());W=D['world']
def vec(v):return 'Vector3('+','.join(str(round(x,6)) for x in v)+')'
def ext(t,p,i):return f'[ext_resource type="{t}" path="res://{p}" id="{i}"]'
refs=[ext('FontFile','assets/ui/fonts/JetBrainsMono.ttf','font'),ext('Script','scripts/rendering/room_atmosphere.gd','atmosphere'),ext('Resource','data/restoration/pantry.tres','restoration'),ext('Shader','shaders/crt.gdshader','crtshader')]
res=[];nodes=[];serial=0
def node(name,typ,parent='.',props='',extra=''):
 nodes.append(f'[node name="{name}" type="{typ}"'+('' if parent is None else f' parent="{parent}"')+extra+']\n'+props)
 return name if parent in ['.',None] else parent+'/'+name
for id,c in {'concrete':[.62,.64,.53],'cream':[.74,.72,.59],'green':[.26,.42,.33],'steel':[.27,.35,.32],'wood':[.46,.31,.18],'yellow':[.68,.52,.18],'linen':[.6,.55,.37],'dark':[.12,.18,.16]}.items():res.append(f'[sub_resource type="StandardMaterial3D" id="{id}"]\nalbedo_color=Color('+','.join(map(str,c))+',1)\nroughness=0.82')
res+=['[sub_resource type="StandardMaterial3D" id="glass"]\ntransparency=1\nalbedo_color=Color(.2,.4,.32,.15)\nroughness=.35','[sub_resource type="ShaderMaterial" id="crt"]\nshader=ExtResource("crtshader")\nshader_parameter/power=1.0','[sub_resource type="Environment" id="environment"]\nbackground_mode=1\nbackground_color=Color(.12,.17,.15,1)\nambient_light_source=3\nambient_light_color=Color(.7,.75,.65,1)\nambient_light_energy=.3\ntonemap_mode=4\nglow_enabled=true']
node('BunkerKit','Node3D',None)
node('Environment','WorldEnvironment',props='environment=SubResource("environment")')
node('Rooms','Node3D');node('Hub','Node3D');node('Vault','Node3D')
def box(parent,name,size,point,mat='steel',solid=True,occluder=False,bake=True):
 global serial
 serial+=1;id=f'b{serial}'
 res.append(f'[sub_resource type="BoxMesh" id="{id}m"]\nsize={vec(size)}\nadd_uv2=true')
 path=node(name,'MeshInstance3D',parent,f'position={vec(point)}\nmesh=SubResource("{id}m")\nmaterial_override=SubResource("{mat}")\ngi_mode={1 if bake else 2}\nlightmap_scale=0')
 if solid:
  res.append(f'[sub_resource type="BoxShape3D" id="{id}s"]\nsize={vec(size)}')
  body=node('Body','StaticBody3D',path);node('Collision','CollisionShape3D',body,f'shape=SubResource("{id}s")')
 if occluder:
  res.append(f'[sub_resource type="BoxOccluder3D" id="{id}o"]\nsize={vec(size)}')
  node('Occluder','OccluderInstance3D',path,f'occluder=SubResource("{id}o")')
 return path

def label(parent,name,text,point,angle=0,size=42):
 return node(name,'Label3D',parent,f'position={vec(point)}\nrotation={vec([0,angle,0])}\ntext={json.dumps(text,ensure_ascii=False)}\nfont=ExtResource("font")\nfont_size={size}\npixel_size=.01\nmodulate=Color(.84,.81,.62,1)')
def wall(parent,name,axis,side,door=False):
 spans=[(-8,-5.5,'wall'),(-5.5,-3,'window'),(-3,-1.5,'wall'),(-1.5,1.5,'door'),(1.5,3,'wall'),(3,5.5,'window'),(5.5,8,'wall')] if door else [(-8,8,'wall')]
 for i,(start,end,kind) in enumerate(spans):
  bands=[(0,1.4,'green'),(1.4,4,'cream')] if kind=='wall' else [(2.7,4,'cream')] if kind=='door' else [(0,1.2,'green'),(2.7,4,'cream'),(1.2,2.7,'glass')]
  for j,(low,high,material) in enumerate(bands):
   size=[.22,high-low,end-start] if axis=='x' else [end-start,high-low,.22]
   point=[side,(low+high)/2,(start+end)/2] if axis=='x' else [(start+end)/2,(low+high)/2,side]
   box(parent,f'{name}{i}_{j}',size,point,material,True,material!='glass')

for room in D['rooms']:
 rid=room['id'];path=node(rid,'Node3D','Rooms','position='+vec(room['origin']))
 architecture=node('Architecture','Node3D',path)
 box(architecture,'Floor',[16,.2,16],[0,-.1,0],'concrete',occluder=True)
 box(architecture,'Ceiling',[16,.2,16],[0,4.1,0],'cream',occluder=True)
 west=room['origin'][0]<0;east=room['origin'][0]>0
 wall(architecture,'West','x',-8,east);wall(architecture,'East','x',8,west);wall(architecture,'North','z',-8,rid=='airlock');wall(architecture,'South','z',8)
 label(path,'Name','ROOM_'+rid.upper(),[0,3.35,-7.8],0)
 # Windows and open doors retain sightlines across the central spine.
 for i,(x,z) in enumerate([(-4,-4),(4,-4),(-4,4),(4,4),(0,0)]):
  box(path,f'Fixture{i}',[1.6,.09,.22],[x,3.75,z],'steel',False)
  node(f'Light{i}','OmniLight3D',path,f'position={vec([x,3.5,z])}\nlight_color=Color('+','.join(map(str,room['color']))+',1)\nlight_energy=.35\nomni_range=11\nshadow_enabled=false\nlight_bake_mode=0')
 node('BaseBounce','OmniLight3D',path,'position=Vector3(0,3,0)\nlight_color=Color(.78,.8,.63,1)\nlight_energy=.2\nomni_range=15\nlight_bake_mode=1\nshadow_enabled=true')
 node('Reflection','ReflectionProbe',path,'position=Vector3(0,2,0)\nsize=Vector3(15.8,3.9,15.8)\nbox_projection=true\ninterior=true\nmax_distance=22')
 # Both radio/relay sources and staged lights are room-owned.
 node('Atmosphere','Node3D',path,'script=ExtResource("atmosphere")\nprofile=ExtResource("restoration")\nlights=Array[NodePath](['+','.join(f'NodePath("../Light{i}")' for i in range(5))+'])',extra=' node_paths=PackedStringArray("lights")')
 for n,f in enumerate(room['furniture']):
  p=node(f'Furniture{n}','Node3D',path,'position='+vec(f['position']));kind=f['kind']
  if kind=='table':
   box(p,'Top',[2.2,.12,1.1],[0,.9,0],'wood')
   for i,(x,z) in enumerate([(-.95,-.4),(.95,-.4),(-.95,.4),(.95,.4)]):box(p,f'Leg{i}',[.09,.9,.09],[x,.45,z])
  elif kind=='bed':
   box(p,'Frame',[1.2,.45,2.1],[0,.225,0]);box(p,'Mattress',[1.12,.2,2],[0,.55,0],'linen');box(p,'Pillow',[.8,.15,.45],[0,.72,-.65],'cream')
  elif kind=='generator':
   box(p,'Engine',[1.8,1.5,1.1],[0,.75,0],'green');box(p,'Panel',[.6,.4,.04],[0,1,.58],'dark')
   for i in range(5):box(p,f'Vent{i}',[1.3,.035,.025],[0,.35+i*.12,.57],'steel',False)
  else:
   box(p,'Case',[1.5,1.8,.55],[0,.9,0],'wood');box(p,'Door',[1.35,1.6,.05],[0,.9,.3],'green')
 # Repeating low rails and hazard thresholds provide landmarks without cluttering aisles.
 for i in range(5):box(path,f'Hazard{i}',[.22,.01,.5],[-.6+i*.3,.01,7.3],'yellow',False,False,False)

# Central spine and actual descending steps. Upper landings leave a full head-clearance stairwell.
lo=W['hub_z_min'];hi=W['hub_z_max'];mid=(lo+hi)/2;length=hi-lo
for x in [-3.9,3.9]:box('Hub',f'UpperSide{x}',[4.2,.2,length],[x,-.1,mid],'concrete',True,True)
for name,z0,z1 in [('Front',W['stair_z_start'],hi),('Back',lo,W['stair_z_end'])]:box('Hub','Upper'+name,[3.6,.2,z1-z0],[0,-.1,(z0+z1)/2],'concrete',True,True)
box('Hub','LowerFloor',[12,.2,length],[0,-5.1,mid],'concrete',True,True)
box('Hub','UpperCeiling',[12,.2,length],[0,4.1,mid],'cream',True,True)
box('Hub','UpperEndWall',[12,4,.2],[0,2,lo],'green',True,True)
box('Hub','LowerFrontWall',[12,4,.2],[0,-3,hi],'green',True,True)
for side in [-1,1]:
 for y in [.45,.9]:box('Hub',f'Guard{side}_{y}',[.07,.08,W['stair_z_start']-W['stair_z_end']],[side*1.8,y,(W['stair_z_start']+W['stair_z_end'])/2],'yellow')
for floor in [0,-5]:
 for side in [-1,1]:
  for i,(a,b) in enumerate([(lo,-21.5),(-18.5,-1.5),(1.5,hi)]):box('Hub',f'Wall{floor}_{side}_{i}',[.2,4,b-a],[side*6,floor+2,(a+b)/2],'green',True,True)
 for z in [-20,0]:
  for side in [-1,1]:
   box('Hub',f'Corridor{floor}_{z}_{side}',[4.1,.2,3],[side*8,floor-.1,z],'concrete',True,True)
   box('Hub',f'CorridorCeiling{floor}_{z}_{side}',[4.1,.2,3],[side*8,floor+4.1,z],'cream',True,True)
   for edge in [-1,1]:box('Hub',f'CorridorWall{floor}_{z}_{side}_{edge}',[4.1,4,.2],[side*8,floor+2,z+edge*1.5],'green',True,True)
 for i,z in enumerate([-25,-15,-5,5,12]):node(f'HubLight{floor}_{i}','OmniLight3D','Hub',f'position=Vector3(0,{floor+3.5},{z})\nlight_color=Color(.85,.78,.55,1)\nlight_energy=.65\nomni_range=9\nlight_bake_mode=1')
for i in range(W['stair_steps']):
 tread=(W['stair_z_start']-W['stair_z_end'])/W['stair_steps'];rise=D['tuning']['floor_height']/W['stair_steps']
 box('Hub',f'Step{i}',[W['stair_width'],rise,tread+.005],[0,-rise*(i+.5),W['stair_z_start']-tread*(i+.5)],'steel')
 box('Hub',f'StepMark{i}',[W['stair_width'],.008,.04],[0,-rise*i+.005,W['stair_z_start']-tread*(i+1)],'yellow',False,False,False)
 for side in [-1,1]:box('Hub',f'Rail{i}_{side}',[.06,1,.06],[side*1.7,-rise*i+.5,W['stair_z_start']-tread*(i+.5)],'yellow')
for side in [-1,1]:
 p=node(f'StairHandrail{side}','Node3D','Hub',f'position=Vector3({side*1.7},-1.5,-2)\nrotation=Vector3({-math.atan(.25)},0,0)')
 box(p,'Rail',[.07,.08,math.sqrt(425)],[0,0,0],'yellow')
label('Hub','UpperSign','UPPER LEVEL / ЖИЛОЙ ЭТАЖ',[0,3.2,13],math.pi)
label('Hub','LowerSign','LOWER LEVEL / СКЛАДЫ',[0,-1.8,-26],0)
# Vault barrier is animated by gameplay; surrounding static architecture stays baked.
box('Vault','Floor',[12,.2,16],[0,-5.1,-38],'concrete',True,True)
for side in [-1,1]:box('Vault',f'Side{side}',[.2,4,16],[side*6,-3,-38],'cream',True,True)
box('Vault','Ceiling',[12,.2,10],[0,-.9,-35],'cream',True,True)
for side in [-1,1]:box('Vault',f'Bulkhead{side}',[4.5,4,.4],[side*3.75,-3,-32],'steel',True,True)
box('Vault','VaultDoor',[3,3.9,.35],W['vault_position'][:1]+[-3.05,-32],'steel',True,False,False)
label('Vault','VaultLabel','VAULT_LOCKED',[0,-1.5,-31.7],0)
box('Vault','DaylightGround',[12,.15,8],[0,-5.08,-47],'green',True,False,False)
node('Daylight','OmniLight3D','Vault','position=Vector3(0,-2,-43)\nlight_color=Color(1,.86,.61,1)\nlight_energy=3\nomni_range=14\nlight_bake_mode=1')
# Diegetic terminals and optional tape/log readers.
for name,pos in [('CRT',W['terminal_position']),('TapePlayer',W['tape_position']),('LogReader',W['terminal_log_position'])]:
 p=node(name,'Node3D',props='position='+vec(pos));box(p,'Case',[.7,.6,.38],[0,0,0],'wood')
 box(p,'Screen',[.56,.38,.015],[0,.04,.2],'crt',False,False,False)
# Optional display cabinet uses real discovered robot scenes added by the gameplay adapter.
cab=node('DisplayCabinet','Node3D',props='position='+vec(W['cabinet_position']))
for y in range(7):box(cab,f'Shelf{y}',[3,.05,.45],[0,.3+y*.42,0],'wood')
for side in [-1,1]:box(cab,f'Side{side}',[.06,2.65,.45],[side*1.5,1.6,0],'wood')
label(cab,'Label','TIN_ROBOTS',[0,3.2,.1],0,30)
lightmap='assets/placeholder/bunker/bunker.lmbake'
if (ROOT/lightmap).exists():refs.append(ext('LightmapGIData',lightmap,'bake'))
node('LightmapGI','LightmapGI',props='quality=0\nbounces=2\nuse_denoiser=false\ninterior=true\nenvironment_mode=3\nenvironment_custom_color=Color(.2,.25,.22,1)\nenvironment_custom_energy=.2\ngenerate_probes_subdiv=1\n'+('light_data=ExtResource("bake")' if (ROOT/lightmap).exists() else ''))
path=ROOT/'scenes/props/kit/bunker_kit.tscn';path.write_text(re.sub(r'(?<![\w])\.(\d)',r'0.\1','\n'.join(['[gd_scene format=3]',*refs,*res,*nodes])+'\n'))
# Reuse the verified HUD/player scene contract while leaving the M4 fixture untouched.
source=(ROOT/'scenes/rooms/progression_room.tscn').read_text();parts=re.split(r'(?=\[node )',source);header=parts[0].replace('scripts/gameplay/progression_room.gd','scripts/gameplay/bunker/bunker_room.gd').replace('scenes/props/kit/pantry_kit.tscn','scenes/props/kit/bunker_kit.tscn').replace('data/tuning/progression.tres','data/bunker/tuning.tres')
header=header.replace('[sub_resource',ext('Resource','data/bunker/world.tres','bunker')+'\n[sub_resource',1);kept=[]
for part in parts[1:]:
 if part.startswith('[node name="Shelf') and 'parent="Shelves"' in part.split('\n')[0]:continue
 if part.startswith('[node name="Atmosphere"'):continue
 if part.startswith('[node name="ProgressionRoom"'):
  part=part.replace('name="ProgressionRoom"','name="BunkerRoom"').replace('script=ExtResource("game")','script=ExtResource("game")\nbunker_definition=ExtResource("bunker")')
 kept.append(part)
(ROOT/'scenes/rooms/bunker.tscn').write_text((header+''.join(kept)).rstrip()+'\n')
tuning=(ROOT/'data/tuning/progression.tres').read_text().replace('data/progression/catalog.tres','data/bunker/progression.tres')
for key,values in [('terminal_position',W['terminal_position']),('cart_position',W['cart_position']),('cat_position',W['cat_position']),('poster_position',W['poster_position'])]:tuning=re.sub(r'^'+key+r'=.*$',key+'='+vec(values),tuning,flags=re.M)
living=next(r for r in D['rooms'] if r['id']=='living')
lo=[living['origin'][i]-D['tuning']['room_size'][i]/2 if i!=1 else living['origin'][i]-.2 for i in range(3)]
tuning+='\ncat_home_bounds=AABB('+','.join(map(str,lo+[D['tuning']['room_size'][0],D['tuning']['room_size'][1],D['tuning']['room_size'][2]]))+')\n'
(ROOT/'data/bunker/tuning.tres').write_text(tuning)
print('Built contiguous two-floor bunker kit, stairs, vault and scene')
