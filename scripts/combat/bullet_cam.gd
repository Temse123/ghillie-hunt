class_name BulletCam
extends Node3D
# A slow-motion replay of a takedown, seen only on this PC. The match keeps
# running underneath: nothing here changes time, input, hits or the network.
# It is rebuilt from the shot, impact and down messages every client receives.
const K=preload("res://resources/kit.gd")
const Body=preload("res://scripts/movement/avatar.gd")
const Gun=preload("res://scripts/combat/rifle.gd")
const FIELD_OF_VIEW=54.
# How far behind the bullet the camera rides, and how far above it, in metres.
const DISTANCE=.75
const RISE=.17
# Drawn larger than life so it still reads at that distance.
const BULLET_SIZE=1.7
const Shots=preload("res://scripts/combat/flight.gd")
const START=2.3
const NUDGE=150.
var game
var eye:=Camera3D.new()
var lens:=CameraAttributesPractical.new()
var ear:=AudioListener3D.new()
var bullet:=Node3D.new()
var slug:MeshInstance3D
var wake:MeshInstance3D
var whoosh:=AudioStreamPlayer.new()
var thud:=AudioStreamPlayer.new()
var shots:Dictionary={}
# A takedown of mine whose hit has not been reported yet.
var held:Dictionary={}
var last:Dictionary={}
var playing:=false
var final:=false
var struck:=false
var age:=0.
var title:=""
var shooter_id:=0
var origin:=Vector3.ZERO
var speed:=Vector3.ZERO
var pull:=Vector3.ZERO
var flight:=1.
var error:=Vector3.ZERO
var target:=Vector3.ZERO
var facing:=Vector3.UP
var reach:=1.
var side:=1.
var spot:=Vector3.ZERO
var chest:=Vector3.ZERO
var parts:=[0.,0.,0.,0.]
var near_end:=0.
var stand
var victim:Dictionary={}
var rag:Skeleton3D
var dropped:RigidBody3D
var pace:=1.
# The fallen body, so the view can follow it down.
var torso:Node3D
var sight:=Vector3.ZERO
var moved:=0.
var room:=1.
var ray:=PhysicsRayQueryParameters3D.new()

func setup(g)->void:
	game=g
	add_child(eye);add_child(bullet)
	eye.attributes=lens;eye.near=.03;eye.far=770;eye.fov=FIELD_OF_VIEW
	eye.keep_aspect=Camera3D.KEEP_WIDTH
	lens.dof_blur_amount=.04;lens.dof_blur_far_transition=40.;lens.dof_blur_far_enabled=true
	# Sound stays with the hunter, so the replay cannot be used to listen in.
	game.cam.add_child(ear)
	ray.collision_mask=1
	slug=MeshInstance3D.new();slug.mesh=make_slug();slug.scale=Vector3.ONE*BULLET_SIZE;bullet.add_child(slug)
	wake=MeshInstance3D.new();wake.mesh=make_wake();bullet.add_child(wake)
	for part in [slug,wake]:part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glint:=OmniLight3D.new()
	glint.omni_range=.9;glint.light_energy=.05;glint.light_color=Color("ffe6c4")
	glint.position=Vector3(.2,.3,.25);bullet.add_child(glint)
	for p in [whoosh,thud]:p.bus="Weapons";add_child(p)
	hide()

# A jacketed rifle bullet with a boat tail and the grooves left by the barrel.
static func make_slug()->Mesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shape:=[Vector2(0.,-.052),Vector2(.0016,-.0505),Vector2(.0042,-.042),Vector2(.0072,-.030),Vector2(.0096,-.017),Vector2(.0109,-.004),Vector2(.0112,.004),Vector2(.0112,.012),Vector2(.0106,.0128),Vector2(.0106,.0146),Vector2(.0112,.0154),Vector2(.0112,.030),Vector2(.0078,.046),Vector2(.0070,.0465),Vector2(0.,.0465)]
	var n:=48
	for i in shape.size():
		for j in n+1:
			var a:=TAU*j/n
			var p:Vector2=shape[i]
			var before:Vector2=shape[maxi(0,i-1)]
			var after:Vector2=shape[mini(shape.size()-1,i+1)]
			var slope:=(after-before).normalized()
			var groove:=p.y>-.002 and p.y<.031 and fposmod(a*6./TAU+p.y*26.,1.)<.27
			var copper:=Color("8a4a26") if p.y<.0462 else Color("38332e")
			st.set_color(copper.darkened(.52) if groove else copper)
			st.set_normal(Vector3(cos(a)*slope.y,sin(a)*slope.y,-slope.x).normalized())
			st.add_vertex(Vector3(cos(a),sin(a),0.)*(p.x-(.0005 if groove else 0.))+Vector3.BACK*p.y)
	for i in shape.size()-1:
		for j in n:
			var k:=i*(n+1)+j
			for v in [k,k+n+1,k+1,k+1,k+n+1,k+n+2]:st.add_index(v)
	var m:=StandardMaterial3D.new()
	m.vertex_color_use_as_albedo=true;m.vertex_color_is_srgb=true
	m.metallic=.55;m.roughness=.42;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()

