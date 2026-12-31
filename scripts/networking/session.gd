class_name HuntSession
extends Node
const R=preload("res://resources/rules.gd")
const K=preload("res://resources/kit.gd")
const Match=preload("res://scripts/game_modes/match.gd")
const Shots=preload("res://scripts/combat/flight.gd")
const Air=preload("res://scripts/combat/wind.gd")
const Stone=preload("res://scripts/combat/stone.gd")
const Pawn=preload("res://scenes/hunter.tscn")
const H=preload("res://scripts/movement/hunter.gd")
const PORT=29836
const DENY="The lobby is full or the room password is incorrect."
signal lobby_changed
signal stage_changed
signal need_world
signal closed(reason:String)
signal effect(kind:String,data:Array)
# The field starts over: entering it, or going from warm-up to the match.
signal fresh
# Practice on the map while people arrive. Remote functions are numbered by name,
# so names of new ones must sort after "reject" for older builds to be turned away.
const COUNT=5.0
var warm:bool=false
var level:int=0
var countdown:float=0
var plates:Array=[]
var before:Dictionary={}
var rules:Dictionary=R.DEFAULT.duplicate()
var people:Dictionary={}
var players:Dictionary={}
var local_id:int=1
var admin:int=1
var is_host:bool=false
var dedicated:bool=false
var loopback:bool=false
var active:bool=false
var stage:String="home"
var passcode:String=""
var username:String=""
var kit:Array=[0,0,-1]
var address:String=""
var port:int=PORT
var net:ENetMultiplayerPeer
var spawner:=MultiplayerSpawner.new()
var squad:=Node3D.new()
var match_state
var land
var flight:=Shots.new()
var stones:=Stone.new()
# Seconds that run the same on every machine, for the wind. Starts anywhere, so no
# two matches blow alike.
var clock:float=randf()*9000.
var sequence:int=0
var ticks:int=0
var ping:int=0
var last_life:int=-1
var last_cmds:Array=[]
var loaded:bool=false
var latest_snapshot:Dictionary={}
var render_time:float=0
var send_accum:float=0
var changing:bool=false
var departed:bool=false
var retired:Array=[]
var connect_time:float=0
var attempt:int=0
var timeout:float=0

func _ready()->void:
	multiplayer.server_relay=false
	squad.name="Squad";add_child(squad)
	spawner.name="Spawner";add_child(spawner)
	spawner.spawn_path=spawner.get_path_to(squad)
	spawner.spawn_function=make_pawn
	spawner.despawned.connect(func(p):
		if is_instance_valid(p.mesh_body):p.mesh_body.queue_free()
		players.erase(p.pid))
	multiplayer.connected_to_server.connect(handshake)
	multiplayer.connection_failed.connect(func():leave("Could not reach the host. Check the IP address and UDP port."))
	multiplayer.server_disconnected.connect(func():leave("Host disconnected. Use Join to reconnect."))
	multiplayer.peer_disconnected.connect(lost)

func make_pawn(data:Array)->Node:
	var p=Pawn.instantiate()
	p.pid=data[0];p.callsign=data[1];p.name="Hunter"+str(p.pid)
	p.collision_layer=0
	p.suit=data[2];p.gun=data[3];p.wrap=data[4]
	players[p.pid]=p
	return p

func me():
	return players.get(local_id)

func local_ip()->String:
	var other:="127.0.0.1"
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168."):return ip
		if ip.begins_with("10.") or ip.begins_with("172."):other=ip
	return other

func host(name_in:String,code:String,config:Dictionary,gear:Array,server:bool=false,local:bool=false)->int:
	dedicated=server
	loopback=local
	rules=R.complete(config)
	is_host=true;passcode=code;username=name_in;kit=gear
	net=ENetMultiplayerPeer.new()
	if local:net.set_bind_ip("127.0.0.1")
	var ok:=net.create_server(port,16,4)
	if ok!=OK:return ok
	multiplayer.multiplayer_peer=net
	local_id=1;admin=1;active=true
	address="127.0.0.1" if local else local_ip()
	if !server:admit(1,username,kit)
	stage="lobby";stage_changed.emit();lobby_changed.emit()
	if rules.get("warmup",false):open_warmup()
	return OK

