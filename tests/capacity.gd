extends SceneTree
# 16 separate ENet transports against the exported headless server.
# Test clients have fixed input vectors only. They never exist in the game.
const S=preload("res://scripts/networking/session.gd")
var links:Array=[]
var elapsed:int=0
var frames:int=0
var settled:=false
var shots:int=0
var exits:int=0
var checked:bool=false
var world
func _initialize()->void:run.call_deferred()
func make_link(i:int,pw:String):
	var net:=MultiplayerAPI.create_default_interface()
	var branch:=Node.new();branch.name="Client"+str(i)
	root.add_child(branch)
	set_multiplayer(net,branch.get_path())
	var room:=Node.new();room.name="GhillieHunt";branch.add_child(room)
	var s=S.new();s.name="Match";s.port=31947;room.add_child(s)
	s.effect.connect(func(k,_a):
		if k=="shot":shots+=1)
	s.closed.connect(func(msg):
		if i==0 and msg==S.DENY:checked=true
		elif !settled:exits+=1)
	s.need_world.connect(func():s.world_ready(world))
	if s.join_server("127.0.0.1","Seat %02d"%i,pw,[i%10,i%3,-1])!=OK:quit(1)
	return s
func run()->void:
	world=preload("res://scripts/world/valley.gd").new();root.add_child(world)
	await world.build(preload("res://resources/rules.gd").DEFAULT,false)
	make_link(0,"wrong")
	for i in 190:
		await physics_frame
		if checked:break
	if !checked:print("FAIL password rejection");quit(1);return
	print("PASS password rejection")
	await create_timer(.25).timeout
	for i in 16:
		links.append(make_link(i+1,"test"))
		await physics_frame
	physics_frame.connect(step)
func step()->void:
	if settled:return
	elapsed+=1
	if elapsed>1300 or exits:
		print("FAIL capacity ",exits," exits  ",links[0].stage," roster ",links[0].players.size()," received shots ",shots)
		quit(1);return
	if links.all(func(s):return s.stage=="lobby" and s.people.size()==16 and s.players.size()==16):
		for s in links:
			if !s.people[s.local_id].ready:s.ready_up(s.people[s.local_id].team,true)
	if !links.all(func(s):return s.stage=="field" and s.me()!=null and s.me().life>0):return
	frames+=1
	if frames in [60,180]:
		var got:=0.
		for s in links:got+=s.net.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)
		if frames==180:print("DATA the host sends %.0f kB/s, %.1f Mbit/s, for 16 guests"%[got/2000.,got*8./2000000.])
	for s in links:
		s.action(PackedFloat32Array([0,0,1,0,.34,.67,0,16 if frames==30 else 0]))
	if frames==183:
		var min_seq:int=999
		var delta:float=0
		for s in links:
			min_seq=mini(min_seq,s.me().command-s.me().buffer.size())
			delta=maxf(delta,absf(links[0].match_state.day-s.match_state.day))
		var good:bool=shots==256 and min_seq>130 and delta<.004
		print("PASS" if good else "FAIL"," 16 ENet peers on loopback, 256 shot deliveries expected, got ",shots,", oldest ACK ",min_seq,", clock spread hours ",delta)
		settled=true
		for s in links:s.leave()
		await create_timer(.2).timeout
		quit(0 if good else 1)