static func make_wake()->Mesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n:=20
	var rows:=14
	for i in rows+1:
		var t:=float(i)/rows
		for j in n+1:
			var a:=TAU*j/n
			st.set_uv(Vector2(float(j)/n,t));st.set_normal(Vector3(cos(a),sin(a),0.))
			st.add_vertex(Vector3(cos(a),sin(a),0.)*lerpf(.012,.05,sqrt(t))+Vector3.BACK*(.10+t*.55))
	for i in rows:
		for j in n:
			var k:=i*(n+1)+j
			for v in [k,k+1,k+n+1,k+1,k+n+2,k+n+1]:st.add_index(v)
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/slipstream.gdshader")
	st.set_material(m)
	return st.commit()

func enabled()->bool:return game.cfg.values.bullet_cam

func note_shot(a:Array)->void:
	var now:=Time.get_ticks_msec()
	for id in shots.keys():
		if now-shots[id].at>9000:shots.erase(id)
	shots[a[4]]={"pid":a[0],"gun":a[1],"from":a[2],"line":a[3],"wind":a[5] if a.size()>5 else Vector3.ZERO,"at":now,"build":a[6] if a.size()>6 else 0}

# Called when a hunter goes down, while the body still stands as it was hit.
# True means the fall waits for the bullet.
func fallen(shooter,q,power:Vector3)->bool:
	if !is_instance_valid(q.mesh_body) or q.mesh_body.limbs.is_empty():return false
	var me=game.session.me()
	if q==me:
		stop()
		release()
	var body=q.mesh_body
	var shape:={"pid":q.pid,"name":q.callsign,"by":shooter.callsign if shooter else "","power":power,"speed":q.velocity,"suit":body.style,"gun":body.gun_view.model,"wrap":body.gun_view.wrap,"build":body.gun_view.build,"at":body.global_transform,"rifle":body.gun_view.transform,"limbs":[],"boots":[],"swing":body.pace.duplicate(),"drift":body.gait.vel,"since":Time.get_ticks_msec()}
	for limb in body.limbs:shape.limbs.append(limb.transform)
	for boot in body.footwear:shape.boots.append(boot.transform)
	last={"body":shape,"rag":null}
	if !enabled() or shooter==null or shooter!=me or q==me or !me.alive() or playing or !held.is_empty():return false
	if game.menu.screen!="" or game.hud.wheel or game.tactical:return false
	held=shape
	return true

func note_rag(sk)->void:
	if !last.is_empty():last.rag=sk

func landed(a:Array)->void:
	var shot:Dictionary=shots.get(a[4],{})
	shots.erase(a[4])
	if a[3]==0 or last.is_empty() or last.body.pid!=a[3]:return
	last.body.hit=a[0];last.body.with=shot.get("gun",0)
	# Everyone sees the same push, on the part that was hit.
	if is_instance_valid(last.rag):Body.strike(last.rag,a[0],last.body.power,last.body.with)
	last.shot=shot;last.hit=a[0];last.normal=a[1];last.time=Time.get_ticks_msec()
	if held.is_empty() or held.pid!=a[3]:return
	if shot.is_empty():release();return
	var body:=held
	held={}
	begin(shot,a[0],a[1],body,false)

# The tag that ends a match is shown to everybody before the results.
func finale()->void:
	if playing or !enabled() or game.menu.screen!="" or !last.has("time") or last.shot.is_empty():return
	if Time.get_ticks_msec()-last.time>700:return
	if is_instance_valid(last.rag):last.rag.queue_free()
	begin(last.shot,last.hit,last.normal,last.body,true)

