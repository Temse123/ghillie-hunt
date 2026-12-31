extends SceneTree
# Guests against a dedicated server that is already running with warm-up on. It
# has no host, so the match starts when everyone is ready.
# Options after --: --port=31990 --seats=5
const S=preload("res://scripts/networking/session.gd")
var links:Array=[]
var world
func _initialize()->void:run.call_deferred()
func arg(id:String,other:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"+id+"="):return a.get_slice("=",1)
	return other
func until(what:String,test:Callable,ms:int=20000)->bool:
	var limit:=Time.get_ticks_msec()+ms
	while !test.call():
		if Time.get_ticks_msec()>limit:printerr("SERVER FAIL ",what);quit(1);return false
		await process_frame
	print("ok    ",what)
	return true
func seat(i:int):
	var branch:=Node.new();branch.name="Client"+str(i);root.add_child(branch)
	set_multiplayer(MultiplayerAPI.create_default_interface(),branch.get_path())
	var room:=Node.new();room.name="GhillieHunt";branch.add_child(room)
	var s=S.new();s.name="Match";s.port=int(arg("port","31990"));room.add_child(s)
	s.need_world.connect(func():s.world_ready(world))
	s.closed.connect(func(why):print("closed ",i," ",why))
	assert(s.join_server("127.0.0.1","Seat "+str(i),"",[i,0,-1])==OK)
	links.append(s)
	return s
func run()->void:
	world=preload("res://scripts/world/valley.gd").new();root.add_child(world)
	await world.build(preload("res://resources/rules.gd").DEFAULT,false)
	var n:=int(arg("seats","5"))
	for i in n:seat(i)
	if !await until("everyone joins into warm-up",func():return links.all(func(s):return s.stage=="field" and s.warm and s.people.size()==n and s.me() and s.me().life>0)):return
	if !await until("targets are sent",func():return links.all(func(s):return s.plates.size()>3)):return
	for i in n-1:links[i].ready_up(0,true)
	await create_timer(.6).timeout
	if links[0].countdown>0:printerr("SERVER FAIL started too early");quit(1);return
	links[n-1].ready_up(0,true)
	if !await until("all ready starts the countdown",func():return links.all(func(s):return s.countdown>0),3000):return
	links[1].ready_up(0,false)
	if !await until("un-readying stops it",func():return links.all(func(s):return s.countdown==0 and s.warm),2000):return
	links[1].ready_up(0,true)
	if !await until("the match starts for everyone",func():return links.all(func(s):return s.stage=="field" and !s.warm and s.match_state.phase=="live" and s.me().alive()),9000):return
	for s in links.duplicate():
		if s!=links[0]:s.leave()
	if !await until("it ends without players and returns to warm-up",func():return links[0].warm and links[0].stage=="field",20000):return
	links[0].leave();await create_timer(.6).timeout
	links.clear();seat(20)
	if !await until("an empty server takes new people",func():return links[0].stage=="field" and links[0].warm and links[0].me() and links[0].me().life>0):return
	links[0].leave()
	print("SERVER PASS");await create_timer(.2).timeout;quit()
