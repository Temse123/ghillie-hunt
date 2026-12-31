extends SceneTree
const Session=preload("res://scripts/networking/session.gd")
const R=preload("res://resources/rules.gd")
const Map=preload("res://scripts/world/valley.gd")
var s=Session.new()
var server:bool
var fixtures:int=0
var ready_sent:bool=false
var ran:int=0
var received:int=0
var aligned:int=0
var guest_target:=Vector3(23.,51.,-24.)
var downs:int=0
var hits:int=0
var frames:int=0
var field
var mode:int=0
var began:int=0
func _initialize()->void:call_deferred("setup")
func setup()->void:
	server=OS.get_cmdline_user_args()[0]=="listen"
	s.name="Session";s.port=31949
	root.add_child(s)
	s.need_world.connect(level)
	s.effect.connect(func(k,_a):
		if k=="down":downs+=1
		if k=="impact" and _a[3]!=0:hits+=1
		if k=="shot":
			received+=1
			if s.rules.mode!=0 and _a[0]!=1 and _a[3].distance_to((guest_target-_a[2]).normalized())<.00001:
				aligned+=1)
	s.closed.connect(func(why):
		print("closed ",why)
		quit(0 if fixtures==6 else 1))
	if server:
		var r=R.DEFAULT.merged({"warmup":false},true)
		r.protect=0
		var ok=s.host("A","pass",r,[1,0,-1],false,true)
		print("LISTEN ",ok)
	else:print("JOIN ",s.join_server("127.0.0.1","B","pass",[4,1,2]))
	began=Time.get_ticks_msec()
	physics_frame.connect(frame)
func level()->void:
	field=Map.new()
	root.add_child(field)
	await field.build(s.rules,false)
	s.world_ready(field)
func frame()->void:
	frames+=1
	if Time.get_ticks_msec()-began>58000:
		print("TIMEOUT ",s.stage," ",fixtures," ",s.people)
		quit(1);return
	if s.stage=="lobby" and s.people.size()==2:
		if field and is_instance_valid(field):field.queue_free();field=null
		if fixtures>=6:
			if ran==0:return
			if aligned!=5:
				printerr("FAIL guest shoulder shots ",aligned)
				quit(1);return
			print("PASS ",fixtures," matches, ",received," shot events, ",aligned," guest shoulder shots")
			ran=0
			await create_timer(.34).timeout
			quit(0);return
		ran=0
		if !server and !ready_sent:
			ready_sent=true
			s.ready_up(2,true)
		if server and s.everyone_ready():
			s.rules.mode=fixtures
			s.sync_lobby()
			s.start()
	if s.stage=="field" and s.me()!=null:
		ready_sent=false
		ran+=1
		if s.rules.mode==0:
			if server and ran==1:
				for p in s.players.values():
					var z:=2.0 if p.pid==1 else -2.0
					p.position=Vector3(0,field.floor_at(0,z)+.01,z)
					p.velocity=Vector3.ZERO
			var angle:float=atan2(field.floor_at(0,-2)-field.floor_at(0,2)-.61,4)
			s.action(PackedFloat32Array([0,0,0,0,0,angle if server else .8,0,16 if ran==(45 if server else 22) else 0]))
		else:
			var cmd:=PackedFloat32Array([0,0,1,1,0,.8,0,17 if ran==25 else 1])
			if !server and ran==25:
				var to_target:Vector3=guest_target-s.me().eye_pos()
				cmd[4]=atan2(-to_target.x,-to_target.z)+.005
				cmd[5]=asin(to_target.normalized().y)
				cmd.append_array(PackedFloat32Array([guest_target.x,guest_target.y,guest_target.z]))
			s.action(cmd)
		if ran==68:
			print("mode ",s.rules.mode," stage ",s.match_state.phase," peer count ",s.players.size()," game clock ",s.match_state.left," confirmed ",s.me().command," shots ",received)
			if s.rules.mode==0:
				print("Damage events ",hits," downs ",downs," host score ",s.players[1].score)
				if hits!=1 or downs!=1 or s.players[1].score!=1:quit(1);return
			if s.players.size()!=2 or s.me().command<20 or received<(fixtures+1)*2:
				print("FAIL replication")
				quit(1);return
			# Guests follow the host's animals and never move them on their own.
			var fauna=field.fauna
			print("ANIMALS ",s.rules.mode," ",[1,10,22].map(func(i):return Vector3i(fauna.beasts[i].pos*2.)),fauna.flocks.slice(0,4).map(func(f):return [f.at,f.to]))
			if fauna.lead!=server or fauna.beasts.any(func(b):return !server and b.fresh):
				print("FAIL animals not shared")
				quit(1);return
			fixtures+=1
		if server and ran==94:s.back_lobby()