func begin(shot:Dictionary,hit:Vector3,normal:Vector3,body:Dictionary,for_all:bool)->void:
	var w=K.rifle(shot.gun,shot.build)
	var rules:Dictionary=game.session.rules
	origin=shot.from;target=hit;facing=normal;victim=body
	speed=shot.line*w.speed*rules.speed;pull=Shots.pull(shot.gun,rules,shot.wind,shot.build)
	solve(origin,speed,pull,hit)
	reach=maxf(.5,origin.distance_to(target))
	if reach>=35.:parts=[.50,.76,.62,1.35];near_end=6.
	elif reach>=13.:parts=[.36,.46,.60,1.3];near_end=minf(5.,reach*.35)
	else:parts=[0.,0.,.55,1.2];near_end=reach-minf(START,reach*.35)
	shooter_id=shot.pid;final=for_all
	title=(body.by.to_upper()+"  TAGGED  "+body.name.to_upper()) if for_all else ""
	stand=Body.new()
	add_child(stand)
	stand.setup(body.suit,body.gun,body.wrap,body.build)
	stand.global_transform=body.at
	for i in stand.limbs.size():stand.limbs[i].transform=body.limbs[i]
	for i in stand.footwear.size():stand.footwear[i].transform=body.boots[i]
	stand.gun_view.transform=body.rifle
	stand.pace=body.swing;stand.gait.vel=body.drift
	stand.gun_view.animate(0.,0.)
	chest=body.at*Vector3(body.limbs[0].origin)
	sight=chest;torso=null
	age=0.;struck=false;moved=0.;room=1.;pace=1.;rag=null;dropped=null
	playing=true
	choose_view()
	bullet.show();show()
	ear.make_current()
	lens.exposure_multiplier=game.cam.lens.exposure_multiplier
	play(whoosh,"snap1",.30,-5.)
	if game.sound.loops.has("wind"):game.sound.loops.wind.pitch_scale=.55
	frame(0.)
	eye.make_current()

# The time of flight that brings the round nearest to where it landed.
func solve(from:Vector3,fast:Vector3,force:Vector3,hit:Vector3)->void:
	origin=from;speed=fast;pull=force;target=hit
	flight=origin.distance_to(target)/speed.length()
	for i in 4:
		var now:=speed+pull*flight
		flight+=(target-Shots.at(origin,speed,pull,flight)).dot(now)/now.length_squared()
	flight=maxf(flight,.002)
	# Rounding and latency leave a few centimetres. Spread them over the path.
	error=Vector3.ZERO;error=target-place(1.)

func play(p:AudioStreamPlayer,key:String,pitch:float,volume:float)->void:
	if game.sound.ending or !game.sound.bank.has(key):return
	p.stream=game.sound.bank[key];p.pitch_scale=pitch;p.volume_db=volume;p.play()

# Where the bullet is after a share of its flight.
func place(share:float)->Vector3:
	var t:=share*flight
	return Shots.at(origin,speed,pull,t)+error*share
func along(share:float)->Vector3:
	return (speed+pull*share*flight+error/flight).normalized()

# The side of the fallen hunter with the clearest view.
func choose_view()->void:
	var back:=-Vector3(speed.x,0.,speed.z).normalized()
	if back.length()<.5:back=Vector3.BACK
	var best:=-1.
	var wish:=2.9
	for angle in [.34,-.34,.6,-.6,.9,-.9,1.4,-1.4]:
		var dir:=back.rotated(Vector3.UP,angle)
		var at:=chest+dir*wish
		at.y=maxf(chest.y+.5,game.field.floor_at(at.x,at.z)+1.4)
		var free:=clear(chest,at)
		# Never look on from beyond the shooter's own position.
		if reach<wish+1.2 and absf(angle)<.5:free*=.5
		if free>best+.08:
			best=free;spot=chest+(at-chest)*maxf(.25,free);side=signf(angle)
		if best>.97:break

# Share of the way from a point that is open to one that may be blocked.
func clear(from:Vector3,to:Vector3)->float:
	ray.from=from;ray.to=to
	var hit:Dictionary=eye.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():return 1.
	return clampf((from.distance_to(hit.position)-.22)/maxf(.01,from.distance_to(to)),.06,1.)

