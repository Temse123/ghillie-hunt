extends SceneTree
# The shot in the real mix: which take plays, how loud, from where, and when.
const Sound=preload("res://scripts/audio/sound.gd")
const Rifle=preload("res://resources/kit.gd")
var audio=Sound.new()
var tap:=AudioEffectCapture.new()
var failures:=0
var energy:=0.
func _initialize()->void:run.call_deferred()
func expect(good:bool,what:String)->void:
	if !good:failures+=1;printerr("FAIL ",what)
func quiet()->void:
	for v in audio.pool+audio.echoes+audio.close:v.stop();v.stream=null
	audio.strokes.clear();audio.loads.clear()
func title(v)->String:return v.stream.resource_path.get_file().trim_suffix(".wav") if v.stream else ""
func playing(list:Array)->Array:return list.filter(func(v):return v.stream!=null).map(title)
func has(list:Array,start:String)->bool:return playing(list).any(func(n):return n.begins_with(start))
# Peak of each speaker, straight out of the limiter.
func listen(time:float,cue:Callable)->Vector2:
	await create_timer(.15).timeout
	tap.clear_buffer();cue.call()
	await create_timer(time).timeout
	var peak:=Vector2.ZERO
	energy=0.
	for f in tap.get_buffer(tap.get_frames_available()):
		peak=peak.max(f.abs());energy+=f.length_squared()
	energy=sqrt(energy)
	quiet()
	return peak
