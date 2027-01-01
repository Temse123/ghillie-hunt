class_name CourseMarkers
extends Node3D
const R=preload("res://resources/rules.gd")
const K=preload("res://resources/kit.gd")
const F=preload("res://scripts/world/forge.gd")
const Shots=preload("res://scripts/combat/flight.gd")
var field
var session
var flags:Array=[null]
var bands:Dictionary={}
var tracers:Dictionary={}
var markers:Array=[]
var casings:Array=[]
var particle:Mesh
var last_zone:float=-1
var last_hill:=Vector2(900,900)
var last_team:int=-6
var last_radius:float=-1
var flashes:Array=[]

func setup(world,s)->void:
	field=world;session=s
	var f=F.new()
	for i in 11:
		var offset:=Vector3(sin(i*7.02),float(i)*.18,cos(i*7.02))*float(i)*.03
		f.add("ball",offset,Vector3.ONE*(.015+i*.008),Color("b8ab87"))
	particle=f.bake()
	for i in 12:
		var burst=F.instance(self,particle)
		burst.visible=false
		markers.append(burst)

# Flags appear with the match itself, not in warm-up.
func dress()->void:
	if session.rules.mode==3 and flags.size()==1:
		for i in [1,2]:
			var f=F.new()
			f.add("tube",Vector3(0,1.65,0),Vector3(.049,3.35,.049),Color("5b574a"))
			f.add("box",Vector3(.575,2.93,0),Vector3(1.15,.73,.044),R.COLORS[i])
			f.add("box",Vector3(.59,2.93,0),Vector3(.13,.54,.065),Color.WHITE)
			flags.append(F.instance(self,f.bake()))
			ring(str(i),R.bases(session.rules)[i],3.2,R.COLORS[i])
func ring(id:String,where:Vector2,r:float,col:Color)->void:
	var mesh:ImmediateMesh
	if !bands.has(id):
		mesh=ImmediateMesh.new()
		bands[id]=F.instance(self,mesh)
		bands[id].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		mesh=bands[id].mesh
		mesh.clear_surfaces()
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color=Color(col,.33 if id=="edge" else .72)
	paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,paint)
	var n:=clampi(ceili(r*4),44,1040)
	for i in n+1:
		var q:=where+Vector2.from_angle(TAU*i/n)*r
		var p:=Vector3(q.x,field.floor_at(q.x,q.y)-.13,q.y)
		mesh.surface_add_vertex(p);mesh.surface_add_vertex(p+Vector3.UP*(3.8 if id=="edge" else .87))
	mesh.surface_end()

func burst(pos:Vector3,direction:Vector3)->void:
	var particle_node=markers.pop_front()
	markers.append(particle_node)
	particle_node.position=pos
	particle_node.rotation.y=randf()*TAU
	particle_node.visible=true
	particle_node.scale=Vector3.ONE*.19
	flashes.append([particle_node,direction,.23])

func trace(info:Array)->void:
	if !session.rules.tracers:return
	var build:int=info[6] if info.size()>6 else 0
	var w=K.rifle(info[1],build)
	var line:=BoxMesh.new()
	line.size=Vector3(.016,.016,3.4)
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color("fff2a5")
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	line.material=m
	var ob:=F.instance(self,line,info[2])
	ob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ob.look_at(info[2]+info[3])
	ob.visible=false
	tracers[info[4]]={"node":ob,"from":info[2],"age":0.,"vel":info[3]*w.speed*session.rules.speed,"force":Shots.pull(info[1],session.rules,info[5] if info.size()>5 else Vector3.ZERO,build),"ttl":w.life}
func end_trace(id:int)->void:
	if tracers.has(id):
		tracers[id].node.queue_free()
		tracers.erase(id)
func _process(dt:float)->void:
	if !session or session.stage!="field" or !session.match_state:return
	var m=session.match_state
	if session.rules.mode==3 and flags.size()>2:
		for i in [1,2]:
			var pt:Vector2=m.flags[i].pos
			flags[i].position=Vector3(pt.x,field.floor_at(pt.x,pt.y),pt.y)
			flags[i].rotation.y=sin(m.elapsed*1.4)*.23
	if session.rules.mode==1 and !session.warm and (last_hill!=m.hill or last_team!=m.owner):
		last_hill=m.hill;last_team=m.owner
		ring("hill",m.hill,11,R.COLORS[maxi(m.owner,0)])
	# Cliffs mark the edge of the field. Only a shrinking circle needs drawing.
	if session.rules.mode==5 and !session.warm and m.zone<field.radius-.5 and absf(last_zone-m.zone)>.42:
		last_zone=m.zone
		ring("edge",Vector2.ZERO,maxf(.15,m.zone),Color("7fd3e8"))
	for id in tracers.keys():
		var obj:Dictionary=tracers[id]
		# The same curve the host flies, whatever the frame rate.
		obj.age+=dt
		obj.node.position=Shots.at(obj.from,obj.vel,obj.force,obj.age)
		obj.node.visible=true
		obj.ttl-=dt
		if obj.ttl<=0:end_trace(id)
	for i in range(flashes.size()-1,-1,-1):
		var a:Array=flashes[i]
		a[0].position+=a[1]*dt*.71
		a[0].scale+=Vector3.ONE*dt*3.1
		a[2]-=dt
		if a[2]<=0:
			a[0].visible=false
			flashes.remove_at(i)
