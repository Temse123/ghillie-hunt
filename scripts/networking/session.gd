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
const Wire=preload("res://scripts/networking/wire.gd")
const PORT=29836
const DENY="The lobby is full or the room password is incorrect."
signal lobby_changed
signal stage_changed
signal need_world
signal closed(reason:String)
signal effect(kind:String,data:Array)
# The field starts over: entering it, or going from warm-up to the match.
signal fresh
# Somebody should look for the room with this code.
signal wanted(code:String)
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
var kit:Array=[0,0,-1,0]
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
# Share of packets that got lost, and seconds since the host was last heard.
var loss:float=0
var silence:float=0
# What the connecting page says.
var progress:String=""
# Ways to reach the host that are still to be tried, and the port to do it from.
var ways:Array=[]
var way_port:int=0
var way_time:float=10.
var seeking:bool=false
var room_code:String=""
# A closed room that still has goodbyes to deliver.
var parting:ENetMultiplayerPeer
var part_time:float=0
# Names this PC to the host, so a dropped player gets their place back.
var token:String=Crypto.new().generate_random_bytes(12).hex_encode()
var keys:Dictionary={}
var gone:Dictionary={}
# Left on purpose, so nobody waits for them.
var polite:Dictionary={}
var news:Array=[]
# Matches won since the room opened, by player token.
var trophies:Dictionary={}
var tallied:bool=false
var returning:int=0
var broke_at:int=0
var again:float=0
# The host's time on this PC, and how far behind it others are shown.
var offset:float=INF
var jitter:float=0
var delay:float=.07
var spoken:int=0
var loud:int=0
var loud_mark:int=0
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
	# Later in the same frame, so a goodbye from the host is read first.
	multiplayer.connection_failed.connect(next_way,CONNECT_DEFERRED)
	multiplayer.server_disconnected.connect(dropped,CONNECT_DEFERRED)
	multiplayer.peer_disconnected.connect(lost)

func make_pawn(data:Array)->Node:
	var p=Pawn.instantiate()
	p.pid=data[0];p.callsign=data[1];p.name="Hunter"+str(p.pid)
	p.collision_layer=0
	p.suit=data[2];p.gun=data[3];p.wrap=data[4];p.build=data[5]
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
	if parting:parting.close();parting=null
	rules=R.complete(config)
	is_host=true;passcode=code;username=name_in;kit=gear
	gone.clear();keys.clear();trophies.clear();room_code=""
	net=ENetMultiplayerPeer.new()
	if local:net.set_bind_ip("127.0.0.1")
	# A few more seats than players, so someone can come back before the old
	# connection has run out, or be told why they cannot join.
	var ok:=net.create_server(port,20,4)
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
	address=ip;room_code="";ways=[];way_port=0;way_time=10.;returning=0
	return dial(ip,port)

func dial(ip:String,to:int,from:int=0)->int:
	seeking=false
	net=ENetMultiplayerPeer.new()
	var ok:=net.create_client(ip,to,4,0,0,from)
	if ok!=OK and from!=0:ok=net.create_client(ip,to,4)
	if ok!=OK:return ok
	multiplayer.multiplayer_peer=net
	active=true;stage="connecting";connect_time=0;again=0
	progress="Getting your place back" if returning else "Connecting"
	stage_changed.emit()
	return OK

# Joining by room code. The address follows once the host has answered.
func seek(code:String,name_in:String,secret:String,gear:Array)->void:
	dedicated=false;is_host=false;passcode=secret;username=name_in;kit=gear
	room_code=code;ways=[];seeking=true;address="";connect_time=0
	active=true;stage="connecting"
	progress="Getting your place back" if returning else "Looking for the room"
	stage_changed.emit()
func meet(list:Array,from:int)->void:
	if !active or !seeking:return
	ways=list;way_port=from;way_time=7.
	if ways.is_empty():no_way("The host could not be reached from outside their network.")
	else:next_way()
func next_way()->void:
	if !active or is_host:return
	if ways.is_empty():
		if returning:again=3.;connect_time=0
		else:no_way("Found the room, but your networks would not let a direct connection through. Try again, or let someone else host." if !room_code.is_empty() else "Could not reach the host. Check the address, and that the host's port is open.")
		return
	hang_up()
	var w:Array=ways.pop_front()
	address=w[0]
	if dial(w[0],w[1],way_port)!=OK:next_way.call_deferred()
