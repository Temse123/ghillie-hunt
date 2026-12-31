class_name HuntSound
extends Node
const K=preload("res://resources/kit.gd")
const REPORT_TRIM_DB=-6.0
const NORMAL_MAX_DB=3.0
var bank:Dictionary={}
var rifle_set:=0
var audition:=AudioStreamPlayer.new()
var loops:Dictionary={}
var pool:Array[AudioStreamPlayer3D]=[]
var voices:Array[AudioStreamPlayer3D]=[]
var voice:=0
var ending:=false
var dark:=0.
var head:int=0
var reverb:=AudioEffectReverb.new()
# Footsteps have voices of their own, so gunfire never swallows a flank.
var treads:Array[AudioStreamPlayer3D]=[]
var tread:=0
var gaits:Dictionary={}
var clicks:Array[AudioStreamPlayer]=[]
var click_at:=0
var last_hover:=0
const SPEED_OF_SOUND:=343.
const VARIANTS={"leaf":5,"dirt":5,"wet":5,"soft":5,"crawl":5,"brush":5,"snow":5,"snowcrawl":5,"snowland":3,"land":3,"jump":3,"down":3,"up":3}
const MENU=["hover","click","confirm","back","hit","tag","note","tick","start","win","lose","down"]
func _ready()->void:
	for label in ["Weapons","Ambience","Interface","Movement"]:
		if AudioServer.get_bus_index(label)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,label)
			if label=="Ambience":
				# A shot pushes the wind and rain down for a moment, never the footsteps.
				var duck:=AudioEffectCompressor.new()
				duck.sidechain="Weapons";duck.threshold=-26;duck.ratio=5;duck.attack_us=900;duck.release_ms=520
				AudioServer.add_bus_effect(AudioServer.bus_count-1,duck)
	if AudioServer.get_bus_effect_count(0)==0:
		var limit:=AudioEffectHardLimiter.new()
		limit.ceiling_db=-.6
		AudioServer.add_bus_effect(0,limit)
	reverb.room_size=.66;reverb.damping=.64;reverb.wet=.12
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Weapons"),reverb)
	audition.bus="Weapons"
	add_child(audition)
	for category in ["report","far","reload","bolt"]:
		for i in 5:
			var effect:String=category+str(i)
			bank[effect]=load("res://assets/audio/rifles/"+effect+".wav")
	for id in ["snap0","snap1","snap2","ground0","ground1","ground2","flesh"]:bank[id]=load("res://assets/audio/rifles/"+id+".wav")
	for id in ["day","night","rain","water","wind"]:bank[id]=load("res://assets/audio/"+id+".wav")
	for id in VARIANTS:
		for i in VARIANTS[id]:bank[id+str(i)]=load("res://assets/audio/move/"+id+str(i)+".wav")
	for id in ["slide","aim","breath_in","breath_out"]:bank[id]=load("res://assets/audio/move/"+id+".wav")
	for id in MENU:bank["ui_"+id]=load("res://assets/audio/ui/"+id+".wav")
	bank["steel"]=steel()
	for i in 8:
		var source:=AudioStreamPlayer.new()
		source.bus="Interface";add_child(source);clicks.append(source)
	for i in 36:
		var source:=AudioStreamPlayer3D.new()
		source.bus="Movement";source.attenuation_filter_db=-18;source.panning_strength=1.25
		add_child(source);treads.append(source)
	for id in ["alarm0","alarm1","alarm2","wings0","wings1","song0","song1","song2","song3","pheasant0","pheasant1","bark0","bark1","owl0","owl1","peck0","crow0"]:
		bank[id]=load("res://assets/audio/wild/"+id+".wav")
	for i in 14:
		var source:=AudioStreamPlayer3D.new()
		source.bus="Ambience"
		source.attenuation_filter_cutoff_hz=6500;source.attenuation_filter_db=-16
		add_child(source);voices.append(source)
	for key in ["day","night","wind","rain","water"]:
		var node:=AudioStreamPlayer.new()
		var stream:AudioStreamWAV=bank[key]
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_end=roundi(stream.get_length()*stream.mix_rate)
		node.stream=stream;node.bus="Ambience";node.volume_db=-65
		add_child(node);node.play();loops[key]=node
	for i in 24:
		var source:=AudioStreamPlayer3D.new()
		source.bus="Weapons";source.unit_size=7;source.max_distance=440
		source.attenuation_filter_cutoff_hz=5200;source.attenuation_filter_db=-21
		add_child(source);pool.append(source)

