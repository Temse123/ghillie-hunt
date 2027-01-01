class_name Impacts
extends Node3D
# Earth, splinters, snow and spray thrown up by bullets, muzzles, boots and falls.
# Everything follows from events and motion that every machine already has, and
# each burst draws its numbers from the bullet or step that caused it, so all
# players see the same thing at every preset. Two fixed pools hold it all. A bit
# is written once and the graphics card works out its flight, so a quiet field
# costs nothing.
# Walking, crouching and crawling raise nothing on dry ground. Only a sprint, a
# landing or wading in water shows, and those are heard further than they are seen.
const PUFFS=320
const CHIPS=960
const REACH=170.
enum {CLOD,SPLINTER,LEAF,BLADE,DROP,SPARK}
const EARTH=[Color("5a4833"),Color("6f5c42"),Color("3d3125")]
const DUST=Color("8d7c62")
const STONE=[Color("77746b"),Color("8f8b80"),Color("57554e")]
const WOOD=[Color("b08a5a"),Color("8e6a44"),Color("5a4430")]
const GREEN=[Color("56662f"),Color("707a3c"),Color("8a8450")]
const FOLIAGE=[Color("4b5e2a"),Color("66702f"),Color("7d6a35")]
const POWDER=Color("bcc3cc")
const WATER=Color("8f9b9d")
var field
var session
var clouds:=MultiMesh.new()
var bits:=MultiMesh.new()
var haze:=ShaderMaterial.new()
var solid:=ShaderMaterial.new()
var views:Array[MultiMeshInstance3D]=[]
var next_puff:=0
var next_chip:=0
var clock:=0.
var busy:=[0.,0.]
var lines:={}
var gaits:={}
var rng:=RandomNumberGenerator.new()
var ray:=PhysicsRayQueryParameters3D.new()
# What the last bullet struck, for the tests.
var struck:=""

func setup(world,match_session)->void:
	field=world;session=match_session
	ray.collision_mask=1
	var noise:=FastNoiseLite.new()
	noise.seed=19;noise.frequency=.021;noise.fractal_octaves=4
	var billow:=NoiseTexture2D.new()
	billow.width=256;billow.height=256;billow.seamless=true;billow.generate_mipmaps=true;billow.noise=noise
	haze.shader=preload("res://shaders/puff.gdshader")
	haze.set_shader_parameter("billow",billow)
	solid.shader=preload("res://shaders/chip.gdshader")
	for pair in [[clouds,PUFFS,haze],[bits,CHIPS,solid]]:
		var pool:MultiMesh=pair[0]
		var quad:=QuadMesh.new();quad.size=Vector2.ONE;quad.material=pair[2]
		pool.transform_format=MultiMesh.TRANSFORM_3D
		pool.use_colors=true;pool.use_custom_data=true
		pool.mesh=quad;pool.instance_count=pair[1]
		var node:=MultiMeshInstance3D.new()
		node.multimesh=pool
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		node.custom_aabb=AABB(Vector3(-600,-80,-600),Vector3(1200,240,1200))
		node.hide()
		add_child(node);views.append(node)
	clear()

func clear()->void:
	for pool in [clouds,bits]:
		for i in pool.instance_count:pool.set_instance_transform(i,Transform3D(Vector3.ZERO,Vector3.ZERO,Vector3(-99.,.01,1.),Vector3.ZERO))
	busy=[0.,0.];lines.clear();gaits.clear()
	for v in views:v.hide()

func rainy()->bool:return int(session.rules.get("weather",0))==2 and !field.winter
func snowy(at:Vector3)->bool:return field.winter and field.sheltered(at.x,at.z)<.55 and !field.near_hut(Vector2(at.x,at.z),3.4)

# `weight` is the speed a thing falls at in still air, `share` how far wind takes it.
func puff(at:Vector3,speed:Vector3,color:Color,from:float,to:float,life:float,drag:float=3.4,weight:float=.25,kind:float=0.,wind:Vector3=Wind.now)->void:
	var settle:=wind*.62+Vector3.DOWN*weight
	clouds.set_instance_transform(next_puff,Transform3D(speed,settle,Vector3(clock,life,drag),at))
	clouds.set_instance_color(next_puff,color.srgb_to_linear())
	clouds.set_instance_custom_data(next_puff,Color(from,to,rng.randf(),kind))
	next_puff=(next_puff+1)%PUFFS
	busy[0]=maxf(busy[0],clock+life)