func run()->void:
	root.add_child(audio)
	var ear:=Camera3D.new();root.add_child(ear);ear.current=true
	tap.buffer_length=2.
	AudioServer.add_bus_effect(0,tap)
	var full:={"master":1.,"weapons":1.,"movement":1.,"ambience":1.,"ui":1.,"rifle_set":0}
	audio.volume(full)
	await create_timer(.2).timeout
	for gun in 3:
		var own:Vector2=await listen(.3,func():audio.fire(Vector3(0,0,-.4),Vector3.ZERO,gun,true))
		print("Rifle ",gun," own peak at full volume ",own)
		expect(minf(own.x,own.y)>.27 and maxf(own.x,own.y)<=.95,"own shot level %s"%own)
	# The level falls with every step back but stays above the air at 300 m.
	var last:=999.
	for d in [15.,34.,60.,95.,150.,195.,300.]:
		var p:Vector2=await listen(.3,func():audio.fire(Vector3(0,0,-d),Vector3.ZERO,0))
		var top:=maxf(p.x,p.y)
		print("Another rifle at ",d," m peak ",snappedf(top,.001))
		expect(energy<last*1.18 and top>.03,"level at %d m %s"%[d,p]);last=energy
	for side in [-1.,1.]:
		var p:Vector2=await listen(.3,func():audio.fire(Vector3(140.*side,0,-40),Vector3.ZERO,0))
		var far_side:=p.x if side>0. else p.y;var near_side:=p.y if side>0. else p.x
		print("From the ",("right" if side>0. else "left")," left/right ",p)
		expect(near_side>far_side*2.2,"direction %s"%p)
	# Takes: never the same one twice running, and the right one for the distance.
	var before:=""
	var seen:={}
	for i in 24:
		audio.fire(Vector3.ZERO,Vector3.ZERO,1,true)
		var now:String=playing(audio.close).filter(func(n):return n.begins_with("report1"))[0]
		expect(now!=before,"the same shot twice");before=now;seen[now]=true;quiet()
	expect(seen.size()==3,"three takes")
	for pair in [[20.,"report2"],[70.,"mid2"],[150.,"far2"],[260.,"dist2"]]:
		audio.fire(Vector3.FORWARD*pair[0],Vector3.ZERO,2)
		expect(has(audio.pool,pair[1]) and has(audio.echoes,"tail_"),"take at %d m"%pair[0]);quiet()
	# A suppressor is quieter in the hands and all but gone across the valley. A brake is never quieter.
	await create_timer(1.6).timeout
	quiet()
	for gun in 3:
		var tops:=[]
		for muzzle in 3:
			# The takes differ in peak, so this compares the energy of four shots. At full volume the limiter holds the loudest down.
			var sum:=0.
			for turn in 4:
				await listen(.3,func():audio.fire(Vector3(0,0,-.4),Vector3.ZERO,gun,true,muzzle))
				sum+=energy*.25
			tops.append(sum)
		print("Rifle ",gun," own energy: plain, suppressed, braked ",tops)
		expect(tops[1]<tops[0]*.72 and tops[2]>tops[0]*.88,"muzzle devices %s"%[tops])
	for d in [40.,150.]:
		var plain:Vector2=await listen(.3,func():audio.fire(Vector3(0,0,-d),Vector3.ZERO,0))
		var hushed:Vector2=await listen(.3,func():audio.fire(Vector3(0,0,-d),Vector3.ZERO,0,false,1))
		print("At ",d," m plain ",plain.x," suppressed ",hushed.x)
		expect(hushed.x<plain.x*(.45 if d<100. else .2),"suppressed at %d m"%d)
	quiet();audio.reload_at(Vector3.ZERO,0,true,Rifle.rifles[0].reload_time*.8)
	expect(playing(audio.close)==["reload0"] and audio.close[audio.close_at].pitch_scale>1.2,"a quicker magazine change")
	# The bolt follows the hands, and a magazine change with the bolt back does not close it twice.
	for gun in 3:
		var cycle:float=Rifle.rifles[gun].cycle
		var clip:float=audio.bank["bolt%d"%gun].get_length()
		expect(absf(audio.CYCLE_MADE[gun]-cycle)<.001 and absf(audio.RELOAD_MADE[gun]-Rifle.rifles[gun].reload_time)<.001,"clips made for these times")
		expect(clip>cycle*.62 and clip<cycle*.62+.3,"bolt length %f"%clip)
		audio.fire(Vector3.ZERO,Vector3.ZERO,gun,true)
		await create_timer(cycle*.18+.06).timeout
		expect(has(audio.close,"bolt%d"%gun),"bolt heard");quiet()
	audio.fire(Vector3.ZERO,Vector3.ZERO,2,true)
	await create_timer(.35).timeout
	audio.reload_at(Vector3.ZERO,2,true);audio.reload_at(Vector3.ZERO,2,true)
	expect(playing(audio.close).filter(func(n):return n.begins_with("re") and !n.begins_with("report"))==["reopen2"],"open breech "+str(playing(audio.close)))
	await create_timer(.45).timeout
	expect(!audio.strokes[-1].voice.playing,"the bolt waits for the magazine")
	quiet()
	for i in 5:
		audio.rifle_set=i+1
		for gun in 3:
			expect(audio.style(gun,true)==i and audio.style(gun,false)==gun,"set")
			for key in ["report","reload","bolt"]:
				audio.preview(key,gun)
				expect(audio.audition.stream==audio.bank[key+str(i)],"preview")
				audio.audition.stop()
			quiet();audio.reload_at(Vector3.ZERO,gun,true)
			expect(has(audio.close,"reload%d"%i),"own set")
		quiet();audio.fire(Vector3.FORWARD*52.,Vector3.ZERO,2,true)
		expect(has(audio.close,"report%d"%i),"own shot");quiet()
	audio.rifle_set=0
	# Every name other scripts use, through either door, and a name nobody knows.
	for key in ["stone_throw","stone_land","casing","crows","dial","glass_up","glass_down","range","medal","mark","contract","dry","steel","flesh","wood","stone","metal","water","snow_hit","ground","ground0","snap"]:
		quiet();audio.emit(key,Vector3(2,0,0));expect(playing(audio.pool).size()==1,"emit "+key)
		for v in audio.clicks:v.stream=null
		audio.ui(key);expect(playing(audio.clicks).size()==1,"ui "+key)
	quiet();audio.emit("nothing",Vector3.ZERO);expect(playing(audio.pool).is_empty(),"unknown name")
	audio.ui("nothing")
	# A quiet voice used again must not carry its level into the next sound.
	audio.emit("steel",Vector3.ZERO,-16)
	expect(audio.pool[audio.head].volume_db==-16. and audio.pool[audio.head].max_db==3.,"voice reset")
	# Crack first, then the thump, and the wait grows with distance.
	quiet();audio.shot(Vector3(0,0,-190),Vector3(0,0,1),Vector3(2,0,0),0,false,800.)
	await create_timer(.35).timeout
	expect(has(audio.pool,"snap") and !has(audio.pool,"far0"),"crack before the thump")
	await create_timer(.32).timeout
	expect(has(audio.pool,"far0"),"thump after the crack")
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	audio.shutdown()
	await create_timer(.2).timeout
	print("REPORT MIX checks failed ",failures)
	quit(int(failures!=0))