func no_way(why:String)->void:
	if returning:again=3.;seeking=false
	else:leave.call_deferred(why)
func hang_up()->void:
	if net:net.close()
	net=null
	multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()

# The connection broke without a goodbye. Try for a minute to get back in.
func dropped()->void:
	if !active or is_host:return
	if stage=="connecting" and returning==0:leave("The host closed the connection.");return
	var tries:=returning
	var back:=[room_code,address,port]
	clear_out()
	returning=tries+1
	if tries==0:broke_at=Time.get_ticks_msec()
	room_code=back[0];address=back[1];port=back[2]
	active=true;stage="connecting";connect_time=0;seeking=false;again=.5 if returning==1 else 3.
	progress="Connection lost. Getting your place back"
	stage_changed.emit()
func retry()->void:
	again=0;returning+=1
	if Time.get_ticks_msec()-broke_at>60000:leave("The connection to the host was lost.");return
	hang_up()
	if !room_code.is_empty():
		seek(room_code,username,passcode,kit)
		wanted.emit(room_code)
	else:
		ways=[];way_time=6.
		if dial(address,port)!=OK:again=3.

func handshake()->void:
	local_id=multiplayer.get_unique_id()
	hello.rpc_id(1,username,passcode,K.full(kit)+[R.NET_REV,token])

@rpc("any_peer","call_remote","reliable")
func hello(nick:String,code:String,gear:Array)->void:
	if !is_host:return
	var id:=multiplayer.get_remote_sender_id()
	if people.has(id):return
	if gear.size()!=6 or gear[4] is not int or gear[4]!=R.NET_REV or gear[5] is not String or gear[5].length()!=24:
		reject.rpc_id(id,"This room uses a different version of Ghillie Hunt. Get the same version as the host.")
		return
	var key:String=gear[5]
	gear=gear.slice(0,4)
	# Someone whose connection broke may be back before the host noticed.
	if code==passcode:
		for old in keys.keys():
			if keys[old]==key and old!=id:expel(old)
	if people.size()>=R.capacity(rules) or code!=passcode or !gear_ok(gear):
		reject.rpc_id(id,DENY)
		return
	keys[id]=key
	admit(id,nick,gear)
	welcome(id,key)
	sync_lobby()
	if stage in ["loading","field"]:begin_level.rpc_id(id,rules,warm,level)

func gear_ok(a:Array)->bool:
	return a.size() in [3,4] and (a.size()==3 or a[3] is int and Parts.valid(a[3])) and a[0] is int and a[1] is int and a[2] is int and a[0]>=0 and a[0]<K.NAMES.size() and a[1]>=0 and a[1]<3 and a[2]>=-2 and a[2]<K.NAMES.size()

func admit(id:int,nick:String,gear:Array)->void:
	gear=K.full(gear)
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
	people[id]={"nick":clean,"ready":id==1 and !rules.get("warmup",false),"team":side,"loaded":false,"kit":gear,"wins":trophies.get(keys.get(id,""),0)}
	var p=spawner.spawn([id,clean,gear[0],gear[1],K.wrapped(gear[0],gear[2]),gear[3]])
	p.team=0 if warm else side
	p.last_seen=Time.get_ticks_msec()
	if stage=="field":p.hp=0;p.out=true

# Points, falls and team of a player who came back to the same match.
func welcome(id:int,key:String)->void:
	var was:Dictionary=gone.get(key,{})
	gone.erase(key)
	if was.is_empty() or was.level!=level or warm or stage!="field":return
	var p=players[id]
	p.score=was.score;p.falls=was.falls;p.team=was.team
	people[id].team=was.team;people[id].back=was.alive and Time.get_ticks_msec()-was.time<60000
	broadcast("note",[people[id].nick+" is back"])

@rpc("authority","call_remote","reliable")
func reject(msg:String)->void:
	if msg.begins_with("The map versions differ"):msg="This room uses an older version of Ghillie Hunt. Everyone needs the same version."
	leave.call_deferred(msg)

func lost(id:int)->void:
	if !active or !is_host or !people.has(id):return
	if match_state and players.has(id):match_state.drop(players[id])
	if keys.has(id) and players.has(id) and stage=="field" and !warm:
		match_state.hold=0. if polite.has(id) else 35.
		news.append([people[id].nick,polite.has(id)])
		var q=players[id]
		gone[keys[id]]={"level":level,"score":q.score,"falls":q.falls,"team":q.team,"alive":q.alive() and !polite.has(id),"time":Time.get_ticks_msec()}
	keys.erase(id);polite.erase(id)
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
	# Nobody needs to hear about someone who is already back.
	for n in news:
		if people.values().any(func(info):return info.nick==n[0]):continue
		broadcast("note",[n[0]+(" left" if n[1] else " lost the connection")+("   •   Waiting for them" if !n[1] and people.size()<2 else "")])
	news.clear()
	check_count()