func join_server(ip:String,name_in:String,code:String,gear:Array)->int:
	dedicated=false;is_host=false;passcode=code;username=name_in;kit=gear
	address=ip
	net=ENetMultiplayerPeer.new()
	var ok:=net.create_client(ip,port,4)
	if ok!=OK:return ok
	multiplayer.multiplayer_peer=net
	active=true;stage="connecting";connect_time=0
	stage_changed.emit()
	return OK

func handshake()->void:
	local_id=multiplayer.get_unique_id()
	hello.rpc_id(1,username,passcode,kit+[R.NET_REV])

@rpc("any_peer","call_remote","reliable")
func hello(nick:String,code:String,gear:Array)->void:
	if !is_host:return
	var id:=multiplayer.get_remote_sender_id()
	if people.has(id):return
	if gear.size()!=4 or gear[3]!=R.NET_REV:
		reject.rpc_id(id,"This room uses a different version of Ghillie Hunt. Get the same version as the host.")
		return
	gear=gear.slice(0,3)
	if people.size()>=R.capacity(rules) or code!=passcode or !gear_ok(gear):
		reject.rpc_id(id,DENY)
		return
	admit(id,nick,gear)
	sync_lobby()
	if stage in ["loading","field"]:begin_level.rpc_id(id,rules,warm,level)

func gear_ok(a:Array)->bool:
	return a.size()==3 and a[0] is int and a[1] is int and a[2] is int and a[0]>=0 and a[0]<K.NAMES.size() and a[1]>=0 and a[1]<3 and a[2]>=-1 and a[2]<K.NAMES.size()

func admit(id:int,nick:String,gear:Array)->void:
	var clean:=nick.strip_edges().replace("\n"," ").replace("\r"," ").left(16)
	if clean.is_empty():clean="Scout"
	var base:=clean
	var n:=1
	while people.values().any(func(info):return info.nick==clean):
		n+=1;clean=base.left(13)+" "+str(n)
	var side:=0
	if R.teamed(rules):
		var one:=people.values().filter(func(v):return v.team==1).size()
		side=1 if one*2<=people.size() else 2
	if rules.mode==4:side=2 if stage=="field" and !warm else 1
	people[id]={"nick":clean,"ready":id==1 and !rules.get("warmup",false),"team":side,"loaded":false,"kit":gear}
	var p=spawner.spawn([id,clean,gear[0],gear[1],gear[0] if gear[2]<0 else gear[2]])
	p.team=0 if warm else side
	p.last_seen=Time.get_ticks_msec()
	if stage=="field":p.hp=0;p.out=true

@rpc("authority","call_remote","reliable")
func reject(msg:String)->void:
	if msg.begins_with("The map versions differ"):msg="This room uses an older version of Ghillie Hunt. Everyone needs the same version."
	leave.call_deferred(msg)

func lost(id:int)->void:
	if !active or !is_host or !people.has(id):return
	if match_state and players.has(id):match_state.drop(players[id])
	if players.has(id):
		if is_instance_valid(players[id].mesh_body):players[id].mesh_body.queue_free()
		retired.append(players[id])
	players.erase(id);people.erase(id)
	# Wait for ENet to finish polling the whole batch of disconnects.
	if !departed:
		departed=true
		get_tree().create_timer(.083).timeout.connect(settle_departures)

func settle_departures()->void:
	departed=false
	for p in retired:
		if is_instance_valid(p):p.queue_free()
	retired.clear()
	if !active or !is_host:return
	if dedicated and people.is_empty() and stage!="lobby" and !warm:back_lobby()
	elif !people.is_empty():
		sync_lobby()
		if stage=="loading":check_loaded()
	check_count()

func leave(reason:String="")->void:
	if !active:return
	retired.clear();departed=false
	active=false
	if net:net.close()
	multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	for p in squad.get_children():p.queue_free()
	players.clear();people.clear();loaded=false;stage="home";match_state=null
	flight.rounds.clear();stones.flying.clear();last_cmds.clear();free_animals();latest_snapshot.clear()
	is_host=false;dedicated=false;warm=false;countdown=0;plates=[]
	closed.emit(reason)

func sync_lobby()->void:
	if !is_host:return
	for id in people:
		if id!=1:lobby_update.rpc_id(id,people,rules)
	lobby_changed.emit()

@rpc("authority","call_remote","reliable")
func lobby_update(list:Dictionary,config:Dictionary)->void:
	people=list;rules=config
	if match_state:match_state.rules=rules
	if stage=="connecting":stage="lobby";stage_changed.emit()
	lobby_changed.emit()

