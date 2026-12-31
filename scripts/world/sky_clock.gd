class_name SkyClock
extends Node3D
var env:=Environment.new()
var sun:=DirectionalLight3D.new()
var moon:=DirectionalLight3D.new()
var sky:=ShaderMaterial.new()
var rain:=GPUParticles3D.new()
var pollen:=GPUParticles3D.new()
var weather:int=0
var daylight:float=1
var haze:bool=false
# Clearer air for the long views on open farmland. The same for everyone.
var thin:=1.
var last_hour:float=-8
var post:=ShaderMaterial.new()

func _ready()->void:
	var world:=WorldEnvironment.new()
	world.environment=env;add_child(world)
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.process_mode=Sky.PROCESS_MODE_REALTIME
	sky.shader=preload("res://shaders/sky.gdshader")
	env.sky.sky_material=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled=true
	env.fog_sky_affect=.23
	add_child(sun);add_child(moon)
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_normal_bias=.91
	sun.shadow_bias=.033
	sun.shadow_blur=1.47
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_split_1=.24
	sun.light_angular_distance=.48
	sun.light_volumetric_fog_energy=1.55
	env.ambient_light_sky_contribution=.38
	env.ssao_light_affect=.18
	env.ssil_intensity=1.38
	env.ssil_radius=3.15
	env.fog_sun_scatter=.10
	env.fog_aerial_perspective=.35
	env.fog_height=-1.
	env.fog_height_density=.021
	env.volumetric_fog_length=80.
	env.volumetric_fog_detail_spread=2.3
	env.volumetric_fog_ambient_inject=.10
	env.volumetric_fog_anisotropy=.62
	env.volumetric_fog_sky_affect=.33
	env.volumetric_fog_temporal_reprojection_amount=.78
	env.glow_intensity=.14
	env.glow_hdr_luminance_cap=1.84
	env.glow_bloom=0.
	env.glow_hdr_threshold=1.34
	dust_motes()
	moon.light_color=Color("95bdf1")
	moon.directional_shadow_max_distance=72
	var mist:=ParticleProcessMaterial.new()
	mist.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mist.emission_box_extents=Vector3(13,.2,13)
	mist.direction=Vector3(.13,-1,0)
	mist.spread=1
	mist.initial_velocity_min=15;mist.initial_velocity_max=20
	mist.gravity=Vector3(1,-4,0)
	rain.process_material=mist
	var streak:=BoxMesh.new()
	streak.size=Vector3(.011,.24,.011)
	var mat:=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color(.7,.79,.9,.34)
	streak.material=mat
	rain.draw_pass_1=streak;rain.emitting=false
	rain.visibility_aabb=AABB(Vector3(-22,-28,-22),Vector3(44,36,44))
	add_child(rain)
	var layer:=CanvasLayer.new()
	layer.layer=-1
	add_child(layer)
	var overlay:=ColorRect.new()
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.shader=preload("res://shaders/post.gdshader")
	overlay.material=post

func dust_motes()->void:
	var dust:=ParticleProcessMaterial.new()
	dust.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dust.emission_box_extents=Vector3(9.,3.5,9.)
	dust.direction=Vector3(.78,.18,.24)
	dust.spread=38.
	dust.initial_velocity_min=.045;dust.initial_velocity_max=.26
	dust.gravity=Vector3(.008,-.013,.003)
	dust.scale_min=.42;dust.scale_max=1.26
	var fade:=Gradient.new()
	fade.colors=PackedColorArray([Color(1,1,1,0),Color.WHITE,Color.WHITE,Color(1,1,1,0)])
	fade.offsets=PackedFloat32Array([0.,.24,.63,1.])
	var ramp:=GradientTexture1D.new()
	ramp.gradient=fade;dust.color_ramp=ramp
	var fleck:=QuadMesh.new()
	fleck.size=Vector2(.009,.011)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/pollen.gdshader")
	fleck.material=mat
	pollen.process_material=dust;pollen.draw_pass_1=fleck
	pollen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pollen.amount=240;pollen.lifetime=7.;pollen.preprocess=4.
	pollen.visibility_aabb=AABB(Vector3(-15,-8,-15),Vector3(30,16,30))
	add_child(pollen)

func settings(v:Dictionary,w:int)->void:
	haze=v.fog
	weather=w
	sky.set_shader_parameter("wet",1.0 if w==2 else 0.0)
	sky.set_shader_parameter("clouds",float(v.cloud))
	post.set_shader_parameter("edge",v.vignette)
	post.set_shader_parameter("grain",v.grain)
	post.set_shader_parameter("shift",v.aberration)
	rain.amount=[320,640,1040,1510][v.rain]
	rain.emitting=w==2
	env.volumetric_fog_enabled=haze
	env.volumetric_fog_density=.0028 if w==0 else .0062
	pollen.amount_ratio=[0.,.28,.73,1.][v.surface]
	last_hour=-8

func update(hour:float,pos:Vector3)->void:
	env.volumetric_fog_density=(.0028*lerpf(.4,1.,thin) if weather==0 else .0062)
	if weather==2:rain.position=pos+Vector3.UP*9
	pollen.position=pos
	if absf(hour-last_hour)<.00035:return
	last_hour=hour
	var angle:float=(hour-6)*PI/12
	var dir:=Vector3(-cos(angle),sin(angle),-.41).normalized()
	daylight=smoothstep(-.12,.28,dir.y)
	var dusk:=1-smoothstep(.025,.47,absf(dir.y))
	sky.set_shader_parameter("sunlight",dir)
	sun.look_at(-dir,Vector3.UP);moon.look_at(dir,Vector3.UP)
	var amber:=1.-smoothstep(.11,.78,absf(dir.y))
	sun.light_color=Color("fff1dc").lerp(Color("ffb273"),amber)
	pollen.emitting=daylight>.3 and weather==0
	sun.light_energy=daylight*(2.75 if weather!=2 else .94)
	moon.light_energy=(1-daylight)*.53
	moon.shadow_enabled=sun.shadow_enabled and daylight<.16
	env.ambient_light_color=Color("7c97c4").lerp(Color("b9c6cf"),daylight)
	env.ambient_light_energy=lerpf(.26,.44,daylight)
	env.fog_light_color=Color("586d89").lerp(Color("b4c3c8"),daylight).lerp(Color("f4b485"),dusk*.61)
	env.fog_light_energy=lerpf(.22,.62,daylight)
	env.fog_density=(.0012 if haze else .0026)*thin+(1-daylight)*.0018*thin+(.0024 if weather==2 else .0038 if weather==1 else 0.0)+dusk*.001*thin
