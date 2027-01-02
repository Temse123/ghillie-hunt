class_name FieldSigns
extends Node3D
# What hunters leave behind: a spent case at each firing spot and, on snow, the
# hollow where somebody lay for a while. Every machine works them out from the
# movement and shots it already receives. Nothing here depends on the graphics
# preset. Prints and furrows in snow come from tracks.gd. Grass is never touched:
# it stands as it grew, whoever walks or lies in it.
const LAID=10.
const HOLLOW=120.
const CASES=48
const BRASS=180.
var land
var session
var snow:=MultiMesh.new()
var brass:=MultiMesh.new()
var frost:=ShaderMaterial.new()
var gaits:={}
var dent:=0
var shell:=0
var born:=PackedFloat32Array()
var clock:=0.

func setup(field,match_session)->void:
	land=field;session=match_session
	if land.winter:
		frost.shader=preload("res://shaders/print.gdshader")
		var quad:=PlaneMesh.new();quad.material=frost
		quad.size=Vector2.ONE
		pool(snow,quad,64,true)
	pool(brass,case_mesh(),CASES,false)
	born.resize(CASES)
	session.effect.connect(heard)
	session.fresh.connect(wipe)
	wipe()

func pool(mm:MultiMesh,mesh:Mesh,n:int,custom:bool)->void:
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=custom
	mm.mesh=mesh;mm.instance_count=n
	var node:=MultiMeshInstance3D.new()
	node.multimesh=mm
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	node.custom_aabb=AABB(Vector3(-400,-60,-400),Vector3(800,160,800))
	add_child(node)

static func case_mesh()->Mesh:
	var m:=CylinderMesh.new()
	m.top_radius=.0085;m.bottom_radius=.011;m.height=.062;m.radial_segments=8;m.rings=1
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=Color("c79a45");paint.metallic=.85;paint.roughness=.32
	m.material=paint
	return m

func wipe()->void:
	var none:=Transform3D(Basis.from_scale(Vector3.ONE*.001),Vector3(0,-90,0))
	for mm in [snow,brass]:
		for i in mm.instance_count:mm.set_instance_transform(i,none)
		mm.visible_instance_count=0
	gaits.clear();dent=0;shell=0;born.fill(-999.)

func _process(dt:float)->void:
	if !session or !session.players:return
	clock+=dt
	frost.set_shader_parameter("now",clock)
	var on:bool=session.rules.get("signs",true)
	if visible and !on:wipe()
	visible=on
	if !on:return
	for id in gaits.keys():
		if !session.players.has(id):gaits.erase(id)
	for i in mini(shell,CASES):
		if born[i]>0. and clock-born[i]>BRASS:
			born[i]=-999.;brass.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*.001),Vector3(0,-90,0)))
	if land.winter:
		for p in session.players.values():follow(p,dt)

# How long each hunter has been lying in one place.
func follow(p,dt:float)->void:
	var here:Vector3=p.visual
	var g:Dictionary=gaits.get_or_add(p.pid,{"life":-1,"from":here,"bed":here,"rest":0.,"turn":0.})
	# A new life, or a jump that no legs could make, starts afresh.
	if g.life!=p.life or !p.alive() or here.distance_to(g.from)>3.:
		if g.rest>=LAID:hollow(g.bed,g.turn)
		g.life=p.life if p.alive() else -1
		g.from=here;g.rest=0.;g.bed=here
		return
	g.from=here
	if p.posture>1.4 and Vector2(here.x-g.bed.x,here.z-g.bed.z).length()<.9:
		g.rest+=dt;g.turn=p.facing
	else:
		if g.rest>=LAID:hollow(g.bed,g.turn)
		g.rest=0.;g.bed=here

func lean(spot:Vector3)->Basis:
	var up:=Vector3(land.floor_at(spot.x-.3,spot.z)-land.floor_at(spot.x+.3,spot.z),.6,land.floor_at(spot.x,spot.z-.3)-land.floor_at(spot.x,spot.z+.3)).normalized()
	return Basis(Quaternion(Vector3.UP,up))

# It shows once the hunter has left it, so it never marks somebody still hidden there.
func hollow(spot:Vector3,heading:float)->void:
	var ahead:=Vector3(-sin(heading),0,-cos(heading))
	var h:float=land.floor_at(spot.x,spot.z)
	if absf(spot.y-h)>.4 or land.water_distance(spot.x,spot.z)<.7 or land.near_hut(Vector2(spot.x,spot.z),3.4) or land.sheltered(spot.x,spot.z)>.55:return
	var turn:=lean(spot)*Basis(Vector3.UP,heading)
	snow.set_instance_transform(dent,Transform3D(turn.scaled_local(Vector3(1.05,1.,2.2)),Vector3(spot.x,h+.022,spot.z)-ahead*.25))
	snow.set_instance_custom_data(dent,Color(clock+HOLLOW-55.,1.,0,0))
	dent=(dent+1)%64
	snow.visible_instance_count=maxi(snow.visible_instance_count,dent if dent else 64)

func heard(kind:String,a:Array)->void:
	if kind!="shot":return
	# Thrown to the right, landing the same way for everyone.
	var r:=RandomNumberGenerator.new();r.seed=int(a[4])*7919+int(a[0])
	var right:=Vector3(a[3].x,0,a[3].z).normalized().cross(Vector3.UP)
	var spot:Vector3=a[2]+right*r.randf_range(.45,.95)+Vector3(r.randf_range(-.25,.25),0,r.randf_range(-.25,.25))
	var ground:float=land.floor_at(spot.x,spot.z)
	var p=session.players.get(a[0])
	# On a floor above the ground it lies where the hunter stands.
	if p and p.visual.y-ground>.6:spot=p.visual+right*.3;ground=p.visual.y
	var turn:=Basis(Vector3.UP,r.randf()*TAU)*Basis(Vector3.RIGHT,PI*.5)
	var i:=shell%CASES
	brass.set_instance_transform(i,Transform3D(turn,Vector3(spot.x,ground+.014,spot.z)))
	born[i]=clock;shell+=1
	brass.visible_instance_count=mini(shell,CASES)