func leave(reason:String="")->void:
	if !active:return
	var farewell:=false
	if net and net.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		if is_host:
			for id in people:
				if id!=1:reject.rpc_id(id,"The host closed the room.");farewell=true
		elif stage!="connecting":say_bye.rpc_id(1);farewell=true
	# Closing at once would throw the message away with the connection.
	if farewell:
		if parting:parting.close()
		parting=net;part_time=.35;net=null
	clear_out()
	returning=0
	closed.emit(reason)

@rpc("any_peer","call_remote","reliable")
func say_bye()->void:
	if !is_host:return
	var id:=multiplayer.get_remote_sender_id()
	polite[id]=true
	expel.call_deferred(id)
func expel(id:int)->void:
	if !is_host or !active:return
	lost(id)
	if id in multiplayer.get_peers():(multiplayer as SceneMultiplayer).disconnect_peer(id)

func clear_out()->void:
	retired.clear();departed=false
	active=false;seeking=false;again=0;ways=[]
	offset=INF;jitter=0;delay=.07;silence=0;loss=0;ping=0
	keys.clear();gone.clear();polite.clear();news.clear()
	hang_up()
	for p in squad.get_children():p.queue_free()
	players.clear();people.clear();loaded=false;stage="home";match_state=null
	flight.rounds.clear();stones.flying.clear();last_cmds.clear();free_animals();latest_snapshot.clear()
	is_host=false;dedicated=false;warm=false;countdown=0;plates=[]

func sync_lobby()->void:
	if !is_host:return
	for id in people:
		if id!=1:lobby_update.rpc_id(id,people,rules)
	lobby_changed.emit()

@rpc("authority","call_remote","reliable")
func lobby_update(list:Dictionary,config:Dictionary)->void:
	people=list;rules=config;returning=0;silence=0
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
	if info.ready==ready_status and (info.team==side or !R.teamed(rules)):return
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
	level+=1;gone.clear()
	for id in people:
		people[id].loaded=false
		players[id].team=people[id].team
	begin_level.rpc(rules,false,level)

# Opens the chosen map for practice. Machines that have it loaded reuse it.
func open_warmup()->void:
	if !is_host:return
	level+=1;gone.clear()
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
		p.hp=0;p.collision_layer=0;p.queued.clear();p.seen.clear()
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
		elif match_state.phase=="live" and (match_state.elapsed<30 and p.out and p.falls==0 or people[id].get("back",false)):deploy(p)
		people[id].erase("back")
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
	tallied=false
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
	stage="field";last_life=-1;last_cmds.clear();silence=0
	fresh.emit()
	stage_changed.emit()

func tally()->void:
	var any:=false
	for id in people:
		var p=players.get(id)
		if p==null or match_state.result not in [p.callsign+" wins",R.team(rules.mode,p.team)+" wins" if p.team else ""]:continue
		any=true
		people[id].wins=people[id].get("wins",0)+1
		if keys.has(id):trophies[keys[id]]=people[id].wins
	if any:sync_lobby()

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
		p.gun=people[p.pid].kit[1];p.build=people[p.pid].kit[3]
		p.deploy(land.spawn_point(0,players),rules)
		p.protection=2.
		return
	p.build=0
	if rules.mode==4 and p.team==2 and rules.infect_gun>0:p.gun=rules.infect_gun-1
	elif rules.mode==5 and rules.br_gun>0:p.gun=rules.br_gun-1
	else:p.gun=people[p.pid].kit[1];p.build=people[p.pid].kit[3]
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
	gear=K.full(gear)
	people[id].kit=gear
	p.suit=gear[0];p.wrap=K.wrapped(gear[0],gear[2])
	if warm or !(rules.mode==4 and p.team==2 and rules.infect_gun>0 or rules.mode==5 and rules.br_gun>0):
		p.gun=gear[1];p.build=gear[3]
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
			p.bolt=p.arm().cycle
			effect.emit("predicted",[local_id,p.gun,p.eye_pos(),p.shot_dir(input),0,Vector3.ZERO,p.build])
		last_cmds.append(input)
		if last_cmds.size()>4:last_cmds.pop_front()
		commands.rpc_id(1,last_cmds,view_time())