func ready_up(side:int,ready_status:bool)->void:
	if is_host:set_ready(local_id,side,ready_status)
	else:ask_ready.rpc_id(1,side,ready_status)

@rpc("any_peer","call_remote","reliable")
func ask_ready(side:int,ready_status:bool)->void:
	if is_host:set_ready(multiplayer.get_remote_sender_id(),side,ready_status)

func set_ready(id:int,side:int,ready_status:bool)->void:
	if !people.has(id) or !(stage=="lobby" or warm):return
	var info:Dictionary=people[id]
	if R.teamed(rules) and side in [1,2] and info.team!=side:
		if people.values().filter(func(a):return a.team==side).size()<rules.team_size:
			info.team=side
			if !warm:players[id].team=side
	info.ready=ready_status
	sync_lobby()
	# Being ready only informs the host, who alone starts a match. A dedicated
	# server has nobody to press Start, so there it takes everyone being ready.
	if !dedicated:return
	if warm:
		if here().size()>=2 and here().all(func(k):return people[k].ready):
			if countdown<=0 and stage=="field":begin_count()
		elif !ready_status:stop_count()
	elif people.size()>=2 and everyone_ready():start()

# Everyone who has the map open. Late joiners still loading are left out, so
# they never hold up the rest.
func here()->Array:
	return people.keys().filter(func(k):return people[k].loaded)
func begin_count()->void:
	tell_count.rpc(COUNT)
func stop_count()->void:
	if countdown>0:tell_count.rpc(0.)
@rpc("authority","call_local","reliable")
func tell_count(seconds:float)->void:
	var stopped:=countdown>0 and seconds<=0
	countdown=seconds
	effect.emit("count",[seconds,stopped])
# True in a room that a player hosts, false on a dedicated server.
func hosted()->bool:return people.has(1)
func check_count()->void:
	if is_host and warm and countdown>0 and here().size()<2:stop_count()
func tick_count()->void:
	if !warm or countdown<=0:return
	countdown=maxf(.001,countdown-H.DT)
	if is_host and countdown<=.001:begin_match()

func everyone_ready()->bool:
	return people.values().all(func(info):return info.ready)

func start()->void:
	if is_host and warm:
		if stage!="field":return
		if here().size()<2:effect.emit("note",["Waiting for another hunter to join" if people.size()<2 else "Waiting for another hunter to load"])
		elif countdown<=0:begin_count()
		return
	if !is_host or stage!="lobby" or people.is_empty():return
	level+=1
	for id in people:
		people[id].loaded=false
		players[id].team=people[id].team
	begin_level.rpc(rules,false,level)

# Opens the chosen map for practice. Machines that have it loaded reuse it.
func open_warmup()->void:
	if !is_host:return
	level+=1
	for id in people:
		people[id].ready=false;people[id].loaded=false
		players[id].collision_layer=0;players[id].hp=0;players[id].team=0
	warm=true
	sync_lobby()
	for id in people:
		if id!=1:begin_level.rpc_id(id,rules,true,level)
	begin_level(rules,true,level)

# The countdown ran out. Everybody stays on the map and starts again from new places.
func begin_match()->void:
	countdown=0
	if here().size()<2:stop_count();return
	before.clear()
	for p in players.values():
		if p.life>0:before[p.pid]=p.position
	for id in people:
		var p=players[id]
		p.team=2 if rules.mode==4 and !people[id].loaded else people[id].team
		p.hp=0;p.collision_layer=0;p.queued.clear()
	warm=false;plates=[]
	flight.rounds.clear();stones.flying.clear();last_cmds.clear()
	match_state=Match.new(rules,players,broadcast,deploy)
	start_round()
	before.clear()
	for id in here():
		if id!=1:enter_field.rpc_id(id,rules,false,[])
	if people.has(1) or dedicated:enter_field(rules,false,[])

