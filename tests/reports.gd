extends SceneTree
# Measure the direct signal upstream of reverb with the dummy audio device.
const Sound=preload("res://scripts/audio/sound.gd")
var audio=Sound.new()
var tap:=AudioEffectCapture.new()
var failures:=0
func _initialize()->void:run.call_deferred()
func sample(gun:int,distance:float,adjusted:bool)->float:
	var origin:=Vector3.FORWARD*distance
	var label:String=("report" if distance<48. else "far")+str(gun)
	# The game randomizes shot pitch. Keep the same seed in both passes.
	seed(9071)
	audio.head=0
	tap.clear_buffer()
	if adjusted:audio.fire(origin,Vector3.ZERO,gun)
	else:audio.emit(label,origin,-3.+gun*.6)
	var source:AudioStreamPlayer3D=audio.pool[audio.head]
	var trim:float=-6. if adjusted else 0.
	if !is_equal_approx(source.volume_db,-3.+gun*.6+trim) or source.max_db!=3.+trim:failures+=1
	if source.stream!=audio.bank[label]:failures+=1
	await create_timer(.132).timeout
	var frames:=tap.get_buffer(tap.get_frames_available())
	# Smooth over half a millisecond first: a one-sample crack lands
	# differently on each mix, the body of the shot does not.
	var peak:=0.
	var level:=0.
	for pair in frames:
		level=lerpf(level,pair.x+pair.y,.045)
		peak=maxf(peak,absf(level)*.5)
	if adjusted and distance<14.:
		await create_timer(.234).timeout
		var bolt:AudioStreamPlayer3D=audio.pool[audio.head]
		if bolt.stream!=audio.bank["bolt"+str(gun)] or bolt.volume_db!=-10. or bolt.max_db!=-9.:failures+=1
	if !adjusted and distance<14.:await create_timer(.102).timeout
	for channel in audio.pool:channel.stop()
	await create_timer(.18).timeout
	return linear_to_db(peak)
func run()->void:
	root.add_child(audio)
	var listener:=Camera3D.new()
	root.add_child(listener)
	listener.current=true
	var bus:=AudioServer.get_bus_index("Weapons")
	tap.buffer_length=.55
	AudioServer.add_bus_effect(bus,tap,0)
	await create_timer(.2).timeout
	for gun in 3:
		for distance in [1.,56.]:
			var old:=await sample(gun,distance,false)
			var new_peak:=await sample(gun,distance,true)
			print("Rifle ",gun," range ",distance," m before ",old," after ",new_peak," direct peak change ",new_peak-old," dB")
			if !is_finite(new_peak-old) or absf(new_peak-old+6.)>.5:failures+=1
	for i in 5:
		audio.rifle_set=i+1
		for gun in 3:
			assert(audio.style(gun,true)==i and audio.style(gun,false)==gun)
			for key in ["report","reload","bolt"]:
				audio.preview(key,gun)
				assert(audio.audition.stream==audio.bank[key+str(i)])
				assert(audio.audition.stream.get_length()>.6)
				audio.audition.stop()
			audio.reload_at(Vector3.FORWARD,gun,true)
			var source:AudioStreamPlayer3D=audio.pool[audio.head]
			assert(source.stream==audio.bank["reload"+str(i)] and source.max_db==-9.)
			source.stop()
		audio.fire(Vector3.FORWARD*52.,Vector3.ZERO,2,true)
		assert(audio.pool[audio.head].stream==audio.bank["far"+str(i)])
		audio.pool[audio.head].stop()
		audio.fire(Vector3.FORWARD*16.,Vector3.ZERO,0,true)
		assert(audio.pool[audio.head].stream==audio.bank["report"+str(i)])
		audio.pool[audio.head].stop()
	audio.rifle_set=0
	print("All five sets and their near, distant, bolt and reload streams routed correctly.")
	# Recycling a heavily attenuated report voice must not affect other effects.
	audio.head=audio.pool.size()-1
	audio.emit("ground0",Vector3.ZERO,-16)
	if audio.pool[0].volume_db!=-16. or audio.pool[0].max_db!=3.:failures+=1
	AudioServer.remove_bus_effect(bus,0)
	audio.shutdown()
	await create_timer(.2).timeout
	print("REPORT MIX checks failed ",failures)
	quit(int(failures!=0))