# Animal calls carry on their own voices so gunfire never cuts them off.
func call_out(key:String,pos:Vector3,vol:float)->void:
	if ending or !bank.has(key):return
	var far:=false
	if key.begins_with("song"):
		# The same perches call by day and by night, in different voices.
		if dark>.62:
			if randf()<.55:return
			key="owl"+str(randi()%2);vol+=4.;far=true
		elif randf()<.16:
			key=["peck0","crow0"][randi()%2];vol+=5.;far=true
	voice=(voice+1)%voices.size()
	var p:=voices[voice]
	p.stop();p.stream=bank[key];p.global_position=pos
	p.pitch_scale=randf_range(.94,1.07)
	p.max_distance=55. if key.begins_with("song") else 95. if far else 135.
	p.unit_size=7. if key.begins_with("song") else 13.
	p.volume_db=vol;p.max_db=vol-2.
	p.play()

func volume(v:Dictionary)->void:
	rifle_set=clampi(v.get("rifle_set",0),0,5)
	for label in ["Master","Weapons","Ambience","Interface","Movement"]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(label),linear_to_db(maxf(.00001,v["ui" if label=="Interface" else label.to_lower()])))

func ui(key:String)->void:
	if ending or !bank.has("ui_"+key):return
	if key=="hover":
		if Time.get_ticks_msec()-last_hover<45:return
		last_hover=Time.get_ticks_msec()
	click_at=(click_at+1)%clicks.size()
	var p:=clicks[click_at]
	p.stream=bank["ui_"+key];p.volume_db=-7. if key in ["start","win","lose","tag"] else -11.
	p.play()

func emit(key:String,pos:Vector3,vol:float=0,pitch:float=1,trim_db:float=0.)->void:
	if ending:return
	head=(head+1)%pool.size()
	var p:=pool[head]
	p.stop();p.stream=bank[key];p.global_position=pos;p.pitch_scale=pitch*randf_range(.972,1.032)
	# The close-range attenuation ceiling must track the gain adjustment.
	# Reset it for each pooled voice so the bolt and footsteps keep their levels.
	p.max_db=-9. if key.begins_with("bolt") or key.begins_with("reload") else NORMAL_MAX_DB+trim_db
	p.volume_db=vol+trim_db;p.play()

func style(gun:int,own:bool)->int:
	return rifle_set-1 if own and rifle_set else gun

func preview(key:String,gun:int)->void:
	if ending:return
	audition.stop()
	audition.stream=bank[key+str(style(gun,true))]
	audition.volume_db=-9. if key=="report" else -11.
	audition.pitch_scale=1.
	if key=="bolt":audition.pitch_scale=.70/(K.rifles[gun].cycle*.69)
	if key=="reload":audition.pitch_scale=2.2/K.rifles[gun].reload_time
	audition.play()

func fire(pos:Vector3,listener:Vector3,gun:int,own:bool=false)->void:
	var d:=listener.distance_to(pos)
	var id:=str(style(gun,own))
	emit(("report" if d<48 else "far")+id,pos,-3+gun*.6,1.,REPORT_TRIM_DB)
	if d<14:
		var duration:float=K.rifles[gun].cycle
		# Lift begins at 18% of the animation. Return lands near 79%.
		get_tree().create_timer(duration*.18).timeout.connect(func():
			emit("bolt"+id,pos,-10.,.70/(duration*.69)))

# Sound takes time to arrive, and a round that passes close by is heard passing.
func shot(origin:Vector3,line:Vector3,ear:Vector3,gun:int,own:bool,speed:float,space:PhysicsDirectSpaceState3D=null)->void:
	var d:=ear.distance_to(origin)
	if own or d<14.:fire(origin,ear,gun,own)
	else:
		get_tree().create_timer(d/SPEED_OF_SOUND).timeout.connect(func():
			if !ending:fire(origin,ear,gun,own))
	if own:return
	var along:=(ear-origin).dot(line.normalized())
	if along<8.:return
	var near:=origin+line.normalized()*along
	if near.distance_to(ear)>5.5:return
	if space:
		var ray:=PhysicsRayQueryParameters3D.create(origin,near,1)
		if !space.intersect_ray(ray).is_empty():return
	get_tree().create_timer(along/maxf(speed,60.)).timeout.connect(func():
		if !ending:emit("snap"+str(randi()%3),near,-5.))

