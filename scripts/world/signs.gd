class_name FieldSigns
extends Node3D
# What hunters leave behind: trampled grass and crawl trails, the hollow where
# somebody lay for a while, and a spent case at each firing spot. Every machine
# works them out from the movement and shots it already receives, by distance
# covered rather than by time, so a far player seen in fewer steps leaves the same
# trail. Nothing here depends on the graphics preset. On snow, prints and furrows
# come from tracks.gd and only the hollows and cases are added here.
# The tall grass itself is pushed over: its own tufts lean, on every preset alike,
# and rise again. Marks appear a step behind a hunter, never around them.
const COUNT=2600
const TRAIL=40.
const LAID=10.
const HOLLOW=120.
const CASES=48
const BRASS=180.
const BENT=9000
const BEHIND=1.3
var land
var session
var grass:=MultiMesh.new()
var snow:=MultiMesh.new()
var brass:=MultiMesh.new()
var ink:=ShaderMaterial.new()
var frost:=ShaderMaterial.new()
var gaits:={}
var at:=0
var dent:=0
var shell:=0
var born:=PackedFloat32Array()
# Grass batches by 16 m tile, and their tufts by square metre once walked on.
var tiles:={}
var tufts:={}
var bent:Array=[]
var turn_at:=0
var clock:=0.

func setup(field,match_session)->void:
	land=field;session=match_session
	ink.shader=preload("res://shaders/signs.gdshader")
	for id in ["tree_cover","forest_span","lush"]:
		ink.set_shader_parameter(id,land.plants.grass.get_shader_parameter(id))
	if !land.winter:
		var stems:=crushed();stems.surface_set_material(0,ink)
		pool(grass,stems,COUNT,true)
	else:
		frost.shader=preload("res://shaders/print.gdshader")
		var quad:=PlaneMesh.new();quad.material=frost
		quad.size=Vector2.ONE
		pool(snow,quad,64,true)
	gather()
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

# Stems, broken a hand above the ground and lying forward.
static func crushed()->Mesh:
	var r:=RandomNumberGenerator.new();r.seed=4417
	var s:=SurfaceTool.new();s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 15:
		var root:=Vector3(r.randf_range(-.34,.34),0,r.randf_range(-.5,.42))
		var way:=Vector3(r.randf_range(-.42,.42),0,-1.).normalized()
		var side:=Vector3(-way.z,0,way.x)*r.randf_range(.016,.034)
		var knee:=root+Vector3.UP*r.randf_range(.5,1.)*.5+way*r.randf_range(.05,.16)
		var tip:=root+way*r.randf_range(.5,.86)+Vector3.UP*r.randf_range(.1,.6)*.5
		var tone:=r.randf()
		for v in [[root-side,0.],[root+side,0.],[knee+side,.8],[root-side,0.],[knee+side,.8],[knee-side,.8],[knee-side,.8],[knee+side,.8],[tip,1.]]:
			s.set_color(Color(v[1],tone,0));s.set_normal(Vector3.UP);s.add_vertex(v[0])
	return s.commit()

static func case_mesh()->Mesh:
	var m:=CylinderMesh.new()
	m.top_radius=.0085;m.bottom_radius=.011;m.height=.062;m.radial_segments=8;m.rings=1
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=Color("c79a45");paint.metallic=.85;paint.roughness=.32
	m.material=paint
	return m

# Asking for one tuft here, while the map loads, brings each batch within reach of
# the processor. During play that would hold up a frame.
func gather()->void:
	if land.winter:return
	var kinds:=[land.plants.meshes[6]]
	if land.plants.meshes.size()>13:kinds.append(land.plants.meshes[13])
	for node in land.base.get_children():
		if !(node is MultiMeshInstance3D) or !(node.multimesh.mesh in kinds) or node.multimesh.instance_count==0:continue
		var o:Vector3=node.multimesh.get_instance_transform(0).origin
		var key:=Vector2i(floori(o.x/16.),floori(o.z/16.))
		if !tiles.has(key):tiles[key]=[]
		tiles[key].append(node.multimesh)