@rpc("any_peer","call_remote","unreliable_ordered",2)
func commands(cmds:Array,saw:float)->void:
	if !is_host or stage!="field" or cmds.size()>4 or !is_finite(saw) or match_state.phase=="over":return
	var p=players.get(multiplayer.get_remote_sender_id())
	if p==null or !p.alive():return
	for i in cmds.size():
		var cmd=cmds[i]
		if !(cmd is PackedFloat32Array) or cmd.size() not in [8,11]:continue
		if !is_finite(cmd[0]) or int(cmd[0])<=p.latest or cmd[1]!=p.life or p.queued.size()>=10:continue
		if !Vector3(cmd[2],cmd[3],cmd[4]).is_finite() or !Vector3(cmd[5],cmd[6],cmd[7]).is_finite():continue
		if absf(cmd[2])>1 or absf(cmd[3])>1 or absf(cmd[4])>1000 or absf(cmd[5])>1.55:continue
		if cmd[6]<0 or cmd[6]>2 or cmd[7]<0 or cmd[7]>511:continue
		if cmd.size()==11:
			if !(int(cmd[7])&H.FIRE) or !Vector3(cmd[8],cmd[9],cmd[10]).is_finite():continue
		p.latest=int(cmd[0]);p.queued.append(cmd);p.seen.append(saw-(cmds.size()-1-i)*H.DT);p.last_seen=Time.get_ticks_msec()

func step_actor(p,cmd:PackedFloat32Array,saw:float=-1.)->void:
	p.move(cmd,rules)
	var bits:=int(cmd[7])
	var w:FieldRifle=p.arm()
	if (bits&H.LOAD) and p.reload<=0 and p.magazine<p.full(rules):
		p.reload=w.reload_time
		broadcast("reload",[p.pid])
	if (bits&H.FIRE) and !p.glass and p.reload<=0 and p.bolt<=0 and p.magazine>0:
		p.magazine-=1;p.bolt=w.cycle;p.since_shot=0;p.protection=0
		if p.magazine==0:p.reload=w.reload_time
		# How late the shooter saw the others. The round makes up for it.
		var lag:float=clampf(clock-saw,0.,Shots.REWIND) if p.pid!=1 and saw>=0. else 0.
		var line:Vector3=p.shot_dir(cmd)
		var gust:=Air.at(rules,clock)
		var shot:=flight.launch(p,land.get_world_3d(),rules,lag,line,gust)
		land.fauna.noise(p.eye_pos(),w.noise)
		broadcast("shot",[p.pid,p.gun,p.eye_pos(),line,shot.id,gust,p.build])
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
		if again>0:
			again-=H.DT
			if again<=0:retry()
		elif !seeking and net and connect_time>way_time:
			connect_time=0
			next_way()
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
		silence+=H.DT
		if ticks%30==1 and net.get_peer(1):
			ping=net.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
			loss=net.get_peer(1).get_statistic(ENetPacketPeer.PEER_PACKET_LOSS)/float(ENetPacketPeer.PACKET_LOSS_SCALE)
			if me():me().lag=ping
		if silence>10.:dropped.call_deferred()
		return
	if match_state.phase!="over":
		for p in players.values():
			if p.pid==1 or !p.alive():continue
			p.previous=p.position
			p.credit=minf(6,p.credit+1)
			while !p.queued.is_empty() and p.credit>=1:
				p.credit-=1
				step_actor(p,p.queued.pop_front(),p.seen.pop_front() if !p.seen.is_empty() else -1.)
			if Time.get_ticks_msec()-p.last_seen>260:
				p.move(PackedFloat32Array([p.command,p.life,0,0,p.yaw,p.pitch,p.stance,0]),rules)
			# The host sees guests between their uneven packets as smoothly as guests do.
			if p.position!=p.previous or p.velocity.is_zero_approx():p.remote_goal=p.position;p.target_velocity=p.velocity;p.remote_age=0.
		for p in players.values():
			if p.alive():p.remember(clock)
		flight.clock=clock;flight.people=players
		flight.advance(H.DT,impact)
		if !stones.flying.is_empty():stones.advance(H.DT,land.get_world_3d().direct_space_state,stone_down)
	match_state.tick(H.DT)
	if match_state.phase=="over" and !tallied:tallied=true;tally()
	if match_state.phase=="over" and match_state.left<=0:
		back_lobby();return
	if multiplayer.get_peers().is_empty():return
	if ticks%30==1:
		for id in people:
			if id!=1 and net.get_peer(id):players[id].lag=net.get_peer(id).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)
	if ticks%9==0:
		land.fauna.share()
		for id in people:
			if id==1 or !people[id].loaded:continue
			for part in land.fauna.parcels(id):herd.rpc_id(id,part)
	send_accum+=rules.rate
	if send_accum>=60:
		send_accum-=60
		spoken+=1
		var frames:Dictionary={}
		for p in players.values():
			var small:=PackedByteArray()
			Wire.pack(small,p)
			frames[p.pid]=small
		# The state of the match goes along when it changed, a few times over in
		# case a packet is lost, and twice a second anyway.
		var state:Array=match_state.snapshot()
		var mark_now:=hash([state[0],state[3],state[4],state[5],state[6],state[7],state[8]])
		if mark_now!=loud_mark:loud_mark=mark_now;loud=4
		var tell:=loud>0 or spoken%maxi(1,int(rules.rate)/2)==0
		loud-=1
		for id in people:
			if id==1 or !people[id].loaded:continue
			var dest=players[id]
			var others:=PackedByteArray()
			var info:Array=state if tell else []
			var own:PackedFloat32Array=dest.packet()
			var count:=0
			for pid in frames:
				if pid==id:continue
				var mate=players[pid]
				if dest.out or dest.team==mate.team and dest.team!=0 or dest.position.distance_squared_to(mate.position)<90000 or spoken%4==0:
					others.append_array(frames[pid]);count+=1
					# One packet must stay below the network's size limit.
					if count==10:
						update.rpc_id(id,clock,info,own,others)
						others=PackedByteArray();info=[];own=PackedFloat32Array();count=0
			if count>0 or !own.is_empty():update.rpc_id(id,clock,info,own,others)

