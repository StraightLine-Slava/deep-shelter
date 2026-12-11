#!/usr/bin/env python3
"""Deterministic M1 placeholder source builder. Edit data/authoring/m1.json, not this script's content."""
import csv, io, json, math, struct, wave
from pathlib import Path
from xml.sax.saxutils import escape
ROOT = Path(__file__).resolve().parents[1]
DATA = json.loads((ROOT/'data/authoring/m1.json').read_text())
def write(path, content):
    p=ROOT/path; p.parent.mkdir(parents=True,exist_ok=True); p.write_text(content)
def vec(v): return 'Vector3('+', '.join(str(x) for x in v)+')'
def color(v): return 'Color('+', '.join(str(x) for x in v)+', 1)'
def ext(typ,path,ident): return f'[ext_resource type="{typ}" path="res://{path}" id="{ident}"]\n'
def resource(cls,script,props,extras=''):
    return f'[gd_resource type="Resource" script_class="{cls}" format=3]\n'+ext('Script',script,'script')+extras+'\n[resource]\nscript=ExtResource("script")\n'+props
translations={}
for c in DATA['categories']:
    key='CAT_'+c['id'].upper(); translations[key]=(c['en'],c['ru'])
    write(f'data/categories/{c["id"]}.tres',resource('CategoryDef','scripts/data/category_def.gd',f'id=&"{c["id"]}"\nname_key=&"{key}"\ncolor={color(c["color"])}\nicon_shape={c["shape"]}\nfloor_zone=&"upper"\n'))