# The ring of a hanging plate: a few bell partials that die away at their own pace.
static func steel()->AudioStreamWAV:
	var rate:=32000
	var data:=PackedByteArray();data.resize(rate*3)
	for i in rate*3/2:
		var t:=float(i)/rate
		var v:=0.
		for part in [[612.,.30,2.6],[1487.,.26,3.6],[1502.,.16,3.4],[2718.,.17,6.],[4236.,.11,10.],[6105.,.07,17.]]:v+=sin(TAU*part[0]*t)*part[1]*exp(-t*part[2])
		v+=(sin(t*91337.)*sin(t*57113.))*.35*exp(-t*160.)
		data.encode_s16(i*2,int(clampf(v*.72*minf(1.,(1.5-t)*8.),-1.,1.)*32000.))
	var w:=AudioStreamWAV.new()
	w.format=AudioStreamWAV.FORMAT_16_BITS;w.mix_rate=rate;w.data=data
	return w
func plate(pos:Vector3,metres:float)->void:
	# Sound takes its time over a long range, like the shots do.
	get_tree().create_timer(metres/SPEED_OF_SOUND).timeout.connect(func():
		if !ending:emit("steel",pos,-2.))

func land_round(pos:Vector3,body:bool)->void:
	emit("flesh" if body else "ground"+str(randi()%3),pos,-7. if body else -9.)

func reload_at(pos:Vector3,gun:int,own:bool)->void:
	emit("reload"+str(style(gun,own)),pos,-8.,2.2/K.rifles[gun].reload_time)

func update(dt:float,pos:Vector3,daylight:float,weather:int,p,field)->void:
	dark=1.-daylight
	# No crickets in the snow, few birds, and more wind.
	var cold:bool=field!=null and field.winter
	var water_dist:float=field.water_distance(pos.x,pos.z) if field else 99.0
	var levels:={"day":daylight*(.12 if cold else .41),"night":(1-daylight)*(.05 if cold else .52),"wind":(.42 if weather==2 else .32) if cold else .24,"rain":.38 if weather==2 and !cold else 0.0,"water":maxf(clampf(1-water_dist/18,0,1)*.21,clampf(1.-(field.fall_distance(pos.x,pos.z) if field else 99.)/42.,0,1)*.34)}
	for id in loops:
		loops[id].volume_db=lerpf(loops[id].volume_db,linear_to_db(maxf(.0001,levels[id])),minf(1,dt*2))
	reverb.wet=.21 if sin(pos.x*.062)*cos(pos.z*.067)>.2 else .085