# The host may change anything during warm-up. Only another map loads again.
func set_rules(config:Dictionary)->void:
	if !is_host or !(stage=="lobby" or warm):return
	var old:=rules
	rules=R.complete(config)
	stop_count()
	for id in people:
		people[id].ready=id==1 and !rules.warmup
		if R.teamed(rules):
			if people[id].team==0 or !R.teamed(old):
				people[id].team=0
				people[id].team=1 if people.values().filter(func(v):return v.team==1).size()<=people.values().filter(func(v):return v.team==2).size() else 2
		else:people[id].team=1 if rules.mode==4 else 0
	if !warm:
		for id in people:players[id].team=people[id].team
	if rules.warmup:
		if !warm or old.map!=rules.map or old.size!=rules.size or R.winter(old)!=R.winter(rules):open_warmup();return
		if match_state:
			match_state.rules=rules
			if old.hour!=rules.hour:match_state.day=randf_range(0,24) if rules.hour==24 else float(rules.hour)
	elif warm:
		close_warmup();return
	sync_lobby()
func close_warmup()->void:
	for id in people:
		people[id].loaded=false;players[id].collision_layer=0
	for id in people:
		if id!=1:results_done.rpc_id(id)
	results_done()
	sync_lobby()

@rpc("authority","call_local","reliable")
func begin_level(config:Dictionary,practice:bool,number:int)->void:
	rules=config;loaded=false;stage="loading";timeout=0
	warm=practice;level=number;countdown=0;plates=[]
	flight.rounds.clear();stones.flying.clear();latest_snapshot.clear()
	match_state=Match.new(rules,players,broadcast,deploy)
	if warm:match_state.phase="practice"
	stage_changed.emit()
	need_world.emit()

func world_ready(world)->void:
	land=world;loaded=true;H.enter(world)
	land.fauna.people=players;land.fauna.lead=is_host
	land.fauna.sky=func()->float:return match_state.day if match_state else 7.5
	if is_host:
		if warm:
			# The new collision shapes answer rays after a physics step.
			var number:=level
			for i in 2:await get_tree().physics_frame
			if !active or level!=number or stage!="loading":return
			plates=preload("res://scripts/world/targets.gd").layout(land)
		if !dedicated:people[1].loaded=true
		check_loaded()
	else:client_loaded.rpc_id(1,level)

@rpc("any_peer","call_remote","reliable")
func client_loaded(number:int)->void:
	var id:=multiplayer.get_remote_sender_id()
	# An answer about a map the host has since replaced does not count.
	if number!=level:return
	if !is_host or !people.has(id) or people[id].loaded or !(stage in ["field","loading"]):return
	people[id].loaded=true
	if stage=="field":
		var p=players[id]
		if rules.mode!=5 or match_state.phase in ["warmup","practice"]:deploy(p)
		elif match_state.phase=="live" and match_state.elapsed<30 and p.out and p.falls==0:deploy(p)
		enter_field.rpc_id(id,rules,warm,plates)
		if warm:
			sync_lobby()
			if countdown>0:tell_count.rpc_id(id,countdown)
		if match_state.phase=="warmup" and people.size()>=2:start_round()
	else:check_loaded()

func check_loaded()->void:
	if stage!="loading" or !loaded:return
	if warm:
		# Nobody waits for anybody in warm-up.
		for id in here():
			deploy(players[id])
			if id!=1:enter_field.rpc_id(id,rules,true,plates)
		enter_field(rules,true,plates)
		sync_lobby()
		return
	if !people.values().all(func(info):return info.loaded):return
	if people.size()>=2:start_round()
	else:
		for p in players.values():deploy(p)
	enter_field.rpc(rules,false,[])

func start_round()->void:
	flight.rounds.clear();stones.flying.clear()
	for id in people:players[id].out=!people[id].loaded
	match_state.tell=tell_one
	match_state.start()
	for id in people:
		if people[id].loaded:people[id].team=players[id].team
	sync_lobby()
	broadcast("note",[R.MODES[rules.mode].to_upper()+"   •   LIVE"])

@rpc("authority","call_local","reliable")
func enter_field(config:Dictionary,practice:bool,layout:Array)->void:
	if !is_host:
		rules=config
		# This also moves people from warm-up into the match.
		if warm!=practice or !match_state:match_state=Match.new(rules,players,broadcast,deploy)
		if practice:match_state.phase="practice"
		flight.rounds.clear();stones.flying.clear();latest_snapshot.clear()
	warm=practice;plates=layout;countdown=0
	stage="field";last_life=-1;last_cmds.clear()
	fresh.emit()
	stage_changed.emit()

func back_lobby()->void:
	if !is_host:return
	if rules.get("warmup",false):open_warmup();return
	for id in people:
		people[id].ready=id==1;people[id].loaded=false
		players[id].collision_layer=0
	if people.is_empty():results_done()
	else:
		results_done.rpc()
		sync_lobby()

