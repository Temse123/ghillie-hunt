extends SceneTree
# Stalk over the network: the full game as host and light guests in one process.
# Contracts, crows and medals must reach the right people, and nobody else.
# Options after --: --port=31962
var g
var s
var heard:={}
var bad:=0
var port:=31962
func _initialize()->void:run.call_deferred()
func check(ok:bool,what:String)->void:
	print("ok    " if ok else "FAIL  ",what)
	if !ok:bad+=1
func until(test:Callable,ms:int=15000)->bool:
	var limit:=Time.get_ticks_msec()+ms
	while !test.call():
		if Time.get_ticks_msec()>limit:return false
		await process_frame
	return true
func seat(nick:String):
	var branch:=SubViewport.new()
	branch.name="Seat"+nick;branch.own_world_3d=true
	branch.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(branch)
	set_multiplayer(MultiplayerAPI.create_default_interface(),branch.get_path())
	var room:=Node.new();room.name="GhillieHunt";branch.add_child(room)
	var q=preload("res://scripts/networking/session.gd").new()
	q.name="Match";q.port=port
	room.add_child(q);listen(q)
	q.need_world.connect(func():
		while !g.field or !g.field.built:await process_frame
		q.world_ready(g.field))
	assert(q.join_server("127.0.0.1",nick,"",[1,0,-1])==OK)
	return q
func listen(q)->void:
	heard[q]=[]
	q.effect.connect(func(kind,a):heard[q].append([kind,a,q.stage=="field" and !q.warm]))
func said(q,kind:String)->Array:return heard[q].filter(func(e):return e[0]==kind)
func live(q)->bool:return q.stage=="field" and !q.warm and q.match_state.phase=="live" and q.me()!=null and q.me().alive()
func target(q)->int:
	var all:=said(q,"contract")
	return all.back()[1][0] if all else 0
# Everybody knows exactly the target the host has for them.
func agreed(list:Array)->bool:
	return list.all(func(q):return target(q)==s.match_state.ring.held.get(q.local_id,{"target":-1}).target and target(q) not in [0,q.local_id])
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="):port=int(a.get_slice("=",1))
	g=load("res://scenes/range.tscn").instantiate();g.probing=true;root.add_child(g)
	while !g.menu or g.menu.screen!="home":await process_frame
	g.set_process_input(false)
	s=g.session;s.port=port;listen(s)
	check(g.R.DEFAULT.mode==6,"Stalk is the default")
	var r:Dictionary=g.R.DEFAULT.merged({"protect":0,"respawn":2.,"restless":12},true)
	# As saved by an older version.
	for id in ["wind","signs","glint"]:r.erase(id)
	assert(s.host("Host","",r,[0,0,-1],false,true)==OK)
	var a=seat("Ann")
	check(await until(func():return s.stage=="field" and a.stage=="field" and a.me() and a.me().life>0),"two in warm-up")
	check(s.rules.signs and a.rules.wind==1,"missing rules are filled in for all")
	g.menu.resume();s.start()
	check(await until(func():return live(s) and live(a),9000),"a two-player match starts")
	check(await until(func():return target(s)==a.local_id and target(a)==1,2000),"a clean duel")
	check(heard[a].filter(func(e):return e[0]=="contract").all(func(e):return e[2]),"orders come after the match does")
	check(await until(func():return said(a,"contract").back()[1][1]>=0,6000),"with a sector soon after")
	var notes=g.hud.get_children().filter(func(c):return c is FieldNotes)[0]
	check(notes.target==a.local_id and notes.sector>=0,"on the host's own notes too")
	# Someone comes in late, and two more.
	var b=seat("Ben");var c=seat("Cat");var d=seat("Dan")
	check(await until(func():return [b,c,d].all(live),9000),"three join a running match")
	check(await until(func():return agreed([s,a,b,c,d]),2000),"five hold one ring")
	var victim:int=target(a)
	s.players[victim].protection=0
	s.match_state.hurt(s.players[victim],a.local_id,Vector3.ZERO)
	check(s.players[a.local_id].score==3,"a contract scores three")
	check(await until(func():return said(a,"paid").size()==1 and a.me().score==3,2000) and [s,b,c,d].all(func(q):return said(q,"paid").is_empty()),"and only its owner is told")
	check(await until(func():return s.players[victim].alive() and agreed([s,a,b,c,d]),6000),"everybody hunts again after the respawn")
	b.leave()
	check(await until(func():return s.players.size()==4 and agreed([s,a,c,d]),4000),"the ring closes behind someone who leaves")
	# Crows over a hunter who fires and stays, seen by those near.
	var pawn=s.players[a.local_id];var far=s.players[c.local_id]
	pawn.position=Vector3(-90,g.field.floor_at(-90,0)+1.,0)
	for q in s.players.values():q.position=pawn.position+Vector3(5,0,0) if q!=pawn else q.position
	far.position=Vector3(95,g.field.floor_at(95,0)+1.,0)
	s.broadcast("shot",[a.local_id,0,pawn.eye_pos(),Vector3.FORWARD,9999,Vector3.ZERO])
	check(await until(func():far.position=Vector3(95,g.field.floor_at(95,0)+1.,0);return said(a,"restless").size()==1,9000) and said(d,"restless").is_empty(),"the one who fired is warned")
	check(await until(func():far.position=Vector3(95,g.field.floor_at(95,0)+1.,0);return said(a,"crows").size()==1 and said(d,"crows").size()==1,9000) and said(c,"crows").is_empty(),"crows for those near, not for the far one")
	check(notes.crows.has(a.local_id),"and on the host's screen")
	pawn.position+=Vector3(20,1,0)
	check(await until(func():return said(a,"crows").size()==2 and !said(d,"crows").back()[1][2],3000) and notes.crows.is_empty(),"moving on ends them")
	# A client cannot send orders.
	a.tell_private.rpc_id(1,"contract",[1,0,0]);await create_timer(.2).timeout
	check(target(s)!=1,"a client cannot hand out contracts")
	s.match_state.finish("Draw")
	check(await until(func():return said(a,"debrief").size()==1,2000) and said(a,"debrief")[0][1][0].has(a.local_id),"the card arrives")
	await create_timer(.3).timeout
	s.match_state.left=.1
	check(await until(func():return s.warm and a.warm and s.stage=="field" and a.stage=="field",9000) and notes.target==0,"back to warm-up with clean notes")
	print("ORDERS checks failed ",bad)
	for q in [a,c,d,s]:q.leave()
	g.sound.shutdown();await create_timer(.2).timeout
	g.quit_game()
	if bad:quit(1)
