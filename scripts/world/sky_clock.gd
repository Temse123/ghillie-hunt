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
# Snow instead of rain, and a lower, colder light.
var winter:=false
var flakes:=GPUParticles3D.new()
var post:=ShaderMaterial.new()
# Cloud cover, direct light, sky light and shadow depth for clear, mist and rain.
const COVER=[.30,.62,1.]
const DIRECT=[2.50,1.72,.72]
const DIFFUSE=[.46,.56,.70]
const SHADOW=[1.,.80,.45]
# Haze close by, and what stands in for it where the graphics setting leaves it out.
const AIR=[.0004,.0014,.0012]

func _ready()->void:
	var world:=WorldEnvironment.new()
	world.environment=env;add_child(world)
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.process_mode=Sky.PROCESS_MODE_REALTIME
	sky.shader=preload("res://shaders/sky.gdshader")
	env.sky.sky_material=sky
	var heaps:=FastNoiseLite.new()
	heaps.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH;heaps.seed=41
	heaps.frequency=.0068;heaps.fractal_octaves=5;heaps.fractal_gain=.52
	heaps.domain_warp_enabled=true;heaps.domain_warp_amplitude=26.;heaps.domain_warp_frequency=.011
	var billow:=NoiseTexture2D.new()
	billow.width=512;billow.height=512;billow.seamless=true;billow.generate_mipmaps=true
	billow.noise=heaps
	sky.set_shader_parameter("billow",billow)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled=true
	env.fog_sky_affect=.14
	# Room above plain white, so that bright grass, snow and cloud keep their colour.
	env.tonemap_white=2.1
	add_child(sun);add_child(moon)
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_normal_bias=.91
	sun.shadow_bias=.033
	sun.shadow_blur=1.47
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_split_1=.24
	sun.light_angular_distance=.48
	sun.light_volumetric_fog_energy=.16
	env.ambient_light_sky_contribution=.38
	env.ssao_light_affect=.18
	env.ssil_intensity=1.38
	env.ssil_radius=3.15
	env.fog_sun_scatter=.10
	env.fog_aerial_perspective=.12
	env.fog_height=-1.
	env.fog_height_density=.021
	env.volumetric_fog_length=80.
	env.volumetric_fog_detail_spread=2.3
	env.volumetric_fog_ambient_inject=.12
	env.volumetric_fog_anisotropy=.25
	env.volumetric_fog_sky_affect=.33
	env.volumetric_fog_temporal_reprojection_amount=.78
	env.glow_intensity=.05
	env.glow_hdr_luminance_cap=2.6
	env.glow_bloom=0.
	env.glow_hdr_threshold=2.0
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
	snowfall()
	var layer:=CanvasLayer.new()
	layer.layer=-1
	add_child(layer)
	var overlay:=ColorRect.new()
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post.shader=preload("res://shaders/post.gdshader")
	overlay.material=post

# The same number of flakes at every preset, so nobody sees further than others.
func snowfall()->void:
	var drift:=ParticleProcessMaterial.new()
	drift.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents=Vector3(12.,5.5,12.)
	drift.direction=Vector3(.22,-1.,.12);drift.spread=16.
	drift.initial_velocity_min=.8;drift.initial_velocity_max=1.7
	drift.gravity=Vector3(.05,-.02,.03)
	drift.scale_min=.5;drift.scale_max=1.5
	var flake:=QuadMesh.new();flake.size=Vector2(.03,.03)
	var mat:=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES;mat.billboard_keep_scale=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.albedo_color=Color(.86,.90,.96,.80);mat.metallic_specular=0.
	var dot:=GradientTexture2D.new();dot.width=32;dot.height=32
	dot.fill=GradientTexture2D.FILL_RADIAL;dot.fill_from=Vector2(.5,.5);dot.fill_to=Vector2(1.,.5)
	var soft:=Gradient.new()
	soft.colors=PackedColorArray([Color.WHITE,Color.WHITE,Color(1,1,1,0)]);soft.offsets=PackedFloat32Array([0.,.4,1.])
	dot.gradient=soft;mat.albedo_texture=dot
	flake.material=mat
	flakes.process_material=drift;flakes.draw_pass_1=flake
	flakes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flakes.amount=9000;flakes.lifetime=8.;flakes.preprocess=8.;flakes.emitting=false
	flakes.visibility_aabb=AABB(Vector3(-30,-26,-30),Vector3(60,44,60))
	add_child(flakes)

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
	sky.set_shader_parameter("cover",minf(1.,COVER[w]+(.16 if winter else 0.)))
	sun.shadow_opacity=SHADOW[w]
	flakes.emitting=winter;flakes.visible=winter
	flakes.amount_ratio=1. if w==2 else .16
	sky.set_shader_parameter("clouds",float(v.cloud))
	post.set_shader_parameter("edge",v.vignette)
	post.set_shader_parameter("grain",v.grain)
	post.set_shader_parameter("shift",v.aberration)
	rain.amount=[320,640,1040,1510][v.rain]
	rain.emitting=w==2 and !winter
	env.volumetric_fog_enabled=haze
	env.volumetric_fog_density=AIR[w]
	pollen.amount_ratio=[0.,.28,.73,1.][v.surface]
	last_hour=-8