func travelled()->float:
	var a:float=parts[0]
	var b:float=parts[1]
	var c:float=parts[2]
	var slow:=near_end/c
	if a==0.:return reach-near_end+minf(age,c)*slow
	var creep:=4.2
	if age<a:return START+age*creep
	var from:=START+a*creep
	var to:=reach-near_end
	if age<a+b:
		var u:=(age-a)/b
		var u2:=u*u
		var u3:=u2*u
		return from*(2*u3-3*u2+1)+creep*b*(u3-2*u2+u)+to*(3*u2-2*u3)+slow*b*(u3-u2)
	return minf(reach,to+(age-a-b)*slow)

func step(dt:float)->void:
	if !held.is_empty() and Time.get_ticks_msec()-held.since>300:release()
	if !playing:return
	var s=game.session
	var me=s.me()
	if s.stage!="field" or !me or game.menu.screen!="" or (!final and !me.alive()):
		stop();return
	age+=dt
	if age>=parts[0]+parts[1]+parts[2]+parts[3]:
		stop();return
	frame(dt)

func frame(dt:float)->void:
	var share:=clampf(travelled()/reach,0.,1.)
	var at:=place(share)
	var fwd:=along(share)
	var right:=fwd.cross(Vector3.UP).normalized()
	if right.length()<.5:right=Vector3.RIGHT
	var up:=right.cross(fwd)
	bullet.global_transform=Transform3D(Basis(right,up,-fwd),at)
	slug.rotation.z=-age*34.
	var before:float=parts[0]+parts[1]
	var hit:float=before+parts[2]
	var short:bool=parts[0]==0.
	# Ride behind and a little above, looking where the bullet is going. For
	# the last stretch the camera hangs back so the hit and the fall are in view.
	var close:=clampf((age-before)/parts[2],0.,1.)
	var settle:=smoothstep(0.,1.,clampf((close-.30)/.70,0.,1.))
	if short:settle=1.
	var wish:=at-fwd*DISTANCE+up*RISE
	var drift:=maxf(0.,age-hit)
	var rest:Vector3=spot+(spot-chest).cross(Vector3.UP).normalized()*side*drift*.10+Vector3.UP*drift*.04
	wish=wish.lerp(rest,settle)
	wish.y=maxf(wish.y,game.field.floor_at(wish.x,wish.z)+.16)
	# Pull in at once when something is in the way and ease back out.
	var from:=at.lerp(chest,settle)
	var free:=clear(from,wish)
	room=free if free<room or dt==0. else lerpf(room,free,1.-exp(-dt*9.))
	eye.global_position=from+(wish-from)*room
	if is_instance_valid(torso):sight=sight.lerp(torso.global_position,1.-exp(-dt*7.))
	# Aim along the path ahead, and at the hunter once they are near.
	var ahead:=place(minf(1.,share+maxf(8.,reach*.25)/reach))+up*RISE*.3
	var focus:=ahead.lerp(sight,1. if short else smoothstep(.55,1.,share))
	if eye.global_position.distance_squared_to(focus)>.0004:
		eye.look_at(focus,Vector3.UP if absf((focus-eye.global_position).normalized().y)<.98 else Vector3.RIGHT)
	# Everything from the bullet to the hunter stays sharp. Only what lies well beyond softens.
	lens.dof_blur_far_distance=eye.global_position.distance_to(chest)+14.
	var shade:float=game.field.overhead(eye.global_position,game.clock.sun.global_basis.z)
	var light:float=1.+game.clock.daylight*(shade*.26-.034)
	lens.exposure_multiplier=lerpf(lens.exposure_multiplier,light,1.-exp(-dt*5.))
	if age>=hit and !struck:strike()
	# A few steps only: setting speeds every frame would hold the body up.
	if struck:set_pace(.42 if drift<.16 else .7 if drift<.36 else 1.)
	var grass:ShaderMaterial=game.field.plants.grass
	grass.set_shader_parameter("lane",lerpf(.34,.85,settle))
	grass.set_shader_parameter("lane_a",eye.global_position)
	grass.set_shader_parameter("lane_b",(at+fwd*1.4).lerp(sight,settle))
	cover()

# Only the two hunters in the shot appear, so nobody else is given away.
func cover()->void:
	game.cam.weapon.hide()
	for p in game.session.players.values():
		if is_instance_valid(p.mesh_body):
			p.mesh_body.visible=p.pid==shooter_id and p.alive() and eye.global_position.distance_to(p.visual+Vector3.UP)>1.2

