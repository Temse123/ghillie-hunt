extends SceneTree
# Walking, running, crawling, sliding and lying in the real field must leave every
# clump of grass as it grew and lay nothing on it. Spent cases and the hollows in
# snow still show. Needs a renderer, because a headless one keeps no grass.
const Land=preload("res://scripts/world/valley.gd")
const R=preload("res://resources/rules.gd")
const Signs=preload("res://scripts/world/signs.gd")
class Body extends RefCounted:
	var pid:=1
	var life:=1
	var visual:=Vector3.ZERO
	var posture:=0.
	var facing:=0.
	var sliding:=0.
	var running:=false
	var air:=false
	func alive()->bool:return true
class Room extends Node:
	signal effect(kind:String,data:Array)
	signal fresh
	var players:={}
	var rules:={"signs":true}
var bad:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	print("ok    " if ok else "FAIL  ",what)
	if !ok:bad+=1
func blades(f)->Array:
	var all:=[]
	for node in f.base.get_children():
		if node is MultiMeshInstance3D:all.append(node.multimesh.buffer)
	return all
func run()->void:
	for season in 2:
		var f=Land.new();root.add_child(f)
		await f.build(R.DEFAULT.merged({"map":3,"size":0,"season":season},true),true)
		var room:=Room.new();root.add_child(room)
		var signs=Signs.new();root.add_child(signs);signs.setup(f,room)
		signs.set_process(false)
		var p:=Body.new();room.players[1]=p
		var before:=blades(f)
		var total:=0
		for b in before:total+=b.size()
		check(total>100000,"season %d: the field holds plants to compare"%season)
		# Straight lines across open grass, one for each way of moving.
		var spots:=[]
		for x in range(-90,91,6):
			for z in range(-90,91,6):
				if f.beyond(x,z)<-20. and f.trail(x,z)>4. and f.trail(x+6.,z)>4. and f.water_distance(x,z)>6. and !f.near_hut(Vector2(x,z),12.) and f.sheltered(x,z)<.2:spots.append(Vector2(x,z))
		check(spots.size()>=8,"season %d: open grass to walk through"%season)
		for way in 4:
			for spot in [spots[way*spots.size()/4],spots[way*spots.size()/4+1]]:
				p.life+=1
				p.posture=[0.,0.,1.,2.][way];p.running=way==1;p.sliding=1. if way==2 else 0.
				for i in 150:
					p.visual=Vector3(spot.x+i*.04,f.floor_at(spot.x+i*.04,spot.y),spot.y)
					signs._process(1./30.)
				# Lying still for a while and then moving on.
				if way==3:
					for i in 360:signs._process(1./30.)
					p.visual.x+=1.5;p.visual.y=f.floor_at(p.visual.x,p.visual.z)
					for i in 60:signs._process(1./30.)
		var after:=blades(f)
		var changed:=0
		for i in before.size():
			if before[i]!=after[i]:changed+=1
		check(changed==0,"season %d: every plant stands as it grew, %d of %d batches changed"%[season,changed,before.size()])
		var laid:=0
		for node in signs.get_children():laid+=node.multimesh.visible_instance_count
		check((laid==0) if season==0 else (signs.snow.visible_instance_count==2),"season %d: %d marks left behind"%[season,laid])
		room.effect.emit("shot",[1,0,p.visual+Vector3.UP,Vector3.FORWARD,1])
		check(signs.brass.visible_instance_count==1,"season %d: a shot leaves its case"%season)
		signs.free();room.free();f.queue_free();await process_frame
	print("PASS grass stands" if !bad else "%d FAILED"%bad)
	quit(1 if bad else 0)
