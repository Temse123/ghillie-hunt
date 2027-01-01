class_name Wardrobe
extends RefCounted
# Makes the meshes of a hunter in the background. A suit and a wrapped rifle take
# a good part of a second to sew, which used to stop the picture when somebody
# with a new kit came into view.
const F=preload("res://scripts/world/forge.gd")
const G=preload("res://scripts/world/ghillie.gd")
const K=preload("res://resources/kit.gd")
const Body=preload("res://scripts/movement/avatar.gd")
const Tailor=preload("res://scripts/movement/tailor.gd")
const Hands=preload("res://scripts/combat/hands.gd")
const Smith=preload("res://scripts/combat/smith.gd")
static var done:Dictionary={}
static var waiting:Array=[]
static var running:Dictionary={}
static var opened:=false
static var resting:=false

static func name_of(suit:int,gun:int,wrap:int,build:int)->Vector4i:return Vector4i(suit,gun,wrap,build)

# One thread only, and never beside a map that is being built: Godot 4.8 finishes
# preparing a script's operations the first time they run, and two threads doing
# that at once can crash (see Valley.rehearse). Everything the thread only reads,
# and what the field makes on demand, exists before it starts.
static func open()->void:
	opened=true
	F.stock();F.fabric(true);G.cloth(true)
	for i in K.ACCENT.size():G.thread(K.STRANDS+i)
	Tailor.field_glasses();Hands.binocular();RifleView.shell()

static func want(suit:int,gun:int,wrap:int,build:int)->void:
	var id:=name_of(suit,gun,wrap,build)
	if done.has(id) or running.has(id) or waiting.has(id):return
	waiting.append(id)

static func ready(suit:int,gun:int,wrap:int,build:int)->bool:return done.has(name_of(suit,gun,wrap,build))
static func idle()->bool:return waiting.is_empty() and running.is_empty()

# Once a frame, on the main thread.
static func work()->void:
	if idle():return
	if !opened:open()
	for id in running.keys():
		if WorkerThreadPool.is_task_completed(running[id]):
			WorkerThreadPool.wait_for_task_completion(running[id])
			running.erase(id);done[id]=true
	if running.is_empty() and !waiting.is_empty() and !resting:
		var id:Vector4i=waiting.pop_front()
		running[id]=WorkerThreadPool.add_task(sew.bind(id),false,"Wardrobe")

# Wait for the kit in hand, before this thread sews something itself.
static func settle()->void:
	for id in running:
		WorkerThreadPool.wait_for_task_completion(running[id])
		done[id]=true
	running.clear()
static func close()->void:
	waiting.clear();settle()

static func sew(id:Vector4i)->void:
	for j in Body.PARTS.size():Body.piece(j,id.x)
	Tailor.boot(id.x)
	RifleView.make_model(id.y,id.z,id.w)
	Smith.bolt(id.y,id.z)
	Smith.magazine(id.y,id.z,Parts.at(id.w,Parts.MAGAZINE))
	if Parts.at(id.w,Parts.SUPPORT)==1:Smith.legs(id.y,id.z)
	for j in 2:
		Hands.mesh(j,id.x);Hands.glove_cover(id.x,j);Hands.sleeve(id.x,j,RifleView.REACH[j])