@rpc("authority","call_remote","unreliable_ordered",3)
func update(time:float,info:Array,own:PackedFloat32Array,others:PackedByteArray)->void:
	# Late packets from before the match, or after it, no longer apply.
	if stage!="field" or !match_state or !info.is_empty() and (info[0]=="practice")!=warm:return
	silence=0
	var now:=time+ping*.0005
	clock=now if absf(now-clock)>.25 else lerpf(clock,now,.1)
	listen(time)
	if !info.is_empty():match_state.receive(info)
	var mine=me()
	if mine and own.size()==41:mine.reconcile(own,true,rules)
	var all:=Wire.unpack(others)
	for id in all:
		if id==local_id or !players.has(id):continue
		var p=players[id]
		p.reconcile(all[id],false,rules)
		p.lag=int(all[id][39])
		if p.alive():p.chart(time)

# Others are shown as far in the past as this connection needs for two reports to
# be at hand: little on a good line, more when packets arrive unevenly.
func listen(time:float)->void:
	var late:=time-Time.get_ticks_usec()*.000001
	if absf(late-offset)>.4 or offset==INF:offset=late;jitter=.004
	else:
		jitter=lerpf(jitter,absf(late-offset),.06)
		offset=lerpf(offset,late,.04)
	var need:=clampf(1.6/maxf(10.,rules.rate)+jitter*2.5,.03,.2)
	delay=move_toward(delay,need,.004 if need>delay else .001)
func view_time()->float:
	return -1. if is_host or offset==INF else Time.get_ticks_usec()*.000001+offset-delay

@rpc("authority","call_remote","unreliable_ordered",2)
func herd(data:PackedByteArray)->void:
	if stage=="field" and is_instance_valid(land):land.fauna.receive(data)

func _physics_process(_dt:float)->void:
	simulate()
	if parting:
		part_time-=_dt
		if part_time<=0 or parting.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:parting.close();parting=null
		else:parting.poll()

# News that is meant for one player alone.
func tell_one(id:int,kind:String,args:Array)->void:
	if !people.has(id):return
	if id==1:
		if !dedicated:effect.emit(kind,args)
	elif people[id].loaded:tell_private.rpc_id(id,kind,args)
# On the same channel as entering the field, so it never arrives ahead of the match.
@rpc("authority","call_remote","reliable")
func tell_private(kind:String,args:Array)->void:effect.emit(kind,args)
