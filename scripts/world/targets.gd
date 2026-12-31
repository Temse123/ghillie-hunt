class_name SteelRange
extends Node3D
# Warm-up targets: steel plates at marked distances from a post. The host picks
# the place and sends it, so everyone sees the same plates. They are plain
# objects. Nothing moves, thinks or shoots back.
const F=preload("res://scripts/world/forge.gd")
const Look=preload("res://scripts/ui/look.gd")
# Later choices stand in where the woods are too close for the first.
const DISTANCES=[[25],[50,45],[75,70,65],[100,90,85],[150,135,120,110]]
const HEIGHT=1.9
var spots:Dictionary={}
var swings:Dictionary={}

static func dry(land,p:Vector2)->bool:
	return land.beyond(p.x,p.y)<-.14*land.radius and land.clear_at(p) and land.water_distance(p.x,p.y)>7. and !land.near_hut(p,8.)
static func ground(land,p:Vector2)->Vector3:
	return Vector3(p.x,land.floor_at(p.x,p.y),p.y)

# Rays only meet trunks and rocks. Boughs and bushes also have to stay clear of
# the line: how far depends on the plant.
const ROOM=[.95,1.9,.8,.8,1.]
const WAYS=480
# How far the view reaches from a spot in every direction, up to 156 m.
static func reach(land,from:Vector2)->PackedFloat32Array:
	var out:=PackedFloat32Array();out.resize(WAYS);out.fill(156.)
	for item in land.cover:
		var x:float=item.x-from.x
		var z:float=item.z-from.y
		var d:=x*x+z*z
		if d>24600.:continue
		d=sqrt(d)
		var room:float=ROOM[int(item.y)]
		if d<=room+.3:return PackedFloat32Array()
		var half:=asin(room/d)
		var way:=atan2(z,x)
		for i in range(ceili((way-half)/TAU*WAYS),floori((way+half)/TAU*WAYS)+1):
			var k:=posmod(i,WAYS)
			if d-room<out[k]:out[k]=d-room
	return out
static func line_open(land,space:PhysicsDirectSpaceState3D,post:Vector3,at:Vector3)->bool:
	var eye:=post+Vector3.UP*1.6
	var goal:=at+Vector3.UP*HEIGHT
	for i in range(1,12):
		var p:=eye.lerp(goal,i/12.)
		if land.floor_at(p.x,p.z)>p.y-.7:return false
	var side:=(goal-eye).cross(Vector3.UP).normalized()*.45
	for off in [-1.,0.,1.]:
		if !space.intersect_ray(PhysicsRayQueryParameters3D.create(eye+side*off*.4,goal+side*off,1)).is_empty():return false
	return true

# Posts and plates in one list: [place, metres], with 0 for a post. A plate
# belongs to the post before it. One post rarely has room for every distance, so
# further posts take the ones that are left.
static func layout(land)->Array:
	if land.has_meta("range"):return land.get_meta("range")
	var rng:=RandomNumberGenerator.new();rng.seed=7741+land.map*31
	var space:PhysicsDirectSpaceState3D=land.get_world_3d().direct_space_state
	var sites:Array=[]
	var tries:=0
	while tries<900 and sites.size()<90:
		tries+=1
		var from:Vector2=Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*land.radius*.8
		if !dry(land,from):continue
		var far_ways:=reach(land,from)
		if far_ways.is_empty():continue
		var post:=ground(land,from)
		var found:={}
		var used:Array=[]
		for k in range(DISTANCES.size()-1,-1,-1):
			for far in DISTANCES[k]:
				var start:=rng.randi()%WAYS
				for n in WAYS:
					var i:=(start+n*7)%WAYS
					if far_ways[i]<far+.7:continue
					var way:=i*TAU/WAYS
					if used.any(func(o):return absf(angle_difference(o,way))<.075):continue
					var p:Vector2=from+Vector2.from_angle(way)*far
					if !dry(land,p):continue
					var at:=ground(land,p)
					if !line_open(land,space,post,at):continue
					found[k]=[at,far];used.append(way);break
				if found.has(k):break
		if !found.is_empty():sites.append([post,found])
	var out:Array=[]
	var left:=range(DISTANCES.size())
	while !left.is_empty():
		var best=null
		var rank:=0.
		for site in sites:
			var value:=0.
			for k in left:
				if site[1].has(k):value+=1.+k*.01
			if value>rank and !out.any(func(v):return v[0].distance_to(site[0])<14.):rank=value;best=site
		if best==null:break
		out.append([best[0],0])
		for k in left.duplicate():
			if best[1].has(k):out.append(best[1][k]);left.erase(k)
	land.set_meta("range",out)
	return out