func sort_tile(key:Vector2i)->void:
	var list:Array=tiles[key]
	tiles[key]=[]
	for mm in list:
		for i in mm.instance_count:
			var o:Vector3=mm.get_instance_transform(i).origin
			tufts.get_or_add(Vector2i(floori(o.x),floori(o.z)),[]).append([mm,i,o,null])

func bend(spot:Vector3,heading:float,reach:float,push:float,lasts:float)->void:
	for x in range(floori(spot.x-reach),floori(spot.x+reach)+1):
		for z in range(floori(spot.z-reach),floori(spot.z+reach)+1):
			var tile:=Vector2i(floori(x/16.),floori(z/16.))
			if tiles.has(tile) and tiles[tile]:sort_tile(tile)
			for t in tufts.get(Vector2i(x,z),[]):
				if Vector2(t[2].x-spot.x,t[2].z-spot.z).length_squared()>reach*reach:continue
				if t[3]!=null:
					var e:Dictionary=t[3]
					e.way=heading;e.push=maxf(e.push,push)
					if e.born+e.lasts<clock+lasts:e.born=clock;e.lasts=lasts
					lay(e)
				else:
					if bent.size()>=BENT:drop(turn_at%BENT)
					var e:={"t":t,"rest":t[0].get_instance_transform(t[1]),"born":clock,"lasts":lasts,"way":heading,"push":push}
					t[3]=e;bent.append(e);lay(e)

func lay(e:Dictionary)->void:
	var q:float=e.push*(1.-smoothstep(.62,1.,(clock-e.born)/e.lasts))
	var axis:=Vector3(-cos(e.way),0,sin(e.way))
	var rest:Transform3D=e.rest
	e.t[0].set_instance_transform(e.t[1],Transform3D(Basis(axis,1.22*q)*rest.basis*Basis.from_scale(Vector3(1.,1.-.5*q,1.)),rest.origin))

# A part of the bent grass each frame, so all of it is seen to four times a second.
func recover()->void:
	for n in ceili(bent.size()/15.):
		if bent.is_empty():return
		turn_at=turn_at%bent.size()
		var e:Dictionary=bent[turn_at]
		var age:float=(clock-e.born)/e.lasts
		if age>=1.:
			drop(turn_at)
			continue
		if age>.6:lay(e)
		turn_at+=1

func drop(i:int)->void:
	var e:Dictionary=bent[i]
	e.t[0].set_instance_transform(e.t[1],e.rest)
	e.t[3]=null;bent[i]=bent.back();bent.pop_back()

func straighten()->void:
	for e in bent:
		if is_instance_valid(e.t[0]):e.t[0].set_instance_transform(e.t[1],e.rest)
		e.t[3]=null
	bent.clear();turn_at=0
# The same map may serve another room, so leave the grass as it was found.
func _exit_tree()->void:
	if is_instance_valid(land):straighten()

func wipe()->void:
	straighten()
	var none:=Transform3D(Basis.from_scale(Vector3.ONE*.001),Vector3(0,-90,0))
	for mm in [grass,snow,brass]:
		for i in mm.instance_count:mm.set_instance_transform(i,none)
		mm.visible_instance_count=0
	gaits.clear();at=0;dent=0;shell=0;born.fill(-999.)

func _process(dt:float)->void:
	if !session or !session.players:return
	clock+=dt
	ink.set_shader_parameter("now",clock);frost.set_shader_parameter("now",clock)
	var on:bool=session.rules.get("signs",true)
	if visible and !on:wipe()
	visible=on
	if !on:return
	recover()
	for id in gaits.keys():
		if !session.players.has(id):gaits.erase(id)
	for i in mini(shell,CASES):
		if born[i]>0. and clock-born[i]>BRASS:
			born[i]=-999.;brass.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*.001),Vector3(0,-90,0)))
	for p in session.players.values():follow(p,dt)

