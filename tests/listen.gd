extends SceneTree
# Plays the real mix, limiter and all, and writes what comes out of the speakers to disk.
# godot --headless --path . --script res://tests/listen.gd -- /tmp/out own near ...
const Sound=preload("res://scripts/audio/sound.gd")
var audio=Sound.new()
var tap:=AudioEffectCapture.new()
func _initialize()->void:run.call_deferred()
func keep(name:String,time:float,cue:Callable)->void:
	tap.clear_buffer()
	cue.call()
	await create_timer(time).timeout
	var frames:=tap.get_buffer(tap.get_frames_available())
	var data:=PackedByteArray();data.resize(frames.size()*4)
	for i in frames.size():
		data.encode_s16(i*4,int(clampf(frames[i].x,-1.,1.)*32767.));data.encode_s16(i*4+2,int(clampf(frames[i].y,-1.,1.)*32767.))
	var w:=AudioStreamWAV.new()
	w.format=AudioStreamWAV.FORMAT_16_BITS;w.stereo=true;w.mix_rate=int(AudioServer.get_mix_rate());w.data=data
	w.save_to_wav(OS.get_cmdline_user_args()[0]+"/"+name+".wav")
	for v in audio.pool:v.stop()
	await create_timer(.3).timeout
func run()->void:
	root.add_child(audio)
	var ear:=Camera3D.new();root.add_child(ear);ear.current=true
	audio.volume({"master":.74,"weapons":.72,"movement":.8,"ambience":.56,"ui":.55,"rifle_set":0})
	tap.buffer_length=6.;AudioServer.add_bus_effect(0,tap)
	await create_timer(.2).timeout
	for gun in 3:
		await keep("own%d"%gun,3.2,func():audio.shot(Vector3(0,0,-.4),Vector3.FORWARD,Vector3.ZERO,gun,true,340.))
	for muzzle in [1,2]:
		await keep("own0_"+["","suppressed","brake"][muzzle],3.2,func():audio.shot(Vector3(0,0,-.4),Vector3.FORWARD,Vector3.ZERO,0,true,340.,null,muzzle))
	for d in [15,30,60,120,220,300]:
		await keep("other%d"%d,3.4,func():audio.shot(Vector3(d*.7,0,-d*.714),Vector3.FORWARD,Vector3.ZERO,0,false,340.))
	audio.shutdown()
	await create_timer(.2).timeout
	quit()