# Every hunter's movement, worked out from the motion each machine already has.
func hear(dt:float,players:Dictionary,me,ear:Vector3,field)->void:
	if ending or !field:return
	for id in gaits.keys():
		if !players.has(id):gaits.erase(id)
	for p in players.values():
		var g:Dictionary=gaits.get_or_add(p.pid,{"life":-1,"way":0.,"air":false,"fall":0.,"stance":0,"slide":false,"foot":0,"steady":false,"aim":false})
		if g.life!=p.life or !p.alive():
			g.life=p.life;g.air=p.air;g.stance=p.stance;g.slide=false;g.way=0.;g.fall=0.;g.steady=false
			continue
		var own:bool=p==me
		var at:Vector3=p.visual
		if !own and ear.distance_squared_to(at)>48.*48.:
			g.air=p.air;g.stance=p.stance;g.slide=p.sliding>0.;continue
		if p.air:g.fall=minf(g.fall,p.velocity.y)
		if g.air and !p.air:
			if g.fall<-3.:tread_at("snowland" if field.winter and ground(at,field)=="snow" else "land",at,lerpf(18.,42.,clampf(-g.fall/11.,0.,1.)),-5.,own,ear)
			g.fall=0.;g.way=0.
		elif !g.air and p.air and p.velocity.y>3.:tread_at("jump",at,20.,-9.,own,ear)
		g.air=p.air
		if p.sliding>0. and !g.slide:tread_at("slide",at,38.,-5.,own,ear)
		elif p.stance!=g.stance and p.sliding<=0. and !p.air:tread_at("down" if p.stance>g.stance else "up",at,15. if maxi(p.stance,g.stance)==2 else 9.,-9.,own,ear)
		g.stance=p.stance;g.slide=p.sliding>0.
		if own:
			if p.aiming!=g.aim and p.reload<=0.:tread_at("aim",at+Vector3.UP,5.,-13.,own,ear)
			if p.steady!=g.steady:tread_at("breath_in" if p.steady else "breath_out",at+Vector3.UP,3.,-12.,own,ear)
			g.aim=p.aiming;g.steady=p.steady
		var speed:=Vector2(p.velocity.x,p.velocity.z).length()
		if p.air or p.sliding>0. or speed<.35:continue
		g.way+=speed*dt
		var stride:float=.95 if p.posture>1.4 else 1.02 if p.posture>.6 else 2.05 if p.running else 1.62
		if g.way<stride:continue
		g.way=fmod(g.way,stride);g.foot=1-g.foot
		var reach:=carry(p)
		var side:Vector3=Basis(Vector3.UP,p.facing).x*(.13 if g.foot else -.13)
		var kind:=ground(at,field)
		if p.posture>1.4:kind="snowcrawl" if kind=="snow" else "crawl"
		elif p.posture>.6 and kind in ["leaf","dirt"]:kind="soft"
		tread_at(kind,at+side,reach,-6. if p.running else -9. if p.posture<=.6 else -13.,own,ear)
		# Tall grass drags along a body that pushes through it.
		if p.posture<=1.4 and field.trail(at.x,at.z)>2.1 and !field.near_hut(Vector2(at.x,at.z),4.8):
			tread_at("brush",at+Vector3.UP*.6,reach*.85,-13. if p.running else -17.,own,ear)

func ground(at:Vector3,field)->String:
	if field.water_distance(at.x,at.z)<.55 and at.y<field.shore(at.x,at.z).y+.12:return "wet"
	if field.winter and field.sheltered(at.x,at.z)<.55 and !field.near_hut(Vector2(at.x,at.z),3.3):return "snow"
	return "dirt" if field.trail(at.x,at.z)<1.45 else "leaf"

# Fades to nothing at `reach` metres. Ground or trunks in between dull it.
func tread_at(kind:String,at:Vector3,reach:float,vol:float,own:bool,ear:Vector3)->void:
	if reach<=0. or (!own and at.distance_to(ear)>reach):return
	tread=(tread+1)%treads.size()
	var v:=treads[tread]
	v.stop()
	v.stream=bank[kind+str(randi()%VARIANTS[kind]) if VARIANTS.has(kind) else kind]
	v.pitch_scale=randf_range(.93,1.07)
	v.max_distance=reach;v.unit_size=maxf(1.6,reach*.26)
	var hidden:=false
	if !own and v.is_inside_tree() and v.get_world_3d():
		var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.7,ear,1)
		hidden=!v.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	v.attenuation_filter_cutoff_hz=2100. if hidden else 7200.
	# Your own steps sit under everybody else's.
	v.volume_db=vol-(6. if own else 4. if hidden else 0.)
	v.max_db=v.volume_db
	v.global_position=at
	v.play()

func shutdown()->void:
	ending=true
	for source in get_children():
		if source is AudioStreamPlayer or source is AudioStreamPlayer3D:
			source.stop()
			source.stream=null
	loops.clear()
	pool.clear();voices.clear();treads.clear();clicks.clear();gaits.clear()
	bank.clear()

# Metres at which a hunter's own movement can still be made out.
static func carry(p)->float:
	if !p.alive() or p.life<=0:return 0.
	var speed:=Vector2(p.velocity.x,p.velocity.z).length()
	if speed<.35:return 0.
	if p.sliding>0.:return 38.
	if p.posture>1.4:return 4.
	if p.posture>.6:return 11.
	return 36. if p.running else 22. if speed>3.4 else 14.