func follow(p,dt:float)->void:
	var here:Vector3=p.visual
	var g:Dictionary=gaits.get_or_add(p.pid,{"life":-1,"from":here,"way":0.,"bed":here,"rest":0.,"turn":0.,"due":[]})
	# What was trodden down a step back shows now.
	while g.due and (g.life!=p.life or !p.alive() or here.distance_to(g.due[0][0])>BEHIND):press.callv(g.due.pop_front())
	# A new life, or a jump that no legs could make, starts a new trail.
	if g.life!=p.life or !p.alive() or here.distance_to(g.from)>3.:
		if g.rest>=LAID:hollow(g.bed,g.turn)
		g.life=p.life if p.alive() else -1
		g.from=here;g.way=0.;g.rest=0.;g.bed=here
		return
	var prone:bool=p.posture>1.4
	var step:=Vector2(here.x-g.from.x,here.z-g.from.z)
	if prone and Vector2(here.x-g.bed.x,here.z-g.bed.z).length()<.9:
		g.rest+=dt;g.turn=p.facing
	else:
		if g.rest>=LAID:hollow(g.bed,g.turn)
		g.rest=0.;g.bed=here
	if p.air:g.from=here;return
	var far:=step.length()
	if far<.02:return
	var low:bool=p.posture>.6
	var stride:=.55 if prone or p.sliding>0. else .85 if low else 1.05
	var before:float=g.way
	g.way+=far
	var start:Vector3=g.from
	g.from=here
	while g.way>=stride:
		var t:=clampf((stride-before)/far,0.,1.)
		g.way-=stride;before-=stride
		if !land.winter:g.due.append([start.lerp(here,t),atan2(-step.x,-step.y),.45 if prone or p.sliding>0. else .55 if low else .8,1.2 if prone or p.sliding>0. else .8 if low else 1.,.95 if prone or p.sliding>0. else .62 if low else 1. if p.running else .85,TRAIL])

# Only where grass grows: not on paths, in water, indoors or up a tower.
func press(spot:Vector3,heading:float,height:float,wide:float,push:float,lasts:float)->void:
	var h:float=land.floor_at(spot.x,spot.z)
	if absf(spot.y-h)>.4 or land.trail(spot.x,spot.z)<1.35 or land.water_distance(spot.x,spot.z)<.5 or land.near_hut(Vector2(spot.x,spot.z),3.6):return
	bend(spot,heading,.55*wide,push,lasts)
	var jitter:=sin(spot.x*37.1+spot.z*91.7)
	var turn:=lean(spot)*Basis(Vector3.UP,heading+jitter*.22)
	grass.set_instance_transform(at,Transform3D(turn.scaled_local(Vector3(wide,1.,1.05+.1*jitter)),Vector3(spot.x,h,spot.z)))
	grass.set_instance_custom_data(at,Color(clock,lasts,height,jitter))
	at=(at+1)%COUNT
	grass.visible_instance_count=maxi(grass.visible_instance_count,at if at else COUNT)

func lean(spot:Vector3)->Basis:
	var up:=Vector3(land.floor_at(spot.x-.3,spot.z)-land.floor_at(spot.x+.3,spot.z),.6,land.floor_at(spot.x,spot.z-.3)-land.floor_at(spot.x,spot.z+.3)).normalized()
	return Basis(Quaternion(Vector3.UP,up))

# It shows once the hunter has left it, so it never marks somebody still hidden there.
func hollow(spot:Vector3,heading:float)->void:
	var ahead:=Vector3(-sin(heading),0,-cos(heading))
	if !land.winter:
		for i in 5:
			for side in [-1.,1.]:press(spot+ahead*(i*.42-1.15)+ahead.cross(Vector3.UP)*side*.26,heading+side*(.7+.3*i),.35,1.2,1.,HOLLOW)
		return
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