@rpc("authority","call_local","reliable")
func results_done()->void:
	stage="lobby";loaded=false;match_state=null;warm=false;countdown=0;plates=[];free_animals();flight.rounds.clear();stones.flying.clear()
	stage_changed.emit()

# Hand the animals back to this machine when a match ends.
func free_animals()->void:
	if is_instance_valid(land) and land.fauna:land.fauna.people={};land.fauna.lead=true
	land=null;H.enter(null)

func deploy(p)->void:
	if warm:
		p.gun=people[p.pid].kit[1]
		p.deploy(land.spawn_point(0,players),rules)
		p.protection=2.
		return
	if rules.mode==4 and p.team==2 and rules.infect_gun>0:p.gun=rules.infect_gun-1
	elif rules.mode==5 and rules.br_gun>0:p.gun=rules.br_gun-1
	else:p.gun=people[p.pid].kit[1]
	p.deploy(place(p),rules)
	if rules.mode==5:p.protection=0

# At the start of a match nobody may appear where they stood in warm-up, or close
# to where anyone else did, because others may have been watching them.
func place(p)->Vector3:
	var side:int=p.team if R.teamed(rules) else 0
	if before.is_empty():return land.spawn_point(side,players)
	var best:=Vector3.ZERO
	var rank:=-INF
	for i in 4:
		var spot:Vector3=land.spawn_point(side,players)
		var value:=0.
		for pid in before:
			value-=maxf(0.,(45. if pid==p.pid else 25.)-spot.distance_to(before[pid]))
		for q in players.values():
			if q!=p and q.alive() and (q.team!=p.team or q.team==0):value-=2.*maxf(0.,50.-spot.distance_to(q.position))
		if value>rank:rank=value;best=spot
		if value==0.:break
	return best

func outfit(gear:Array)->void:
	kit=gear
	if is_host:change(1,gear)
	elif active:request_kit.rpc_id(1,gear)

@rpc("any_peer","call_remote","reliable")
func request_kit(gear:Array)->void:
	if is_host:change(multiplayer.get_remote_sender_id(),gear)

func change(id:int,gear:Array)->void:
	if !players.has(id) or !gear_ok(gear):return
	var p=players[id]
	if stage=="field" and !warm and ((rules.switch==1 and p.since_spawn>6) or (rules.switch==2 and p.since_shot<7)):
		if id==1:effect.emit("note",["Suit locked by match rules"])
		else:message.rpc_id(id,"note",["Suit locked by match rules"])
		return
	people[id].kit=gear
	p.suit=gear[0];p.wrap=p.suit if gear[2]<0 else gear[2]
	if warm or !(rules.mode==4 and p.team==2 and rules.infect_gun>0 or rules.mode==5 and rules.br_gun>0):
		p.gun=gear[1]
		p.magazine=p.full(rules) if warm else mini(p.magazine,p.full(rules))

func broadcast(kind:String,args:Array)->void:
	if match_state:match_state.witness(kind,args)
	if !dedicated:effect.emit(kind,args)
	for id in people:
		if id!=1 and people[id].loaded:message.rpc_id(id,kind,args)

@rpc("authority","call_remote","reliable",1)
func message(kind:String,args:Array)->void:effect.emit(kind,args)

func action(input:PackedFloat32Array)->void:
	var p=me()
	if p==null or !p.alive() or stage!="field" or match_state.phase=="over":return
	if last_life!=p.life:last_cmds.clear();last_life=p.life
	sequence+=1
	input[0]=sequence;input[1]=p.life
	if is_host:
		p.previous=p.position
		step_actor(p,input)
	else:
		p.predict(input,rules)
		if int(input[7])&H.FIRE and !p.glass and p.bolt<=0 and p.reload<=0 and p.magazine>0:
			p.bolt=K.rifles[p.gun].cycle
			effect.emit("predicted",[local_id,p.gun,p.eye_pos(),p.shot_dir(input)])
		last_cmds.append(input)
		if last_cmds.size()>3:last_cmds.pop_front()
		commands.rpc_id(1,last_cmds)

