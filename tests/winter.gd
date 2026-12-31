extends SceneTree
# The snow version of a map must play exactly like the summer one: the same ground,
# cover, walls, spawns, hiding places and hearing distances.
# --map=0..3 --size=0..2
const Land=preload("res://scripts/world/valley.gd")
const R=preload("res://resources/rules.gd")
const Sound=preload("res://scripts/audio/sound.gd")
var bad:=0
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func check(ok:bool,what:String)->void:
	if !ok:printerr("WINTER FAIL ",what);bad+=1
func facts(season:int)->Array:
	var f=Land.new();root.add_child(f)
	var r:=R.DEFAULT.merged({"map":int(arg("map","0")),"size":int(arg("size","0")),"season":season},true)
	await f.build(r,true)
	check(f.winter==(season==1),"season is set")
	var shapes:=[]
	for body in f.blocks.values():
		for id in body.get_shape_owners():shapes.append(body.shape_owner_get_transform(id))
	for id in f.collision.get_shape_owners():shapes.append(f.collision.shape_owner_get_transform(id))
	var spots:=[]
	seed(5)
	for i in 40:spots.append(f.spawn_point(i%3,{}))
	var leaves:=0
	for v in f.vegetation:
		if is_instance_valid(v) and v is MultiMeshInstance3D:leaves+=v.multimesh.instance_count
	var steps:={}
	var ears=Sound.new()
	for i in 600:
		var a:=i*2.399
		var p:Vector3=Vector3(cos(a),0,sin(a))*sqrt(i/600.)*float(f.inward(Vector2.from_angle(a)*f.radius).length())
		p.y=f.floor_at(p.x,p.z);steps[ears.ground(p,f)]=steps.get(ears.ground(p,f),0)+1
	ears.free()
	print("season ",season," cover ",f.cover.size()," solids ",f.solids()," grass ",f.grass_count," plants ",leaves," steps on ",steps)
	var out:=[hash(f.height_data),hash(f.cover),f.solids(),f.grass_count,hash(shapes),hash(spots),leaves]
	f.queue_free();await process_frame
	return [out,steps]
func run()->void:
	check(R.place({"map":2})=="Map#3" and R.place({"map":0,"season":1})=="Map#1 Snow","names")
	var summer:Array=await facts(0)
	var winter:Array=await facts(1)
	for i in summer[0].size():check(summer[0][i]==winter[0][i],["heights","cover","solids","grass","walls","spawns","plants"][i]+" match")
	check(!summer[1].has("snow") and winter[1].get("snow",0)>150,"snow underfoot")
	for kind in ["snow","snowcrawl","snowland"]:check(ResourceLoader.exists("res://assets/audio/move/%s0.wav"%kind),kind)
	print("WINTER PASS" if bad==0 else "WINTER failures %d"%bad)
	quit(int(bad>0))