func chip(kind:int,at:Vector3,speed:Vector3,color:Color,size:float,life:float)->void:
	# Heavy lumps hardly slow down, leaves and grass float.
	var drag:float=[1.1,1.5,3.4,3.0,1.0,2.2][kind]
	var fall:float=[8.9,6.5,1.5,1.9,9.4,4.][kind]
	var share:float=[.05,.12,.85,.75,.10,.05][kind]
	bits.set_instance_transform(next_chip,Transform3D(speed,Wind.now*share+Vector3.DOWN*fall,Vector3(clock,life,drag),at))
	bits.set_instance_color(next_chip,color.srgb_to_linear())
	var low:float=field.floor_at(at.x+speed.x*.3,at.z+speed.z*.3)-at.y
	bits.set_instance_custom_data(next_chip,Color(size,clampf(low,-60.,0.),rng.randf(),kind))
	next_chip=(next_chip+1)%CHIPS
	busy[1]=maxf(busy[1],clock+life)

func pick(list:Array)->Color:return list[rng.randi()%list.size()]
func ball()->Vector3:return Vector3(rng.randfn(),rng.randfn(),rng.randfn())*.5
# A direction within `wide` of the surface normal.
func away(normal:Vector3,wide:float)->Vector3:return (normal+ball()*wide).normalized()

func note_shot(a:Array)->void:
	lines[a[4]]=a[3]
	while lines.size()>48:lines.erase(lines.keys()[0])

# What a bullet that stopped here ran into.
func surface(at:Vector3,normal:Vector3,victim:int=0)->String:
	if victim:return "cloth"
	var bank:Vector2=field.shore(at.x,at.z)
	if bank.x<0. and at.y<bank.y-.03:return "water"
	ray.from=at+normal*.25;ray.to=at-normal*.25
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	if !hit.is_empty():
		if hit.collider.has_meta("plate"):return "metal"
		var shape:Shape3D=null
		var id:int=hit.collider.shape_find_owner(hit.shape)
		if hit.collider.shape_owner_get_shape_count(id):shape=hit.collider.shape_owner_get_shape(id,0)
		if shape is CylinderShape3D:return "straw" if shape.radius>.7 else "tree"
		if shape is SphereShape3D or shape is ConcavePolygonShape3D:return "rock"
		if shape is BoxShape3D and is_equal_approx(shape.size.x,.94):return "rock"
		if shape is BoxShape3D or shape is ConvexPolygonShape3D:return "wood"
	if snowy(at):return "snow"
	if field.trail(at.x,at.z)<1.45 or field.near_hut(Vector2(at.x,at.z),4.2):return "mud" if rainy() else "dirt"
	return "grass"

func bullet(a:Array)->void:
	rng.seed=hash(a[4])
	var at:Vector3=a[0]
	var normal:Vector3=a[1]
	if !at.is_finite() or !normal.is_finite() or normal.length()<.1:return
	normal=normal.normalized()
	var line:Vector3=lines.get(a[4],-normal)
	lines.erase(a[4])
	struck=surface(at,normal,a[3])
	# Bits leave along the face, thrown back toward where the shot came from.
	var out:=(normal*1.2+line.bounce(normal).normalized()*.55).normalized()
	match struck:
		"water":
			var level:float=field.shore(at.x,at.z).y
			if line.y<-.02:at-=line*clampf((level-at.y)/-line.y,0.,12.)
			splash(Vector3(at.x,level,at.z),1.)
		"grass","dirt","mud","snow":ground_burst(at,out,struck)
		"rock":
			for i in 8:puff(at+normal*.04,away(out,.7)*rng.randf_range(.7,3.6),Color(pick(STONE).lightened(.18),.42),.05,rng.randf_range(.30,.62),rng.randf_range(.7,1.5))
			for i in 16:chip(CLOD,at+normal*.03,away(out,.9)*rng.randf_range(2.,8.),pick(STONE),rng.randf_range(.008,.030),rng.randf_range(1.2,2.6))
			for i in 3:chip(SPARK,at+normal*.02,away(out,.8)*rng.randf_range(5.,11.),Color.WHITE,.009,rng.randf_range(.08,.20))
		"tree","wood":
			for i in 5:puff(at+normal*.03,away(out,.6)*rng.randf_range(.5,2.6),Color(pick(WOOD),.34),.04,rng.randf_range(.20,.42),rng.randf_range(.6,1.2))
			for i in 18:chip(SPLINTER,at+normal*.03,away(out,.75)*rng.randf_range(1.6,6.5),pick(WOOD),rng.randf_range(.018,.075),rng.randf_range(1.4,3.))
			if struck=="tree":shake(at)
		"straw":
			for i in 6:puff(at+normal*.05,away(out,.7)*rng.randf_range(.5,2.),Color(Color("b39a5f"),.36),.06,.4,rng.randf_range(.7,1.3))
			for i in 16:chip(BLADE,at+normal*.04,away(out,.9)*rng.randf_range(1.,4.),Color("c0a25a").darkened(rng.randf()*.3),rng.randf_range(.05,.13),rng.randf_range(1.8,3.4))
		"metal":
			for i in 3:puff(at+normal*.02,away(out,.6)*rng.randf_range(.4,1.6),Color(Color("9a9a96"),.30),.03,.20,.5)
			for i in 12:chip(SPARK,at+normal*.02,away(normal,1.3)*rng.randf_range(4.,13.),Color.WHITE,.010,rng.randf_range(.10,.32))
		"cloth":
			# Dust and loose fibre from the suit, nothing more.
			for i in 5:puff(at+normal*.04,away(out,.8)*rng.randf_range(.3,1.4),Color(DUST,.30),.05,.34,rng.randf_range(.5,.9))
			for i in 7:chip(BLADE,at+normal*.05,away(out,1.)*rng.randf_range(.6,2.4),pick(FOLIAGE),rng.randf_range(.03,.08),rng.randf_range(1.2,2.2))