@rpc("any_peer","call_remote","unreliable_ordered",2)
func commands(cmds:Array)->void:
	if !is_host or stage!="field" or cmds.size()>3 or match_state.phase=="over":return
	var p=players.get(multiplayer.get_remote_sender_id())
	if p==null or !p.alive():return
	for cmd in cmds:
		if !(cmd is PackedFloat32Array) or cmd.size() not in [8,11]:continue
		if !is_finite(cmd[0]) or int(cmd[0])<=p.latest or cmd[1]!=p.life or p.queued.size()>=10:continue
		if !Vector3(cmd[2],cmd[3],cmd[4]).is_finite() or !Vector3(cmd[5],cmd[6],cmd[7]).is_finite():continue
		if absf(cmd[2])>1 or absf(cmd[3])>1 or absf(cmd[4])>1000 or absf(cmd[5])>1.55:continue
		if cmd[6]<0 or cmd[6]>2 or cmd[7]<0 or cmd[7]>511:continue
		if cmd.size()==11:
			if !(int(cmd[7])&H.FIRE) or !Vector3(cmd[8],cmd[9],cmd[10]).is_finite():continue
		p.latest=int(cmd[0]);p.queued.append(cmd);p.last_seen=Time.get_ticks_msec()

func step_actor(p,cmd:PackedFloat32Array)->void:
	p.move(cmd,rules)
	var bits:=int(cmd[7])
	var w=K.rifles[p.gun]
	if (bits&H.LOAD) and p.reload<=0 and p.magazine<p.full(rules):
		p.reload=w.reload_time
		broadcast("reload",[p.pid])
	if (bits&H.FIRE) and !p.glass and p.reload<=0 and p.bolt<=0 and p.magazine>0:
		p.magazine-=1;p.bolt=w.cycle;p.since_shot=0;p.protection=0
		if p.magazine==0:p.reload=w.reload_time
		var lag:float=0
		if p.pid!=1 and net.get_peer(p.pid):lag=net.get_peer(p.pid).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)*.0005
		var line:Vector3=p.shot_dir(cmd)
		var gust:=Air.at(rules,clock)
		var shot:=flight.launch(p,land.get_world_3d(),rules,lag,line,gust)
		land.fauna.noise(p.eye_pos(),75.)
		broadcast("shot",[p.pid,p.gun,p.eye_pos(),line,shot.id,gust])
	if (bits&H.THROW) and p.throw_wait<=0 and !p.aiming and !p.glass and p.reload<=0:
		p.throw_wait=Stone.WAIT
		var cast:Array=Stone.throw_line(p)
		stones.launch(p.pid,cast[0],cast[1])
		broadcast("stone",[p.pid,cast[0],cast[1]])

func stone_down(at:Vector3)->void:
	for id in ["startle","noise"]:
		if land.fauna.has_method(id):land.fauna.call(id,at,15.);break
	broadcast("stone_land",[at])

# How far the scope is turned up. Only used to decide who can see it glint.
func tune(level:int)->void:
	if is_host:set_optic(1,level)
	elif active:tune_scope.rpc_id(1,level)
@rpc("any_peer","call_remote","reliable")
func tune_scope(level:int)->void:
	if is_host:set_optic(multiplayer.get_remote_sender_id(),level)
func set_optic(id:int,level:int)->void:
	if players.has(id):players[id].optic=clampi(level,0,2)

# A spot for the sender's own side. The host passes it to nobody else.
func mark(at:Vector3)->void:
	if is_host:set_mark(1,at)
	elif active:spot_mark.rpc_id(1,at)
@rpc("any_peer","call_remote","reliable")
func spot_mark(at:Vector3)->void:
	if is_host:set_mark(multiplayer.get_remote_sender_id(),at)
func set_mark(id:int,at:Vector3)->void:
	var p=players.get(id)
	if stage!="field" or p==null or !p.alive() or !at.is_finite():return
	if ticks-p.marked<30 or at.distance_to(p.position)>600.:return
	p.marked=ticks
	for pid in people:
		var mate=players.get(pid)
		if mate==null or pid!=id and (p.team==0 or mate.team!=p.team):continue
		if pid==1:
			if !dedicated:effect.emit("mark",[id,at])
		elif people[pid].loaded:message.rpc_id(pid,"mark",[id,at])

