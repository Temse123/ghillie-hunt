extends SceneTree
# What a round hits and what a shot echoes from, on the real ground of every map.
const Land=preload("res://scripts/world/valley.gd")
const R=preload("res://resources/rules.gd")
const Sound=preload("res://scripts/audio/sound.gd")
var failures:=0
# Where a trunk grows against a rock, either answer is fair.
var mixed:=0
func _initialize()->void:run.call_deferred()
func expect(good:bool,what:String)->void:
	if !good:failures+=1;printerr("FAIL ",what)
func run()->void:
	var audio=Sound.new();root.add_child(audio)
	for season in 2:
		var f=Land.new();root.add_child(f)
		await f.build(R.DEFAULT.merged({"size":0,"season":season},true),true)
		audio.land=f
		await physics_frame;await physics_frame
		var space:PhysicsDirectSpaceState3D=f.get_world_3d().direct_space_state
		var hits:={};var places:={};var by_shape:={}
		seed(11)
		for i in 900:
			var a:=i*2.399;var p:Vector2=Vector2(cos(a),sin(a))*sqrt(i/900.)*f.radius*.92
			var where:Vector3=Vector3(p.x,f.floor_at(p.x,p.y)+1.1,p.y)
			places[audio.surroundings(where)]=places.get(audio.surroundings(where),0)+1
			var ray:=PhysicsRayQueryParameters3D.create(where,where+Vector3(cos(a*3.),-.05,sin(a*3.))*70.,1)
			var d:=space.intersect_ray(ray)
			if d.is_empty():continue
			var kind:String=audio.material(d.position)
			hits[kind]=hits.get(kind,0)+1
			expect(audio.pick(kind)!="","no sound for "+kind)
			var shape:Shape3D=d.collider.shape_owner_get_shape(d.collider.shape_find_owner(d.shape),0)
			var cls:=shape.get_class()
			if cls=="SphereShape3D":mixed+=int(kind not in ["stone","water"])
			if cls=="CylinderShape3D":mixed+=int(kind not in ["wood","water"])
			if cls in ["HeightMapShape3D","ConcavePolygonShape3D"]:by_shape[kind]=by_shape.get(kind,0)+1
		print("season ",season," winter ",f.winter," echoes ",places," hits ",hits," of which terrain ",by_shape)
		expect(hits.get("wood",0)>0,"no wood");expect(places.size()>1,"one echo everywhere")
		if f.winter:expect(places.has("snow") and hits.has("snow_hit"),"snow is dry")
		audio.land=null;f.queue_free();await process_frame
	expect(mixed<=6,"%d hits with the wrong material"%mixed)
	audio.shutdown()
	await create_timer(.2).timeout
	print("PASS surfaces" if failures==0 else "FAILED %d"%failures)
	quit(int(failures!=0))
