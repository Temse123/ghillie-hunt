extends SceneTree
# Kits made in the background equal those made at once, and wearing one is quick.
const B=preload("res://scripts/movement/avatar.gd")
var bad:=0
func check(ok:bool,what:String)->void:
	print("PASS " if ok else "FAIL ",what);if !ok:bad+=1
func sum(m:Mesh)->int:
	var h:=0
	for s in m.get_surface_count():
		var a=m.surface_get_arrays(s)
		for part in [0,1,3,12]:h=hash([h,hash(a[part]) if a[part]!=null else 0])
	return h
func _initialize()->void:
	await process_frame
	var kits:=[Vector4i(0,0,0,0),Vector4i(3,1,3,0),Vector4i(11,2,12,0),Vector4i(9,0,250,Parts.with(0,Parts.SUPPORT,1)),Vector4i(20,2,20,Parts.with(0,Parts.MUZZLE,1))]
	var plain:=[]
	for k in kits:plain.append(pieces(k))
	for shelf in [RifleView.cache,Wardrobe.Smith.parts,B.shared,Wardrobe.Tailor.boots,Wardrobe.Hands.made]:shelf.made.clear()
	for k in kits:Wardrobe.want(k.x,k.y,k.z,k.w)
	var worst:=0;var from:=Time.get_ticks_msec()
	while !Wardrobe.idle() and Time.get_ticks_msec()-from<20000:
		var t:=Time.get_ticks_usec();Wardrobe.work(3);worst=maxi(worst,Time.get_ticks_usec()-t)
		await process_frame
	print("made in ms ",Time.get_ticks_msec()-from,"  worst main-thread ms ",worst/1000.)
	check(Wardrobe.idle(),"all kits finish")
	for i in kits.size():
		var k:Vector4i=kits[i]
		check(Wardrobe.ready(k.x,k.y,k.z,k.w),"ready "+str(k))
		var body:=B.new();root.add_child(body)
		var t:=Time.get_ticks_usec();body.setup(k.x,k.y,k.z,k.w);var took:=(Time.get_ticks_usec()-t)/1000.
		check(took<12.,"worn in %.2f ms"%took)
		check(pieces(k)==plain[i],"same meshes "+str(k))
		body.free()
	Wardrobe.close()
	quit(bad)
func pieces(k:Vector4i)->Array:
	var out:=[]
	for j in B.PARTS.size():out.append(sum(B.piece(j,k.x)))
	out.append(sum(Wardrobe.Tailor.boot(k.x)));out.append(sum(RifleView.make_model(k.y,k.z,k.w)));out.append(sum(Wardrobe.Smith.bolt(k.y,k.z)))
	return out
