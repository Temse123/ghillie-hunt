class_name Tells
extends Node3D
# What a shooter gives away: sun on a scope, dust or snow under a low muzzle, and
# thrown stones. All of it follows from things every machine already knows, so it
# looks the same on every quality preset and shows nobody that is not in view.
const Stone=preload("res://scripts/combat/stone.gd")
const F=preload("res://scripts/world/forge.gd")
const REACH=320.
var game
var session
var field
var sparks:Dictionary={}
var puffs:Array=[]
var stones:=Stone.new()
var pebbles:Array=[]
var ray:=PhysicsRayQueryParameters3D.new()
static var star:Texture2D=make_star()
static var soft:GradientTexture2D=make_soft()

func setup(g)->void:
	game=g;session=g.session;field=g.field
	ray.collision_mask=1

static func make_soft()->GradientTexture2D:
	var t:=GradientTexture2D.new();var g:=Gradient.new()
	g.offsets=PackedFloat32Array([0.,.35,1.])
	g.colors=PackedColorArray([Color(1,1,1,.9),Color(1,1,1,.42),Color(1,1,1,0)])
	t.gradient=g;t.fill=GradientTexture2D.FILL_RADIAL;t.fill_from=Vector2(.5,.5);t.fill_to=Vector2(1,.5)
	t.width=64;t.height=64
	return t