func update(hour:float,pos:Vector3)->void:
	env.volumetric_fog_density=AIR[weather]
	if weather==2:rain.position=pos+Vector3.UP*9
	pollen.position=pos
	if winter:flakes.position=pos+Vector3.UP*5.
	if absf(hour-last_hour)<.00035:return
	last_hour=hour
	var angle:float=(hour-6)*PI/12
	var dir:=Vector3(-cos(angle),sin(angle),-.41).normalized()
	daylight=smoothstep(-.12,.28,dir.y)
	var dusk:=1-smoothstep(.025,.47,absf(dir.y))
	sky.set_shader_parameter("sunlight",dir)
	sun.look_at(-dir,Vector3.UP);moon.look_at(dir,Vector3.UP)
	# Low light travels through more air: weaker, and redder toward the horizon.
	var amber:=1.-smoothstep(.04,.72,absf(dir.y))
	sun.light_color=Color("fff0da").lerp(Color("ffa25e"),amber)
	if winter:sun.light_color=sun.light_color.lerp(Color("f0efec"),.50-.35*amber)
	if weather==2:sun.light_color=sun.light_color.lerp(Color("dfe6ec"),.8)
	pollen.emitting=daylight>.3 and weather==0 and !winter
	sun.light_energy=daylight*DIRECT[weather]*(.60 if winter else 1.)
	var dark:=1.-daylight
	moon.light_energy=dark*(.27 if winter else .58)*[1.,.7,.35][weather]
	moon.shadow_enabled=sun.shadow_enabled and daylight<.16
	moon.shadow_opacity=SHADOW[weather]
	post.set_shader_parameter("dark",smoothstep(.72,1.,dark))
	# Somebody lights the lamps as the light goes.
	var lit:=smoothstep(.50,.80,dark)
	for lamp in get_tree().get_nodes_in_group("lantern"):
		lamp.light_energy=3.4*lit;lamp.visible=lit>0.
		lamp.get_meta("flame").emission_energy_multiplier=2.4*lit
	env.ambient_light_color=Color("7d8ea8").lerp(Color("b6c1cb"),daylight)
	env.ambient_light_energy=lerpf(.37 if winter else .44,DIFFUSE[weather],daylight)*(.80 if winter else 1.)+dusk*lerpf(.36*smoothstep(-.52,-.05,dir.y),.26,daylight)
	# Haze takes the cool colour of the sky, and glows only toward a low sun.
	env.fog_light_color=Color("48566a").lerp(Color("9fb0bf"),daylight).lerp(Color("a89f9f"),dusk*.35*daylight)
	if weather==2:env.fog_light_color=Color("454f5c").lerp(Color("a9b1b7"),daylight)
	env.fog_light_energy=lerpf(.20,[.62,.56,.56][weather],daylight)
	# Under closed cloud the evening comes early.
	if weather==2:
		var early:=1.-.42*(1.-smoothstep(.0,.36,absf(dir.y)))*daylight
		env.ambient_light_energy*=early;env.fog_light_energy*=early
	env.fog_sun_scatter=(.002+.012*dusk*daylight)*[1.,.6,.1][weather]
	env.fog_density=.00042+dark*(.0017 if winter else .0009)+[0.,.0055,.0040][weather]+dusk*.00012+(0. if haze else AIR[weather]*.6)
	# Cold air drains into the dips and lies over the water until the sun is up.
	var dawn:=smoothstep(4.2,5.6,hour)*(1.-smoothstep(6.9,8.6,hour))
	env.fog_height=lerpf(-1.,-.1,dawn)
	env.fog_height_density=[.006,.021,.021][weather]+[.022,.10,.03][weather]*dawn+.010*dark