for item in DATA['items']:
    ident=item['id']; x,y,z=item['size']; kind=item['kind']; key='ITEM_'+ident.upper(); translations[key]=(item['en'],item['ru'])
    scene='[gd_scene format=3]\n'+ext('FontFile','assets/ui/fonts/JetBrainsMono.ttf','font')
    scene+='[sub_resource type="StandardMaterial3D" id="bodymat"]\nalbedo_color='+color(item['color'])+'\nroughness=0.72\n'
    scene+='[sub_resource type="StandardMaterial3D" id="metal"]\nalbedo_color=Color(0.54,0.57,0.51,1)\nmetallic=0.7\nroughness=0.45\n'
    if kind in ('can','bottle'):
        scene+=f'[sub_resource type="CylinderMesh" id="body"]\ntop_radius={x/2 if kind=="can" else x*.32}\nbottom_radius={x/2}\nheight={y-0.012}\nradial_segments=20\nrings=1\n'
    else: scene+=f'[sub_resource type="BoxMesh" id="body"]\nsize={vec(item["size"])}\n'
    scene+=f'[sub_resource type="CylinderMesh" id="cap"]\ntop_radius={x*.49 if kind=="can" else x*.32}\nbottom_radius={x*.49 if kind=="can" else x*.32}\nheight=0.012\nradial_segments=20\nrings=1\n'
    # Labels are intentionally rendered through one-shot transparent viewports in M1.
    # They become baked shared atlas surfaces before the M2 instancing conversion.
    label_width=max(x*.9,0.055); label_height=y*.65
    scene+='[sub_resource type="ViewportTexture" id="labeltexture"]\nresource_local_to_scene=true\nviewport_path=NodePath("LabelViewport")\n'
    scene+='[sub_resource type="StandardMaterial3D" id="labelmat"]\nresource_local_to_scene=true\nshading_mode=0\nalbedo_texture=SubResource("labeltexture")\nroughness=1.0\n'
    scene+=f'[sub_resource type="QuadMesh" id="labelquad"]\nsize=Vector2({label_width},{label_height})\n'
    scene+=f'[node name="{ident}" type="Node3D"]\n[node name="Body" type="MeshInstance3D" parent="."]\nmesh=SubResource("body")\nmaterial_override=SubResource("bodymat")\n'
    if kind in ('can','bottle'):
        scene+=f'[node name="Cap" type="MeshInstance3D" parent="."]\nposition=Vector3(0,{y/2-0.006},0)\nmesh=SubResource("cap")\nmaterial_override=SubResource("metal")\n'
    scene+='[node name="LabelViewport" type="SubViewport" parent="."]\ntransparent_bg=true\nsize=Vector2i(256,256)\nrender_target_update_mode=1\n'
    scene+='[node name="Paper" type="ColorRect" parent="LabelViewport"]\noffset_right=256.0\noffset_bottom=256.0\ncolor=Color(0.82,0.79,0.62,1)\n'
    scene+='[node name="Text" type="Label" parent="LabelViewport"]\noffset_left=10.0\noffset_top=20.0\noffset_right=246.0\noffset_bottom=236.0\ntheme_override_fonts/font=ExtResource("font")\ntheme_override_font_sizes/font_size=64\ntheme_override_colors/font_color=Color(0.12,0.18,0.14,1)\nhorizontal_alignment=1\nvertical_alignment=1\nautowrap_mode=2\ntext="'+key+'"\n'
    scene+=f'[node name="Label" type="MeshInstance3D" parent="."]\nposition=Vector3(0,0,{z/2+.003})\nmesh=SubResource("labelquad")\nmaterial_override=SubResource("labelmat")\n'
    write(f'scenes/props/items/{ident}.tscn',scene)
    rgb='#'+''.join(f'{round(v*255):02x}' for v in item['color'])
    write(f'assets/placeholder/icons/{ident}.svg',f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128"><rect x="30" y="12" width="68" height="104" rx="{18 if kind in ("can","bottle") else 3}" fill="{rgb}"/><path d="M34 47h60v44H34z" fill="#d1c99e"/><path d="M43 57h42M43 66h42M43 75h30" stroke="#304236" stroke-width="4"/></svg>')
    visual_path=item.get('scene_override',f'scenes/props/items/{ident}.tscn')
    extras=ext('Resource',f'data/categories/{item["category"]}.tres','cat')+ext('PackedScene',visual_path,'scene')+ext('Texture2D',f'assets/placeholder/icons/{ident}.svg','icon')
    extras+='[sub_resource type="BoxShape3D" id="shape"]\nsize='+vec(item['size'])+'\n'
    props=f'id=&"{ident}"\ndisplay_name_key=&"{key}"\ncategory=ExtResource("cat")\nsubcategory=&"{kind}"\nscene=ExtResource("scene")\ncollision_shape=SubResource("shape")\nslot_footprint={vec([x,y,z+0.006])}\nmax_stack=8\nicon=ExtResource("icon")\nmaterial_sound={item["sound"]}\nweight_feel=0.3\n'
    write(f'data/items/{ident}.tres',resource('ItemDef','scripts/data/item_def.gd',props,extras))
cat_ext=''.join(ext('Resource',f'data/categories/{c["id"]}.tres','c'+str(i)) for i,c in enumerate(DATA['categories']))
item_ext=''.join(ext('Resource',f'data/items/{v["id"]}.tres','i'+str(i)) for i,v in enumerate(DATA['items']))
script_ext=ext('Script','scripts/data/category_def.gd','category_type')+ext('Script','scripts/data/item_def.gd','item_type')
props='categories=Array[ExtResource("category_type")](['+', '.join(f'ExtResource("c{i}")' for i in range(len(DATA['categories'])))+'])\n'
props+='items=Array[ExtResource("item_type")](['+', '.join(f'ExtResource("i{i}")' for i in range(len(DATA['items'])))+'])\n'
write('data/catalog.tres',resource('ContentCatalog','scripts/data/content_catalog.gd',props,cat_ext+item_ext+script_ext))
write('assets/placeholder/shelf_material.tres','[gd_resource type="StandardMaterial3D" format=3]\n[resource]\nalbedo_color=Color(0.25,0.34,0.28,1)\nmetallic=0.35\nroughness=0.75\n')
for section in DATA['sections']:
    extras=ext('Resource',f'data/categories/{section["category"]}.tres','category')+ext('Material','assets/placeholder/shelf_material.tres','frame')
    props=f'id=&"{section["id"]}"\naccepted_category=ExtResource("category")\ngrid_size=Vector3i({",".join(map(str,section["grid"]))})\ncell_size={vec(section["cell"])}\nfill_pattern={section["pattern"]}\nframe_material=ExtResource("frame")\n'
    write(f'data/shelves/{section["id"]}.tres',resource('ShelfSectionDef','scripts/data/shelf_section_def.gd',props,extras))
# Spawns are stable and authored offline, not randomized at runtime.
extra=item_ext+ext('Script','scripts/data/item_spawn_def.gd','spawn_type')+ext('Script','scripts/data/shelf_section_def.gd','section_type')
extra+=''.join(ext('Resource',f'data/shelves/{s["id"]}.tres','s'+str(i)) for i,s in enumerate(DATA['sections']))
spawns=[]; origin=DATA['room']['scatter_origin']; spacing=DATA['room']['scatter_spacing']; columns=DATA['room']['scatter_columns']
for n in range(len(DATA['items'])*DATA['copies_per_type']):
    item_index=n%len(DATA['items']); item=DATA['items'][item_index]
    pos=[origin[0]+(n%columns)*spacing[0],origin[1]+item['size'][1]/2,origin[2]+(n//columns)*spacing[1]]
    extra+=f'[sub_resource type="Resource" id="spawn{n}"]\nscript=ExtResource("spawn_type")\ninstance_id={n}\nitem=ExtResource("i{item_index}")\ntransform=Transform3D(1,0,0,0,1,0,0,0,1,{pos[0]},{pos[1]},{pos[2]})\n'
    spawns.append(f'SubResource("spawn{n}")')
props='id=&"training"\nname_key=&"ROOM_TRAINING"\nspawns=Array[ExtResource("spawn_type")](['+', '.join(spawns)+'])\nsections=Array[ExtResource("section_type")](['+', '.join(f'ExtResource("s{i}")' for i in range(len(DATA['sections'])))+'])\n'
write('data/rooms/training.tres',resource('RoomDef','scripts/data/room_def.gd',props,extra))
# Generated tones: deterministic, original audio, four variants per material/action.
audio=DATA['audio']; sound_ext=''; banks=[]
for material,frequency in enumerate(audio['material_frequencies']):
    streams={}
    for action in ['pickup','place']:
        names=[]
        for variant in range(audio['variants']):
            rel=f'assets/audio/sfx/{material}_{action}_{variant}.wav'; p=ROOT/rel;p.parent.mkdir(parents=True,exist_ok=True)
            samples=[]; freq=frequency*(1+variant*.06)*(0.8 if action=='place' else 1)
            for sample in range(int(audio['sample_rate']*audio['duration'])):
                t=sample/audio['sample_rate']; envelope=math.sin(min(1,t/.006)*math.pi/2)*math.exp(-t*35)
                signal=math.sin(t*freq*2*math.pi)+.25*math.sin(t*freq*3.1*math.pi)
                samples.append(struct.pack('<h',int(5000*signal*envelope)))
            with wave.open(str(p),'wb') as w: w.setparams((1,2,audio['sample_rate'],0,'NONE','not compressed'));w.writeframes(b''.join(samples))
            name=f'a{material}{action}{variant}';sound_ext+=ext('AudioStream',rel,name);names.append(f'ExtResource("{name}")')
        streams[action]=names
    banks.append(f'[sub_resource type="Resource" id="bank{material}"]\nscript=ExtResource("bank_type")\nmaterial_sound={material}\npickup=Array[AudioStream]([{", ".join(streams["pickup"])}])\nplace=Array[AudioStream]([{", ".join(streams["place"])}])\n')
extra=ext('Script','scripts/data/material_sound_bank.gd','bank_type')+sound_ext+''.join(banks)
props='banks=Array[ExtResource("bank_type")](['+', '.join(f'SubResource("bank{i}")' for i in range(len(banks)))+'])\nrejection=ExtResource("a5place0")\ncompletion=ExtResource("a1pickup3")\n'
write('data/tuning/audio_palette.tres',resource('AudioPalette','scripts/data/audio_palette.gd',props,extra))
p=ROOT/'data/localization/strings.csv';rows=list(csv.reader(io.StringIO(p.read_text())));seen={r[0] for r in rows}
rows=[([r[0],*translations[r[0]]] if r[0] in translations else r) for r in rows]
for k,v in translations.items():
    if k not in seen: rows.append([k,*v])
with p.open('w',newline='') as f:csv.writer(f, lineterminator='\n').writerows(rows)
print(f'Generated {len(DATA["items"])} types, {len(spawns)} instances, {len(DATA["sections"])} sections and {len(banks)*8} original tones.')
