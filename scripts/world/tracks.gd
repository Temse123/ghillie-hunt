extends Node3D
# Shallow prints that hunters leave in the snow. Every machine works them out for
# every hunter from the motion it already has, so all players see the same ones,
# at every preset. They fade within a minute.
const COUNT=720
const LAST=55.
var land
var session
var prints:=MultiMesh.new()
var gaits:={}
var at:=0
var ink:=ShaderMaterial.new()
var clock:=0.

func setup(field,match_session)->void:
	land=field;session=match_session
	var quad:=PlaneMesh.new();quad.size=Vector2(1,1)
	ink.shader=preload("res://shaders/print.gdshader")
	quad.material=ink
	prints.transform_format=MultiMesh.TRANSFORM_3D
	prints.use_custom_data=true
	prints.mesh=quad;prints.instance_count=COUNT
	for i in COUNT:prints.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*.001),Vector3(0,-90,0)));prints.set_instance_custom_data(i,Color(-999.,0,0,0))
	var node:=MultiMeshInstance3D.new()
	node.multimesh=prints
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	node.custom_aabb=AABB(Vector3(-400,-60,-400),Vector3(800,160,800))
	add_child(node)

func _process(dt:float)->void:
	if !session or !session.players:return
	clock+=dt;ink.set_shader_parameter("now",clock)
	for id in gaits.keys():
		if !session.players.has(id):gaits.erase(id)
	for p in session.players.values():
		var g:Dictionary=gaits.get_or_add(p.pid,{"way":0.,"foot":1.,"life":-1})
		if g.life!=p.life or !p.alive():g.life=p.life;g.way=0.;continue
		var speed:=Vector2(p.velocity.x,p.velocity.z).length()
		if p.air or speed<.35:continue
		g.way+=speed*dt
		var prone:bool=p.posture>1.4
		var stride:=.55 if prone or p.sliding>0. else .62 if p.posture>.6 else 1.1 if p.running else .82
		if g.way<stride:continue
		g.way=fmod(g.way,stride);g.foot=-g.foot
		var heading:float=atan2(-p.velocity.x,-p.velocity.z)
		press(p.visual,heading,g.foot,prone or p.sliding>0.)

func press(spot:Vector3,heading:float,foot:float,drag:bool)->void:
	var turn:=Basis(Vector3.UP,heading)
	if !drag:spot+=turn.x*.12*foot
	var h:float=land.floor_at(spot.x,spot.z)
	# Only on snow: not in water, indoors, up a tower or on the bare ground under trees.
	if absf(spot.y-h)>.35 or land.water_distance(spot.x,spot.z)<.7 or land.near_hut(Vector2(spot.x,spot.z),3.4) or land.sheltered(spot.x,spot.z)>.55:return
	var up:=Vector3(land.floor_at(spot.x-.3,spot.z)-land.floor_at(spot.x+.3,spot.z),.6,land.floor_at(spot.x,spot.z-.3)-land.floor_at(spot.x,spot.z+.3)).normalized()
	var tilt:=Basis(Quaternion(Vector3.UP,up))*turn
	var size:=Vector3(.46,1.,.78) if drag else Vector3(.20,1.,.40)
	prints.set_instance_transform(at,Transform3D(tilt.scaled_local(size),Vector3(spot.x,h,spot.z)+up*.018))
	prints.set_instance_custom_data(at,Color(clock,float(drag),0,0))
	at=(at+1)%COUNT
