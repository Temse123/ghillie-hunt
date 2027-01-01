extends SceneTree
# Joining by room code, smooth rivals, and getting back in after a lost
# connection. Needs tests/helpers.py. One copy with -- --host, one without.
const Room=preload("res://scripts/networking/room.gd")
const Wire=preload("res://scripts/networking/wire.gd")
const Shots=preload("res://scripts/combat/flight.gd")
var g
var bad:=0
func check(ok:bool,label:String)->void:
	if ok:print("ok   ",label)
	else:bad+=1;printerr("FAIL ",label)
func until(test:Callable,label:String,ms:int=40000)->bool:
	var limit:=Time.get_ticks_msec()+ms
	while !test.call():
		if Time.get_ticks_msec()>limit:check(false,label);quit(1);return false
		await process_frame
	check(true,label);return true
func _initialize()->void:run.call_deferred()
func basics()->void:
	check(Room.tidy("abcd-efgh")=="ABCDEFGH" and Room.tidy("10.0.0.1")=="" and Room.tidy("ABCD")=="","codes")
	var a:=Room.new();var b:=Room.new()
	a.use_code("ABCDEFGH");b.use_code("ABCDEFGJ")
	var s:=a.seal({"k":"knock","out":["1.2.3.4",5]})
	check(a.unseal(s).get("k")=="knock" and b.unseal(s).is_empty() and a.unseal(s.left(-8)+"AAAAAAA=").is_empty(),"only the code opens a message")
	a.free();b.free()
	var p=load("res://scenes/hunter.tscn").instantiate();root.add_child(p)
	p.pid=1723456789;p.position=Vector3(-211.37,18.222,140.5);p.velocity=Vector3(5.5,-9.,-3.2);p.yaw=3.1;p.pitch=-.7;p.life=7;p.stance=2;p.posture=1.6;p.reload=2.3;p.bolt=.9;p.team=2;p.hp=1;p.score=31;p.falls=4;p.slope=-.4;p.optic=2;p.glass=true;p.breath=-.2;p.suit=23;p.wrap=40;p.gun=2;p.lag=80
	var bytes:=PackedByteArray();Wire.pack(bytes,p);Wire.pack(bytes,p)
	var got:PackedFloat32Array=Wire.unpack(bytes).get(p.pid,PackedFloat32Array())
	var want:PackedFloat32Array=p.packet()
	var worst:=0.
	for i in 39:
		if i!=1:worst=maxf(worst,absf(got[i]-want[i]))
	check(bytes.size()==2*Wire.SIZE and worst<.012,"small packets keep the values, worst %.4f"%worst)
	p.track=[];p.hp=1;p.velocity=Vector3(5,0,0)
	for i in 4:p.position=Vector3(i*.5,0,0);p.chart(10.+i*.1)
	p.follow(10.15);check(absf(p.visual.x-.75)<.01,"drawn between two reports")
	p.trace=[];for i in 20:p.position=Vector3(i*.1,0,0);p.remember(20.+i/60.)
	check(absf(p.recall(20.+10/60.)[0].x-1.)<.01,"the host remembers")
	var hit:=Shots.capsule(Vector3(0,1,-5),Vector3(0,1,5),Vector3.ZERO,1.8,.35)
	check(!hit.is_empty() and absf(hit[0].z+.35)<.001 and Shots.capsule(Vector3(.4,1,-5),Vector3(.4,1,5),Vector3.ZERO,1.8,.35).is_empty(),"body shape")
	p.queue_free()
func press(label:String)->void:
	for b in g.menu.find_children("*","Button",true,false):
		if b.text.to_upper()==label:b.pressed.emit();return
	check(false,"button "+label)
func rival():
	for p in g.session.players.values():
		if p!=g.session.me():return p
func run()->void:
	var hosting:=OS.get_cmdline_user_args().has("--host")
	Room.board="http://127.0.0.1:18080";Room.mirrors=[["127.0.0.1",13478]]
	if hosting:await basics()
	g=load("res://scenes/range.tscn").instantiate();g.probing=true
	root.add_child(g)
	if !await until(func():return g.menu and g.menu.screen=="home","menu"):return
	g.set_process_input(false)
	var s=g.session
	s.port=31940;g.room.own="ABCDEFGH"
	if hosting:
		g.cfg.values.port=s.port;g.cfg.values.online=true;g.cfg.values.name="Host"
		g.menu.rules=g.R.DEFAULT.merged({"warmup":false,"mode":0,"respawn":1.},true)
		g.menu.host_menu()
		press("CREATE LOBBY")
		if !await until(func():return s.is_host and s.stage=="lobby","the lobby opens",8000):return
		check(g.room.outside==["127.0.0.1",31940],"sees its own address")
	else:
		await create_timer(3.).timeout
		g.menu.join_menu()
		for e in g.menu.find_children("*","LineEdit",true,false):
			if e.placeholder_text=="ABCD-EFGH":e.text="abcd efgh"
		press("CONNECT")
	if !await until(func():return s.stage=="lobby" and s.people.size()==2,"both in the lobby"):return
	if hosting:
		if !await until(func():return g.room.state=="ready" and is_instance_valid(g.menu.code_label) and g.menu.code_label.visible and g.menu.code_label.text=="ABCD-EFGH","the lobby shows the code",5000):return
		if !await until(func():return s.everyone_ready(),"ready"):return
		s.start()
	else:s.ready_up(0,true)
	if !await until(func():return s.stage=="field" and s.me() and rival() and s.match_state.phase=="live","match",60000):return
	if hosting:
		var q=rival();q.score=3;q.falls=1
		var old:int=q.pid
		if !await until(func():return !s.people.has(old),"guest is gone",20000):return
		if !await until(func():return s.people.size()==2 and rival() and rival().alive(),"guest is back",40000):return
		check(rival().score==3 and rival().falls==1,"with the same score")
		check(s.match_state.phase=="live","the match went on")
		await create_timer(3.).timeout
		s.leave()
	else:
		await create_timer(2.).timeout
		check(s.me().score==3,"score arrives")
		# The line goes dead: nothing is sent or received any more.
		multiplayer_poll=false
		if !await until(func():return s.stage=="connecting","notices the break",15000):return
		multiplayer_poll=true
		if !await until(func():return s.stage=="field" and s.me() and s.me().alive(),"back in the match",40000):return
		if !await until(func():return s.stage=="home","host closes the room",20000):return
		check(g.menu.find_children("*","Label",true,false).any(func(l):return l.text.contains("closed the room")),"and says so")
	await create_timer(.5).timeout
	print("ROOMS ",bad," failed");quit(mini(bad,1))