func ground_burst(at:Vector3,out:Vector3,kind:String,power:float=1.)->void:
	var up:=(out+Vector3.UP*.9).normalized()
	match kind:
		"snow":
			for i in roundi(13*power):puff(at+Vector3.UP*.04,away(up,.55)*rng.randf_range(.8,5.2)*power,Color(POWDER,.36),.08,rng.randf_range(.40,.95),rng.randf_range(.8,1.9),3.6,.55,1.)
			for i in roundi(26*power):chip(CLOD,at+Vector3.UP*.03,away(up,.7)*rng.randf_range(1.5,6.4)*power,POWDER.darkened(rng.randf()*.12),rng.randf_range(.010,.040),rng.randf_range(1.,2.2))
		"mud":
			for i in roundi(4*power):puff(at+Vector3.UP*.04,away(up,.5)*rng.randf_range(.8,3.),Color(pick(EARTH),.45),.05,.34,rng.randf_range(.35,.7),3.4,1.2,1.)
			for i in roundi(30*power):chip(CLOD,at+Vector3.UP*.03,away(up,.65)*rng.randf_range(1.6,6.6)*power,pick(EARTH).darkened(.3),rng.randf_range(.010,.042),rng.randf_range(1.2,2.6))
		_:
			var soft:=.62 if kind=="grass" else 1.
			if rainy():soft*=.35
			for i in roundi(11*power):puff(at+Vector3.UP*.04,away(up,.5)*rng.randf_range(.8,4.8)*power,Color(DUST.lerp(pick(EARTH),.35),.50*soft),.07,rng.randf_range(.45,1.05),rng.randf_range(.9,2.1))
			for i in roundi(24*power):chip(CLOD,at+Vector3.UP*.03,away(up,.65)*rng.randf_range(1.8,7.2)*power,pick(EARTH),rng.randf_range(.009,.038),rng.randf_range(1.3,2.8))
			if kind=="grass":
				for i in roundi(13*power):chip(BLADE,at+Vector3.UP*rng.randf_range(.05,.35),away(up,.9)*rng.randf_range(1.,4.4),pick(GREEN),rng.randf_range(.05,.15),rng.randf_range(1.8,3.6))

# A tree that is struck lets go of a few leaves, or of the snow on its boughs.
func shake(at:Vector3)->void:
	for i in 9:
		var spot:=at+Vector3(rng.randf_range(-1.7,1.7),rng.randf_range(2.2,4.6),rng.randf_range(-1.7,1.7))
		if field.winter:
			puff(spot,Vector3(0,-.4,0),Color(POWDER,.34),.12,rng.randf_range(.4,.8),rng.randf_range(1.2,2.2),2.,1.5,1.)
		else:chip(LEAF,spot,ball()*.8,pick(FOLIAGE),rng.randf_range(.045,.085),rng.randf_range(3.4,5.6))