func strike()->void:
	struck=true
	bullet.hide()
	if game.markers:game.markers.burst(target,facing)
	play(thud,"flesh",.72,-5.)
	topple()
	set_pace(.42)
	if !final:confirm()

func confirm()->void:
	game.sound.ui("tag")
	game.hud.tag_time=2.4
	game.hud.ping_time=.34;game.hud.ping_tag=true

# The body leaves its feet, and the rifle drops beside it.
func topple()->void:
	if !is_instance_valid(stand):return
	if !game.field or !game.markers:
		stand.queue_free();stand=null;return
	var life:float=game.session.rules.ragtime
	rag=stand.fall(game.field,victim.speed,life)
	if victim.has("hit"):Body.strike(rag,victim.hit,victim.power,victim.with)
	game.keep_ragdoll(rag)
	for sim in rag.get_children():
		if sim is PhysicalBoneSimulator3D:torso=sim.get_child(0)
	dropped=RigidBody3D.new()
	dropped.collision_layer=8;dropped.collision_mask=1;dropped.mass=4.;dropped.angular_damp=1.4
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new();box.size=Vector3(.07,.12,1.3)
	shape.shape=box;shape.position=Vector3(0.,-.11,-.45);dropped.add_child(shape)
	rag.add_child(dropped)
	dropped.global_transform=stand.gun_view.global_transform.orthonormalized()
	var view=stand.gun_view
	view.get_parent().remove_child(view);dropped.add_child(view)
	view.transform=Transform3D.IDENTITY
	for set in [view.hands,view.glove_covers,view.sleeves]:
		for piece in set:
			if is_instance_valid(piece):piece.hide()
	dropped.linear_velocity=victim.speed.limit_length(6.)
	dropped.angular_velocity=Vector3(.5,.2,.6)
	stand.queue_free();stand=null

# Slows only these loose bodies. Everything else keeps its own time.
func set_pace(value:float)->void:
	if !is_instance_valid(rag) or is_equal_approx(value,pace):return
	var change:=value/pace
	pace=value
	for sim in rag.get_children():
		if !(sim is PhysicalBoneSimulator3D):continue
		for bone in sim.get_children():
			if !(bone is PhysicalBone3D):continue
			bone.linear_velocity*=change;bone.angular_velocity*=change
			bone.gravity_scale=value*value
			bone.linear_damp=Body.DAMP*value;bone.angular_damp=Body.TURN_DAMP*value
	if is_instance_valid(dropped):
		dropped.linear_velocity*=change;dropped.angular_velocity*=change
		dropped.gravity_scale=value*value;dropped.angular_damp=1.4*value

# A small steady hand does not count. A real turn of the mouse does.
func nudge(amount:float)->void:
	if !playing:return
	moved+=amount
	if moved>NUDGE:stop()

# A fall that was waiting for a replay that will not come.
func release()->void:
	if held.is_empty():return
	var body:=held
	held={}
	if game.field and game.markers:
		victim=body
		stand=Body.new();add_child(stand)
		stand.setup(body.suit,body.gun,body.wrap,body.build)
		stand.global_transform=body.at
		for i in stand.limbs.size():stand.limbs[i].transform=body.limbs[i]
		for i in stand.footwear.size():stand.footwear[i].transform=body.boots[i]
		stand.gun_view.transform=body.rifle
		stand.pace=body.swing;stand.gait.vel=body.drift
		pace=1.;topple()
	confirm()

func stop()->void:
	if !playing:return
	playing=false
	if !struck:
		topple()
		if !final:confirm()
	set_pace(1.)
	if is_instance_valid(stand):stand.queue_free()
	stand=null;rag=null;dropped=null;torso=null
	if game.field and game.field.plants:game.field.plants.grass.set_shader_parameter("lane",0.)
	whoosh.stop()
	if game.sound.loops.has("wind"):game.sound.loops.wind.pitch_scale=1.
	hide()
	ear.clear_current()
	game.cam.make_current()

# The field is going away: drop everything without another fall.
func clear_all()->void:
	held={};last={};shots.clear()
	if playing:
		struck=true
		stop()
	if is_instance_valid(stand):stand.queue_free()
	stand=null