func setup(layout_in:Array,seen:bool)->void:
	name="Range"
	var home:=Vector3.ZERO
	for i in layout_in.size():
		var at:Vector3=layout_in[i][0]
		var far:int=layout_in[i][1]
		if far==0:
			home=at
			if seen:post(at,layout_in[i+1][0],layout_in[i+1][1])
			continue
		var stand:=Node3D.new();add_child(stand)
		stand.position=at
		stand.rotation.y=atan2(home.x-at.x,home.z-at.z)
		var r:=.27+far*.0014
		var top:=HEIGHT+r+.16
		var hinge:=Node3D.new();stand.add_child(hinge)
		hinge.position.y=top
		# The plate takes hits and does not block anybody's way.
		var body:=StaticBody3D.new()
		body.collision_layer=2;body.collision_mask=0
		body.set_meta("plate",i)
		var shape:=CollisionShape3D.new()
		var disc:=CylinderShape3D.new();disc.radius=r;disc.height=.05
		shape.shape=disc;shape.rotation.x=PI*.5
		body.add_child(shape);stand.add_child(body)
		body.position.y=HEIGHT
		spots[i]=stand;swings[i]=[hinge,0.,0.]
		if !seen:continue
		var frame:=F.new()
		for x in [-1,1]:frame.add("tube",Vector3(x*(r+.17),top*.5-.1,0),Vector3(.07,top+.2,.07),Color("4b4033"))
		frame.add("box",Vector3(0,top,0),Vector3(r*2.+.52,.075,.075),Color("4b4033"))
		F.instance(stand,frame.bake())
		var plate:=MeshInstance3D.new()
		var disc_mesh:=CylinderMesh.new();disc_mesh.top_radius=r;disc_mesh.bottom_radius=r;disc_mesh.height=.024;disc_mesh.radial_segments=36
		plate.mesh=disc_mesh;plate.rotation.x=PI*.5;plate.position.y=HEIGHT-top
		plate.material_override=paint(Color("d9d5c4"))
		hinge.add_child(plate)
		var middle:=MeshInstance3D.new()
		var dot:=CylinderMesh.new();dot.top_radius=r*.42;dot.bottom_radius=r*.42;dot.height=.028;dot.radial_segments=28
		middle.mesh=dot;middle.rotation.x=PI*.5;middle.position.y=HEIGHT-top
		middle.material_override=paint(Color("cf5b22"))
		hinge.add_child(middle)
		for x in [-1,1]:
			var chain:=MeshInstance3D.new()
			var link:=BoxMesh.new();link.size=Vector3(.016,.2+r*.12,.016);chain.mesh=link
			chain.position=Vector3(x*r*.5,-.09-r*.06,0);chain.material_override=paint(Color("5c5f60"))
			hinge.add_child(chain)
		label(stand,"%d M"%far,Vector3(0,top+.3,.05),.0034+far*.000055)

static func paint(col:Color)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=col;m.metallic=.25;m.roughness=.62
	return m
func label(parent:Node3D,words:String,at:Vector3,px:float)->void:
	var l:=Label3D.new()
	l.text=words;l.font=Look.BOLD;l.font_size=96;l.outline_size=22
	l.pixel_size=px;l.position=at;l.modulate=Color("f1efe4");l.outline_modulate=Color(.05,.06,.05,.9)
	l.shaded=false;l.double_sided=true;l.alpha_cut=Label3D.ALPHA_CUT_OPAQUE_PREPASS
	parent.add_child(l)
func post(at:Vector3,first:Vector3,far:int)->void:
	var stand:=Node3D.new();add_child(stand);stand.position=at
	stand.rotation.y=atan2(at.x-first.x,at.z-first.z)
	var f:=F.new()
	for x in [-1,1]:f.add("tube",Vector3(x*1.05,.62,0),Vector3(.09,1.5,.09),Color("4b4033"))
	f.add("box",Vector3(0,.92,0),Vector3(2.3,.13,.09),Color("5a4b39"))
	F.instance(stand,f.bake())
	label(stand,"TARGET RANGE" if far<=50 else "%d M RANGE"%far,Vector3(0,1.14,.06),.0026)

# A hit swings the plate away from the shooter and lets it settle.
func hit(i:int,direction:Vector3)->void:
	if !swings.has(i):return
	var front:Vector3=spots[i].global_basis.z
	swings[i][2]+=5.2*signf(direction.dot(front))
func _process(dt:float)->void:
	for s in swings.values():
		if absf(s[1])+absf(s[2])<.002:continue
		var left:=minf(dt,.1)
		while left>0.:
			var d:=minf(left,.008);left-=d
			s[2]+=(-31.*sin(s[1])-1.15*s[2])*d
			s[1]=clampf(s[1]+s[2]*d,-1.3,1.3)
		s[0].rotation.x=-s[1]