func splash(at:Vector3,power:float)->void:
	for i in roundi(6*power)+1:puff(at,away(Vector3.UP,.30)*rng.randf_range(1.2,4.6)*power,Color(WATER,.26),.06,rng.randf_range(.25,.55)*(.5+.5*power),rng.randf_range(.4,.85),3.,2.2,1.)
	for i in roundi(30*power):
		var speed:=away(Vector3.UP,.42)*rng.randf_range(1.8,6.8)*(.35+.65*power)
		chip(DROP,at+Vector3.UP*.02,speed,WATER,rng.randf_range(.006,.016),clampf(speed.y*.23,.2,1.5))

# The blast of a muzzle close to the ground. A wet field raises no dust, and a
# muzzle held higher than 0.8 m raises nothing, as before.
func muzzle(a:Array)->void:
	var from:Vector3=a[2]
	var line:Vector3=a[3]
	var low:float=from.y-field.floor_at(from.x,from.z)
	if low>.8 or low<-.5 or field.water_distance(from.x,from.z)<.8 or rainy():return
	rng.seed=hash(a[4])+7
	var gust:Vector3=a[5] if a.size()>5 else Vector3.ZERO
	var snow:=snowy(from)
	# A suppressor lets less gas out at the ground, a brake blows it to the sides.
	var gas:float=preload("res://resources/kit.gd").rifle(a[1],a[6] if a.size()>6 else 0).dust
	var share:=(1.-smoothstep(.45,.8,low))*minf(1.5,gas)
	var tone:=Color(POWDER,.40) if snow else Color(DUST,.60)
	tone.a*=.55+.45*share
	var side:=line.cross(Vector3.UP).normalized()
	for i in clampi(roundi(20*gas),6,34):
		# It leaves in a fan along the ground, wider and slower to both sides.
		var fan:=rng.randf_range(-1.,1.)
		var ahead:=rng.randf_range(.7,2.6)
		var at:=from+line*ahead+side*fan*ahead*.45
		at.y=field.floor_at(at.x,at.z)+.05
		var push:Vector3=(line*(1.-.6*absf(fan))+side*fan*.9)*rng.randf_range(1.2,4.2)+Vector3.UP*rng.randf_range(.5,2.3)
		puff(at,push,tone,.16,rng.randf_range(.75,1.45)*(1.15 if snow else 1.),rng.randf_range(1.,2.),3.2,.30,float(snow),gust)
	for i in roundi(22*share):
		var at:=from+line*rng.randf_range(.8,2.2)+side*rng.randf_range(-.5,.5)
		at.y=field.floor_at(at.x,at.z)+.04
		var push:=(line+Vector3.UP*.5+ball()*.6)*rng.randf_range(1.2,4.)
		if snow:chip(CLOD,at,push,POWDER,rng.randf_range(.008,.026),rng.randf_range(.8,1.7))
		elif i%2:chip(BLADE,at,push,pick(GREEN),rng.randf_range(.04,.12),rng.randf_range(1.4,2.8))
		else:chip(CLOD,at,push,pick(EARTH),rng.randf_range(.006,.020),rng.randf_range(.8,1.7))

# A thrown stone.
func pebble(at:Vector3)->void:
	if !at.is_finite():return
	rng.seed=hash(at.snapped(Vector3.ONE*.05))
	var bank:Vector2=field.shore(at.x,at.z)
	if bank.x<0. and at.y<bank.y+.05:splash(Vector3(at.x,bank.y,at.z),.45)
	else:ground_burst(at,Vector3.UP,surface(at,Vector3.UP) if snowy(at) or rainy() else "dirt",.22)

func step(p,at:Vector3,way:Vector3,kind:String,foot:float)->void:
	var side:=way.cross(Vector3.UP)*.11*foot
	var spot:=at+side+Vector3.UP*.03
	match kind:
		"water":
			var level:float=field.shore(at.x,at.z).y
			splash(Vector3(spot.x,maxf(level,at.y),spot.z),.34 if p.running else .13)
		"snow":
			for i in 2:puff(spot,way*rng.randf_range(.2,1.1)+Vector3.UP*rng.randf_range(.3,.9),Color(POWDER,.22),.06,.30,rng.randf_range(.5,.9),3.6,.6,1.)
			for i in 5:chip(CLOD,spot,(Vector3.UP*1.2-way*.6+ball()*.7)*rng.randf_range(.7,1.6),POWDER,rng.randf_range(.008,.024),.7)
		"mud":
			for i in 6:chip(CLOD,spot,(Vector3.UP*1.2-way*.7+ball()*.7)*rng.randf_range(.8,1.8),pick(EARTH).darkened(.3),rng.randf_range(.007,.020),.8)
		"dirt":
			for i in 2:puff(spot,-way*rng.randf_range(.1,.7)+Vector3.UP*rng.randf_range(.2,.6),Color(DUST,.24),.07,rng.randf_range(.28,.46),rng.randf_range(.6,1.1),3.4,.12)
			for i in 3:chip(CLOD,spot,(Vector3.UP-way*.8+ball()*.6)*rng.randf_range(.7,1.6),pick(EARTH),rng.randf_range(.006,.014),.7)
		"grass":
			for i in 2:chip(BLADE,spot+Vector3.UP*.1,(Vector3.UP-way*.4+ball()*.7)*rng.randf_range(.6,1.5),pick(GREEN),rng.randf_range(.04,.08),1.1)