# A small bright core with two faint streaks, as glass flashes in the sun.
static func make_star()->Texture2D:
	var img:=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p:=Vector2(x-31.5,y-31.5)/31.5
			var core:=exp(-p.length_squared()*26.)+.35*exp(-p.length_squared()*14.)
			var streak:=.55*(exp(-absf(p.y)*34.)*exp(-absf(p.x)*3.4)+.6*exp(-absf(p.x)*34.)*exp(-absf(p.y)*4.6))
			img.set_pixel(x,y,Color(1,1,1,clampf((core+streak)*(1.-smoothstep(.7,1.,p.length())),0.,1.)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Toward the sun at this hour. The same line the sky draws it on.
static func sun(hour:float)->Vector3:
	var a:=(hour-6.)*PI/12.
	return Vector3(-cos(a),sin(a),-.41).normalized()
# 0 to 1: how brightly a lens facing `front` flashes at an eye in direction `to_eye`.
static func glint(front:Vector3,to_eye:Vector3,to_sun:Vector3,weather:int)->float:
	if weather!=0 or to_sun.y<.03:return 0.
	return smoothstep(.5,.82,front.dot(to_sun))*smoothstep(.955,.992,front.dot(to_eye))*smoothstep(.03,.12,to_sun.y)

func exposed(q,eye:Vector3)->float:
	if !session.rules.get("glint",true) or !q.alive() or q.life<=0:return 0.
	if !q.glass and !(q.aiming and q.optic>0 and q.reload<=0):return 0.
	var lens:Vector3=q.visual+Vector3.UP*q.eye_height()
	var gap:=eye-lens
	if gap.length()>REACH or gap.length()<6.:return 0.
	var front:=-Basis.from_euler(Vector3(q.elevation,q.facing,0.)).z
	var to_sun:=sun(session.match_state.day)
	var a:=glint(front,gap.normalized(),to_sun,int(session.rules.weather))
	if a<=.01:return 0.
	# Shade over the lens, or anything solid between it and the sun or the viewer.
	if field.overhead(lens,to_sun)>.45 or blocked(lens+front*.3,lens+to_sun*240.) or blocked(lens+front*.3,eye):return 0.
	return a
func blocked(a:Vector3,b:Vector3)->bool:
	ray.from=a;ray.to=b
	return !get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func spark(pid:int)->MeshInstance3D:
	if !sparks.has(pid):
		var quad:=QuadMesh.new();quad.size=Vector2.ONE
		var m:=StandardMaterial3D.new()
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD;m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;m.billboard_keep_scale=true
		m.albedo_texture=star;m.disable_fog=true;m.disable_receive_shadows=true
		quad.material=m
		sparks[pid]=F.instance(self,quad)
		sparks[pid].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sparks[pid]

func _process(dt:float)->void:
	if !session or session.stage!="field" or !session.match_state:return
	var viewer=game.watched()
	var eye:Vector3=game.cam.global_position
	for pid in sparks.keys():
		if !session.players.has(pid):sparks[pid].queue_free();sparks.erase(pid)
	for q in session.players.values():
		var was:float=sparks[q.pid].get_meta("a",0.) if sparks.has(q.pid) else 0.
		var want:float=exposed(q,eye) if q!=viewer and !game.bullet.playing else 0.
		var a:=lerpf(was,want,1.-exp(-dt*14.))
		if a<.02:
			if sparks.has(q.pid):sparks[q.pid].hide();sparks[q.pid].set_meta("a",0.)
			continue
		var s:=spark(q.pid)
		s.set_meta("a",a)
		var lens:Vector3=q.visual+Vector3.UP*q.eye_height()
		var front:=-Basis.from_euler(Vector3(q.elevation,q.facing,0.)).z
		s.position=lens+front*.55
		var far:=eye.distance_to(s.position)
		# The hands are never still, so neither is the flash.
		var flicker:=.72+.28*sin(session.clock*11.+q.pid)*sin(session.clock*4.3)
		s.scale=Vector3.ONE*(.18+far*.025)/sqrt(maxf(1.,game.cam.power))*(.6+.4*a)
		s.mesh.material.albedo_color=Color(1.,.95,.82,clampf(a*flicker,0.,1.))
		s.show()
	for i in range(puffs.size()-1,-1,-1):
		var p:Dictionary=puffs[i]
		p.age+=dt
		if p.age>p.life:
			p.node.queue_free();puffs.remove_at(i);continue
		var t:float=p.age/p.life
		p.node.position+=(p.vel*exp(-p.age*3.2)+p.wind*.5*minf(1.,p.age*1.6))*dt
		p.node.scale=Vector3.ONE*lerpf(p.size*.35,p.size,1.-pow(1.-t,3.))
		p.node.transparency=1.-pow(1.-t,1.3)*smoothstep(0.,.05,t+.01)

func _physics_process(dt:float)->void:
	if stones.flying.is_empty():return
	stones.advance(dt,get_world_3d().direct_space_state,func(_at):pass)
	for i in range(pebbles.size()-1,-1,-1):
		var p:Dictionary=pebbles[i]
		p.node.position=p.stone.pos
		p.left-=dt
		if p.left<=0.:p.node.queue_free();pebbles.remove_at(i)

func shot(a:Array)->void:
	var from:Vector3=a[2]
	var line:Vector3=a[3]
	var floor_y:float=field.floor_at(from.x,from.z)
	var low:=from.y-floor_y
	if low>.8 or field.water_distance(from.x,from.z)<.8:return
	var snow:bool=field.winter and field.sheltered(from.x,from.z)<.55
	var wet:bool=int(session.rules.weather)==2 and !field.winter
	if wet:return
	var gust:Vector3=a[5] if a.size()>5 else Vector3.ZERO
	var tone:=Color(.97,.98,1.,.95) if snow else Color(.72,.63,.48,.8)
	var rng:=RandomNumberGenerator.new();rng.seed=a[4]
	var share:=1.-smoothstep(.45,.8,low)
	for i in 14:
		var out:=line*rng.randf_range(.9,2.3)+Vector3(rng.randf_range(-.4,.4),0.,rng.randf_range(-.4,.4))
		var at:=Vector3(from.x+out.x,0.,from.z+out.z);at.y=field.floor_at(at.x,at.z)+.06
		var quad:=QuadMesh.new();quad.size=Vector2.ONE
		var m:=StandardMaterial3D.new()
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;m.billboard_keep_scale=true
		m.albedo_texture=soft;m.albedo_color=Color(tone,tone.a*(.55+.45*share));m.roughness=1.;m.shading_mode=BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.proximity_fade_enabled=true;m.proximity_fade_distance=.5
		quad.material=m
		var node:=F.instance(self,quad,at)
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.transparency=1.
		puffs.append({"node":node,"age":-rng.randf()*.05,"life":rng.randf_range(.9,1.7),"size":rng.randf_range(.7,1.4)*(1.2 if snow else 1.),"vel":line*rng.randf_range(.6,2.2)+Vector3(rng.randf_range(-.7,.7),rng.randf_range(.8,2.4),rng.randf_range(-.7,.7)),"wind":gust})

func throw_stone(a:Array)->void:
	var s:=stones.launch(a[0],a[1],a[2])
	var ball:=SphereMesh.new();ball.radius=.035;ball.height=.055;ball.radial_segments=8;ball.rings=5
	var m:=StandardMaterial3D.new();m.albedo_color=Color("5e5b54");m.roughness=.95
	ball.material=m
	pebbles.append({"stone":s,"node":F.instance(self,ball,a[1]),"left":7.})

func clear()->void:
	stones.flying.clear()
	for list in [puffs,pebbles]:
		for p in list:p.node.queue_free()
		list.clear()
	for s in sparks.values():s.hide();s.set_meta("a",0.)