func impact(projectile:Dictionary,d:Dictionary)->void:
	var target=d.collider
	var victim:int=0
	if target is H and match_state.phase in ["live","practice"]:
		var hp:int=target.hp
		match_state.round_id=projectile.id
		match_state.hurt(target,projectile.pid,projectile.vel.normalized()*3.8)
		if hp>target.hp:victim=target.pid
	if warm and target.has_meta("plate"):broadcast("plate",[target.get_meta("plate"),d.position,projectile.pid,projectile.vel.normalized()])
	land.fauna.noise(d.position,16.)
	broadcast("impact",[d.position,d.normal,projectile.pid,victim,projectile.id])

func simulate()->void:
	if !active:return
	if stage=="connecting":
		connect_time+=H.DT
		if connect_time>10:leave("Connection timed out. Check the host address.")
	tick_count()
	if stage=="loading" and is_host and !warm:
		timeout+=H.DT
		if timeout>90:
			back_lobby()
			broadcast("note",["A player did not finish loading"])
	if stage!="field" or departed:return
	ticks+=1
	clock+=H.DT
	Air.now=Air.at(rules,clock)
	if !is_host:
		match_state.left=maxf(0,match_state.left-H.DT)
		match_state.advance_clock(H.DT)
		if ticks%30==1 and net.get_peer(1):ping=net.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
		return
	if match_state.phase!="over":
		for p in players.values():
			if p.pid==1 or !p.alive():continue
			p.previous=p.position
			p.credit=minf(6,p.credit+1)
			while !p.queued.is_empty() and p.credit>=1:
				p.credit-=1
				step_actor(p,p.queued.pop_front())
			if Time.get_ticks_msec()-p.last_seen>260:
				p.move(PackedFloat32Array([p.command,p.life,0,0,p.yaw,p.pitch,p.stance,0]),rules)
			# The host sees guests between their uneven packets as smoothly as guests do.
			if p.position!=p.previous or p.velocity.is_zero_approx():p.remote_goal=p.position;p.target_velocity=p.velocity;p.remote_age=0.
		flight.advance(H.DT,impact)
		if !stones.flying.is_empty():stones.advance(H.DT,land.get_world_3d().direct_space_state,stone_down)
	match_state.tick(H.DT)
	if match_state.phase=="over" and match_state.left<=0:
		back_lobby();return
	if multiplayer.get_peers().is_empty():return
	if ticks%9==0:
		land.fauna.share()
		for id in people:
			if id==1 or !people[id].loaded:continue
			for part in land.fauna.parcels(id):herd.rpc_id(id,part)
	send_accum+=rules.rate
	if send_accum>=60:
		send_accum-=60
		var frames:Dictionary={}
		for p in players.values():frames[p.pid]=p.packet()
		for id in people:
			if id==1 or !people[id].loaded:continue
			var dest=players[id]
			var nearby:Dictionary={}
			for pid in frames:
				var mate=players[pid]
				if dest.out or dest.team==mate.team and dest.team!=0 or dest.position.distance_squared_to(mate.position)<90000 or ticks%12<3:nearby[pid]=frames[pid]
			# One packet must stay below the network's size limit, so a full room is
			# sent in parts of six hunters.
			var state:Array=match_state.snapshot()+[clock]
			var part:Dictionary={}
			for pid in nearby:
				part[pid]=nearby[pid]
				if part.size()==6:
					update.rpc_id(id,state,part);part={}
			if !part.is_empty() or nearby.is_empty():update.rpc_id(id,state,part)

@rpc("authority","call_remote","unreliable_ordered",3)
func update(info:Array,frames:Dictionary)->void:
	# Late packets from before the match, or after it, no longer apply.
	if stage!="field" or !match_state or (info[0]=="practice")!=warm:return
	clock=float(info.pop_back())+ping*.0005
	match_state.receive(info)
	for id in frames:
		if players.has(id):players[id].reconcile(frames[id],id==local_id,rules)

@rpc("authority","call_remote","unreliable_ordered",2)
func herd(data:PackedByteArray)->void:
	if stage=="field" and is_instance_valid(land):land.fauna.receive(data)

func _physics_process(_dt:float)->void:
	simulate()

# News that is meant for one player alone.
func tell_one(id:int,kind:String,args:Array)->void:
	if !people.has(id):return
	if id==1:
		if !dedicated:effect.emit(kind,args)
	elif people[id].loaded:tell_private.rpc_id(id,kind,args)
# On the same channel as entering the field, so it never arrives ahead of the match.
@rpc("authority","call_remote","reliable")
func tell_private(kind:String,args:Array)->void:effect.emit(kind,args)