func thud(at:Vector3,kind:String,force:float)->void:
	var hard:=clampf((force-2.5)/6.,.15,1.)
	if kind=="water":
		splash(Vector3(at.x,maxf(field.shore(at.x,at.z).y,at.y),at.z),.3+.6*hard);return
	if kind in ["rock","wood"]:return
	for i in roundi(4+8*hard):
		var round:=Vector2.from_angle(i*2.4+rng.randf())
		var push:=Vector3(round.x,.32,round.y)*rng.randf_range(.8,2.1)*(.5+hard*.6)
		var spot:=at+Vector3(round.x,.12,round.y)*.22
		match kind:
			"snow":puff(spot,push,Color(POWDER,.30),.08,.35+.35*hard,rng.randf_range(.6,1.2),3.6,.5,1.)
			"mud":pass
			_:if !rainy():puff(spot,push,Color(DUST,.34 if kind=="dirt" else .16),.08,.35+.35*hard,rng.randf_range(.7,1.3),3.6,.15)
		if kind=="grass":chip(BLADE,spot,push+Vector3.UP,pick(GREEN),rng.randf_range(.04,.09),1.5)
		else:chip(CLOD,spot,push+Vector3.UP*1.1,POWDER if kind=="snow" else pick(EARTH),rng.randf_range(.008,.022),.9)

func _process(dt:float)->void:
	clock+=dt
	for i in 2:
		views[i].visible=clock<busy[i]
	if views[0].visible:haze.set_shader_parameter("now",clock)
	if views[1].visible:solid.set_shader_parameter("now",clock)
	if clock>1800. and !views[0].visible and !views[1].visible:clock=0.;busy=[0.,0.]
	if !session or !session.players or session.stage!="field":return
	var cam:=get_viewport().get_camera_3d()
	for id in gaits.keys():
		if !session.players.has(id):gaits.erase(id)
	for p in session.players.values():
		var g:Dictionary=gaits.get_or_add(p.pid,{"way":0.,"foot":1.,"life":-1,"landed":0,"drop":0.,"steps":0})
		if g.life!=p.life or !p.alive():
			g.life=p.life;g.way=0.;g.landed=p.landed;g.drop=0.;continue
		var here:Vector3=p.visual
		if !cam or cam.global_position.distance_to(here)>REACH:
			g.landed=p.landed;continue
		if p.air:g.drop=maxf(g.drop,-p.velocity.y)
		if p.landed!=g.landed:
			g.landed=p.landed
			var force:=maxf(p.landing,g.drop)
			g.drop=0.
			if force>2.5:
				rng.seed=hash([p.pid,p.life,p.landed])
				thud(here,p.underfoot(session.rules),force)
		if p.air:continue
		g.drop=0.
		var speed:=Vector2(p.velocity.x,p.velocity.z).length()
		var upright:bool=p.posture<.5
		# Nothing for a careful hunter. Wading always shows on the water.
		if speed<1.2 or p.posture>1.4:g.way=0.;continue
		var kind:String=p.underfoot(session.rules)
		if kind in ["rock","wood"] or kind!="water" and !(upright and (p.running and speed>3.8 or p.sliding>0.)):g.way=0.;continue
		g.way+=speed*dt
		var stride:=.4 if p.sliding>0. else 1.25 if p.running else .82
		if g.way<stride:continue
		g.way=fmod(g.way,stride);g.foot=-g.foot;g.steps+=1
		rng.seed=hash([p.pid,p.life,g.steps])
		step(p,here,Vector3(p.velocity.x,0.,p.velocity.z).normalized(),kind,g.foot)
