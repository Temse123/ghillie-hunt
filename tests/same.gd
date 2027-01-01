extends SceneTree
# A fingerprint of everything a match stands on: ground, water, paths, solid
# shapes, cover, plants and animals. It must not change when code is tidied.
# Options after --: --size=0 --season=0
const Land=preload("res://scripts/world/valley.gd")
const R=preload("res://resources/rules.gd")
func _initialize()->void:run.call_deferred()
func arg(id:String)->int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1).to_int()
	return 0
func plants(n:Node,out:Array)->void:
	if n is MultiMeshInstance3D and n.multimesh:out.append(hash([n.multimesh.instance_count,n.multimesh.mesh.get_surface_count(),n.multimesh.buffer if n.multimesh.instance_count else []]))
	for c in n.get_children():plants(c,out)
func run()->void:
	var f=Land.new();root.add_child(f)
	await f.build(R.DEFAULT.merged({"size":arg("size"),"season":arg("season")},true),true)
	var spots:=[]
	for z in range(-180,181,3):
		for x in range(-180,181,3):spots.append_array([f.height(x,z),f.trail(x,z),f.shore(x,z),f.near_hut(Vector2(x,z),4.),f.sheltered(x,z),f.woods(Vector2(x,z)),f.fall_foot(Vector2(x,z)),f.beyond(x,z)])
	var solid:=[]
	for b in f.find_children("*","CollisionShape3D",true,false):solid.append([b.global_transform,b.shape.get_class()])
	var green:=[];plants(f,green)
	var born:=[];f.rng.seed=5
	for i in 40:born.append(f.spawn_point(i%3,{}))
	print("SAME ",arg("size")," ",arg("season")," ",[hash(f.height_data),hash(spots),hash(f.cover),hash(f.cells),hash(solid),green.size(),hash(green),f.fauna.beasts.size(),hash(f.fauna.beasts.map(func(b):return b.pos)),hash(born),hash(f.pads),hash(f.pools),hash(f.falls)])
	quit()
