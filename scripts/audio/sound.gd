class_name HuntSound
extends Node
const K=preload("res://resources/kit.gd")
const NORMAL_MAX_DB=3.0
# Which recording of a shot to use, by the last metre it covers.
const BANDS=[["report",36.],["mid",100.],["far",200.],["dist",INF]]
# Your own rifle, close to your ear: gain for each model, and for the echo behind it.
const OWN_DB=[-8.1,-9.2,-6.9,-8.5,-9.5]
# Close shots are dry and softer. Both give way between 20 and 55 m, and nothing changes beyond.
const CLOSE_ECHO:=-12.
const CLOSE_DB:=-3.1
const ECHO_DB={"woods":-.5,"open":-.5,"built":-1.5,"snow":-6.}
# With a suppressor.
const HUSH_DB=[-13.,-14.,-11.5]
# A bigger charge shakes a lower note out of the same valley.
const ECHO_PITCH=[1.,1.1,.88,1.12,1.02]
# Times the bolt and reload clips were made for. A borrowed set stretches to fit the rifle.
const CYCLE_MADE=[1.05,.84,1.38,.84,1.05]
const RELOAD_MADE=[2.18,2.46,2.67,2.2,2.2]
# Real rounds outrun sound by this much a metre: crack, a pause, then the thump.
# Count the pause: about a sixth of a second for every 100 m.
const CRACK_GAP=1./343.-1./800.
# Placed effects: how near they stay full, where they end, and their level.
const CARRY={
	"casing":[3.,16.,-9.],"stone_throw":[2.8,16.,-9.],"stone_land":[8.,55.,-3.],"crows":[42.,260.,-5.],
	"dry":[2.,9.,-10.],"raise":[2.,7.,-12.],"lower":[2.,7.,-12.],"dial":[2.,6.,-12.],"glass_up":[2.,7.,-11.],"glass_down":[2.,7.,-11.],
	"ground":[9.,170.,0.],"wood":[10.,190.,0.],"stone":[11.,210.,0.],"metal":[13.,240.,0.],"water":[10.,180.,0.],"snow_hit":[7.,110.,0.],"flesh":[8.,140.,0.]}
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
const RAIN:=.60
const TAKES={"casing":3,"stone_land":3,"dial":3,"raise":3,"lower":3,"crows":2,"ground":3,"wood":3,"stone":3,"snow_hit":3,"metal":2,"water":2,"snap":3,"crack":3}
const VARIANTS={"leaf":5,"dirt":5,"wet":5,"soft":5,"crawl":5,"brush":5,"snow":5,"snowcrawl":5,"snowland":3,"land":3,"jump":3,"down":3,"up":3}
const MENU=["hover","click","confirm","back","hit","tag","note","tick","start","win","lose","down","range","mark","contract","medal"]
# Non-positional voices for whatever is in your own hands. A 3D voice dulls
# everything it turns down, which used to take the crack out of your own shot.
var close:Array[AudioStreamPlayer]=[]
var close_at:=0
# Echoes come from all round you, so only the first front gives a direction.
var echoes:Array[AudioStreamPlayer3D]=[]
var echo_at:=0
var last_take:={}
var strokes:Array=[]
var loads:Array=[]
var last_case:=-9999
var land
var ears:=Vector3.ZERO
var place:="woods"
var place_age:=9.
# Share of the sky hidden by leaves and by a roof over your own head, for the rain.
var leaves:=0.
var roof:=0.
var roof_age:=9.
var squall:=0.
var dip:=0.
var hush:=AudioEffectAmplify.new()
var pulse:=0.
var beat:=AudioStreamPlayer.new()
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
	# Your own shot leaves your ears flat for a moment. Only the weather dips: steps never do.
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Ambience"),hush)
	if AudioServer.get_bus_effect_count(0)==0:
		var limit:=AudioEffectHardLimiter.new()
		limit.ceiling_db=-.6
		AudioServer.add_bus_effect(0,limit)
	# The echoes are recorded in the clips. This only seats small sounds in the open.
	reverb.room_size=.45;reverb.damping=.7;reverb.wet=.04
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Weapons"),reverb)
	audition.bus="Weapons"
	add_child(audition)
	for i in 5:
		for v in 3:bank["report%d%s"%[i,"abc"[v]]]=load("res://assets/audio/rifles/report%d%s.wav"%[i,"abc"[v]])
		for v in 2:bank["bolt%d%s"%[i,"ab"[v]]]=load("res://assets/audio/rifles/bolt%d%s.wav"%[i,"ab"[v]])
		for id in ["reload","reopen"]:bank[id+str(i)]=load("res://assets/audio/rifles/%s%d.wav"%[id,i])
		bank["report"+str(i)]=bank["report%da"%i];bank["bolt"+str(i)]=bank["bolt%da"%i]
	for i in 3:
		bank["blast%d"%i]=load("res://assets/audio/rifles/blast%d.wav"%i)
		for id in ["hush","mid","far","dist"]:
			for v in 3:bank["%s%d%s"%[id,i,"abc"[v]]]=load("res://assets/audio/rifles/%s%d%s.wav"%[id,i,"abc"[v]])
	for id in ECHO_DB:
		for v in 3:bank["tail_%s%d"%[id,v]]=load("res://assets/audio/rifles/tail_%s%d.wav"%[id,v])
	for id in TAKES:
		var home:String="rifles/" if id in ["ground","snap","crack"] else "hits/" if id in ["wood","stone","snow_hit","metal","water"] else "gear/"
		# The brook is "water" and a boot in snow is "snow", so hits keep names of their own.
		var key:String="hit_"+id if home=="hits/" else id
		for v in TAKES[id]:bank[key+str(v)]=load("res://assets/audio/"+home+id.trim_suffix("_hit")+str(v)+".wav")
	for id in ["stone_throw","glass_up","glass_down","dry","heart"]:bank[id]=load("res://assets/audio/gear/"+id+".wav")
	bank["flesh"]=load("res://assets/audio/rifles/flesh.wav")
	for id in ["day","night","rain_open","rain_woods","rain_roof","water","wind"]:bank[id]=load("res://assets/audio/"+id+".wav")
	for id in VARIANTS:
		for i in VARIANTS[id]:bank[id+str(i)]=load("res://assets/audio/move/"+id+str(i)+".wav")
	for id in ["slide","breath_in","breath_out"]:bank[id]=load("res://assets/audio/move/"+id+".wav")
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
	for key in ["day","night","wind","rain_open","rain_woods","rain_roof","water"]:
		var node:=AudioStreamPlayer.new()
		var stream:AudioStreamWAV=bank[key]
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_end=roundi(stream.get_length()*stream.mix_rate)
		node.stream=stream;node.bus="Ambience";node.volume_db=-65
		add_child(node);node.play(randf()*stream.get_length());loops[key]=node
	for i in 40:
		var source:=AudioStreamPlayer3D.new()
		source.bus="Weapons"
		add_child(source)
		if i<30:pool.append(source)
		else:echoes.append(source)
	for i in 12:
		var source:=AudioStreamPlayer.new()
		source.bus="Weapons";add_child(source);close.append(source)
	beat.bus="Movement";beat.stream=bank["heart"];add_child(beat)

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

# A take that differs from the one before it, or an empty name for an unknown key.
func pick(key:String)->String:
	for made in [key,"hit_"+key]:
		var count:=0
		while bank.has(made+str(count)):count+=1
		if count>1:return take(made,range(count))
	return key if bank.has(key) else ""
func take(key:String,names:Array)->String:
	var i:=randi()%names.size()
	if i==last_take.get(key,-1):i=(i+1+randi()%(names.size()-1))%names.size()
	last_take[key]=i
	return key+str(names[i])

func ui(key:String)->void:
	if ending:return
	var name:String="ui_"+key if bank.has("ui_"+key) else pick(key)
	if name=="":return
	if key=="hover":
		if Time.get_ticks_msec()-last_hover<45:return
		last_hover=Time.get_ticks_msec()
	click_at=(click_at+1)%clicks.size()
	var p:=clicks[click_at]
	p.stream=bank[name];p.volume_db=-7. if key in ["start","win","lose","tag","contract","medal"] else -9. if key=="hit" else -11.
	p.play()

# One sound at one place. Unknown keys are ignored.
func emit(key:String,pos:Vector3,vol:float=0,pitch:float=1,trim_db:float=0.)->void:
	if ending:return
	var name:=pick(key)
	if name=="":name="ui_"+key
	if !bank.has(name):return
	var p:=next_voice()
	p.stream=bank[name];p.global_position=pos;p.pitch_scale=pitch*randf_range(.972,1.032)
	var kind:=key.rstrip("0123456789")
	if CARRY.has(kind):
		var c:Array=CARRY[kind]
		p.unit_size=c[0];p.max_distance=c[1];vol+=c[2]
		p.attenuation_filter_db=-9.;p.max_db=minf(3.,vol+2.)
		if kind=="casing":last_case=Time.get_ticks_msec()
	# The close-range attenuation ceiling must track the gain adjustment.
	else:p.max_db=-11. if key.begins_with("bolt") or key.begins_with("reload") or key.begins_with("reopen") else NORMAL_MAX_DB+trim_db
	p.volume_db=vol+trim_db;p.play()

func next_voice()->AudioStreamPlayer3D:
	head=(head+1)%pool.size()
	var p:=pool[head]
	p.stop()
	p.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.unit_size=7;p.max_distance=440;p.panning_strength=1.
	p.attenuation_filter_cutoff_hz=5200;p.attenuation_filter_db=-21
	return p

# In your own hands, at your own ear.
func hold(name:String,vol:float,pitch:float=1.)->AudioStreamPlayer:
	close_at=(close_at+1)%close.size()
	var p:=close[close_at]
	p.stop();p.stream=bank[name];p.volume_db=vol;p.pitch_scale=pitch
	p.play()
	return p

func style(gun:int,own:bool)->int:
	return rifle_set-1 if own and rifle_set else gun

func preview(key:String,gun:int)->void:
	if ending:return
	audition.stop()
	var s:=style(gun,true)
	audition.stream=bank[key+str(s)]
	audition.volume_db=OWN_DB[s] if key=="report" else -9.5
	audition.pitch_scale=1.
	if key=="report":hold(take("tail_"+place,[0,1,2]),OWN_DB[s]+ECHO_DB[place]+CLOSE_ECHO,ECHO_PITCH[s])
	if key=="bolt":audition.pitch_scale=CYCLE_MADE[s]/K.rifles[gun].cycle
	if key=="reload":audition.pitch_scale=RELOAD_MADE[s]/K.rifles[gun].reload_time
	audition.play()

# Level of somebody else's shot. The far ones are lifted: real ears would adapt,
# and a sniper has to be able to place a report from across the valley.
static func shot_db(d:float)->float:return -2.-14.5*log(maxf(d,8.)/15.)/log(10.)
static func band(d:float)->String:
	for b in BANDS:
		if d<b[1]:return b[0]
	return "dist"

# `muzzle`: 0 as the rifle comes, 1 suppressor, 2 heavy brake.
func fire(pos:Vector3,listener:Vector3,gun:int,own:bool=false,muzzle:int=0)->void:
	if ending:return
	var d:=listener.distance_to(pos)
	var s:=style(gun,own)
	var quiet:=muzzle==1
	var where:=surroundings(pos)
	var echo:=take("tail_"+where,[0,1,2])
	if own:
		if quiet:
			hold(take("hush%d"%gun,["a","b","c"]),HUSH_DB[gun],randf_range(.985,1.015))
			hold(echo,HUSH_DB[gun]+ECHO_DB[where]-13.,ECHO_PITCH[gun]*randf_range(.97,1.03))
			dip=-6.
		else:
			hold(take("report%d"%s,["a","b","c"]),OWN_DB[s],randf_range(.988,1.012))
			hold(echo,OWN_DB[s]+ECHO_DB[where]+CLOSE_ECHO,ECHO_PITCH[s]*randf_range(.97,1.03))
			if muzzle==2:hold(take("blast",[0,1,2]),OWN_DB[s]-1.,randf_range(.97,1.03))
			dip=-15.
	else:
		var vol:float=shot_db(d)+[0.,-.8,1.2][gun]+(1.2 if muzzle==2 else 0.)
		var nearby:=1.-smoothstep(20.,55.,d)
		vol+=CLOSE_DB*nearby
		# A suppressor takes a little off up close and nearly everything across the valley.
		if quiet:vol-=9.+d*.06
		var hidden:=screened(pos,listener)
		var p:=next_voice()
		p.stream=bank[take(("hush" if quiet else band(d))+str(gun),["a","b","c"])]
		p.global_position=pos;p.pitch_scale=randf_range(.985,1.015)
		p.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED;p.max_distance=0.
		p.volume_db=vol-1.5*hidden;p.max_db=3.;p.panning_strength=1.8
		# The clip already holds the distance. This is only for ground in between.
		p.attenuation_filter_cutoff_hz=2600.;p.attenuation_filter_db=-11.*hidden-(minf(20.,d*.12) if quiet else 0.)
		p.play()
		echo_at=(echo_at+1)%echoes.size()
		var e:=echoes[echo_at]
		e.stop();e.stream=bank[echo];e.global_position=pos
		e.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED;e.max_distance=0.
		e.panning_strength=.9;e.pitch_scale=ECHO_PITCH[gun]*randf_range(.97,1.03)
		e.attenuation_filter_cutoff_hz=3000.;e.attenuation_filter_db=-minf(20.,d*.07)
		# The echo falls away more slowly than the shot itself.
		e.volume_db=vol+ECHO_DB[where]-(13. if quiet else 8.)+minf(4.,d*.02)+(CLOSE_ECHO-CLOSE_DB)*nearby;e.max_db=3.
		e.play()
	if own or d<14.:cycle_bolt(pos,gun,s,own)

# Lift begins at 18% of the animation. The clip has the hands' own timing from there.
func cycle_bolt(pos:Vector3,gun:int,s:int,own:bool)->void:
	var time:float=K.rifles[gun].cycle
	var stroke:={"pos":pos,"at":Time.get_ticks_msec(),"time":time,"own":own,"voice":null}
	strokes=strokes.filter(func(o):return Time.get_ticks_msec()-o.at<2000)
	strokes.append(stroke)
	get_tree().create_timer(time*.18).timeout.connect(func():
		if ending:return
		var name:=take("bolt%d"%s,["a","b"]);var pitch:float=CYCLE_MADE[s]/time
		if own:stroke.voice=hold(name,-12.,pitch)
		else:
			emit(name,pos,-11.);stroke.voice=pool[head];pool[head].pitch_scale=pitch)
	get_tree().create_timer(time*.42+.52).timeout.connect(func():
		if ending or Time.get_ticks_msec()-last_case<600:return
		last_case=Time.get_ticks_msec()
		var soft:=-9. if land and land.get("winter") else 0.
		if own:hold(take("casing",[0,1,2]),-19.+soft,randf_range(.95,1.06))
		else:emit("casing",pos-Vector3(0,1.2,0),soft))

# 0 in plain sight, .5 behind trunks or a wall, 1 behind the ground itself.
func screened(from:Vector3,to:Vector3)->float:
	if !is_inside_tree() or pool.is_empty():return 0.
	var world:=pool[0].get_world_3d()
	if !world or from.distance_squared_to(to)<9.:return 0.
	var sum:=0.
	for up in [0.,3.]:
		var ray:=PhysicsRayQueryParameters3D.create(from+Vector3.UP*up,to+Vector3.UP*up,1)
		if !world.direct_space_state.intersect_ray(ray).is_empty():sum+=.5
	return sum

# What stands around a point decides how a shot echoes there.
func surroundings(at:Vector3)->String:
	if !land or !land.has_method("sheltered"):return "woods"
	if land.near_hut(Vector2(at.x,at.z),13.):return "built"
	if land.winter:return "snow"
	return "woods" if crowns(at)>.3 else "open"

func crowns(at:Vector3)->float:
	if !land or !land.has_method("sheltered"):return 0.
	var sum:=0.
	for i in 6:
		var o:=Vector2.from_angle(TAU*i/6.)*(4. if i%2 else 11.)
		sum+=land.sheltered(at.x+o.x,at.z+o.y)/6.
	return sum

# A roof overhead, in a house, a barn or under the deck of a tower.
func covered(at:Vector3)->bool:
	if !land or !land.has_method("near_hut") or !land.near_hut(Vector2(at.x,at.z),3.6) or pool.is_empty() or !pool[0].is_inside_tree():return false
	var world:=pool[0].get_world_3d()
	return world!=null and !world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.3,at+Vector3.UP*14.,1)).is_empty()

# The three rains keep one loudness between them, so no place hides a step better than another.
func rainfall()->Dictionary:
	var wood:=smoothstep(.08,.55,leaves)*(1.-roof)
	var sky:=(1.-smoothstep(.08,.55,leaves))*(1.-roof)
	var swell:=RAIN*(1.+.13*sin(squall*.21)+.08*sin(squall*.083+1.))
	return {"rain_open":swell*sqrt(sky),"rain_woods":swell*sqrt(wood),"rain_roof":swell*sqrt(roof)}

# Sound takes time to arrive, and a round that passes close by is heard passing.
func shot(origin:Vector3,line:Vector3,ear:Vector3,gun:int,own:bool,speed:float,space:PhysicsDirectSpaceState3D=null,muzzle:int=0)->void:
	var d:=ear.distance_to(origin)
	if own:
		fire(origin,ear,gun,true,muzzle);return
	var along:=(ear-origin).dot(line.normalized())
	var near:=origin+line.normalized()*along
	var miss:=near.distance_to(ear)
	var passes:=along>=8. and miss<18.
	if passes and space:
		var ray:=PhysicsRayQueryParameters3D.create(origin,near,1)
		passes=space.intersect_ray(ray).is_empty()
	var thump:=0. if d<14. else d/SPEED_OF_SOUND
	if passes:
		var arrive:=along/maxf(speed,60.)
		thump=maxf(thump,arrive+d*CRACK_GAP)
		get_tree().create_timer(arrive).timeout.connect(func():
			if ending:return
			if miss<=5.5:emit("snap",near,-3.)
			else:emit("crack",near,-7.-(miss-5.5)*.7))
	if thump<=0.:fire(origin,ear,gun,false,muzzle)
	else:
		get_tree().create_timer(thump).timeout.connect(func():
			if !ending:fire(origin,ear,gun,false,muzzle))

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

# `kind` can name a material: dirt, wood, stone, metal, water, snow. Left out, it is worked out.
func land_round(pos:Vector3,body:bool,kind:String="")->void:
	if ending:return
	var key:="flesh" if body else {"dirt":"ground","snow":"snow_hit"}.get(kind,kind) if kind!="" else material(pos)
	var d:=ears.distance_to(pos)
	if d<12.:emit(key,pos,-6.)
	else:get_tree().create_timer(d/SPEED_OF_SOUND).timeout.connect(emit.bind(key,pos,-6.))

func material(pos:Vector3)->String:
	if !land or !land.has_method("floor_at"):return "ground"
	var at:=Vector2(pos.x,pos.z)
	var bank_at:Vector2=land.shore(pos.x,pos.z)
	if bank_at.x<0. and pos.y<bank_at.y+.1:return "water"
	var world:=pool[0].get_world_3d() if pool[0].is_inside_tree() else null
	if world:
		var ball:=SphereShape3D.new();ball.radius=.07
		var q:=PhysicsShapeQueryParameters3D.new()
		q.shape=ball;q.transform.origin=pos;q.collision_mask=1
		for found in world.direct_space_state.intersect_shape(q,4):
			var body=found.collider
			if !body is CollisionObject3D or !land.blocks.values().has(body):continue
			var shape:Shape3D=body.shape_owner_get_shape(body.shape_find_owner(found.shape),0)
			if shape is SphereShape3D:return "stone"
			if shape is CylinderShape3D:return "wood"
			# Boxes are fallen logs and huts, except along the old field walls.
			return "stone" if land.in_stone(at) else "wood"
	return "snow_hit" if land.winter and land.sheltered(pos.x,pos.z)<.55 else "ground"

# `span` is the real time of the change when the magazine alters it.
func reload_at(pos:Vector3,gun:int,own:bool,span:float=0.)->void:
	if ending:return
	var now:=Time.get_ticks_msec()
	# An emptied magazine and its message can both report the same change.
	if reloading(pos):return
	loads.append({"pos":pos,"at":now})
	var key:="reload"
	for o in strokes:
		if now-o.at>o.time*420. or (o.own!=own) or (!own and o.pos.distance_to(pos)>2.5):continue
		# The breech stays open for the new magazine: end the stroke while the bolt is still back.
		key="reopen"
		var stroke:Dictionary=o
		get_tree().create_timer(maxf(.01,o.time*.49-(now-o.at)*.001)).timeout.connect(func():
			if stroke.voice and is_instance_valid(stroke.voice):stroke.voice.stop())
	var s:=style(gun,own)
	var usual:float=K.rifles[gun].reload_time
	var pitch:float=RELOAD_MADE[s]/(usual if span<=0. else clampf(span,usual*.7,usual*1.3))
	if own:hold(key+str(s),-10.,pitch)
	else:
		emit(key+str(s),pos,-9.);pool[head].pitch_scale=pitch
func reloading(pos:Vector3)->bool:
	var now:=Time.get_ticks_msec()
	loads=loads.filter(func(o):return now-o.at<1300)
	return loads.any(func(o):return o.pos.distance_to(pos)<3.)

func update(dt:float,pos:Vector3,daylight:float,weather:int,p,field)->void:
	dark=1.-daylight
	ears=pos;land=field
	dip=move_toward(dip,0.,dt*lerpf(26.,7.,clampf(-dip/15.,0.,1.)))
	hush.volume_db=dip
	place_age+=dt
	if place_age>.5:
		place_age=0.;place=surroundings(pos)
		leaves=crowns(pos)
	# Under a roof or not is heard at the very step that crosses the eaves.
	roof_age+=dt
	if weather==2 and roof_age>.1:
		roof_age=0.;roof=1. if covered(pos) else 0.
	# No crickets in the snow, few birds, and more wind.
	var cold:bool=field!=null and field.winter
	var water_dist:float=field.water_distance(pos.x,pos.z) if field else 99.0
	var levels:={"day":daylight*(.12 if cold else .41),"night":(1-daylight)*(.05 if cold else .52),"wind":(.42 if weather==2 else .32) if cold else .24,"water":maxf(clampf(1-water_dist/18,0,1)*.21,clampf(1.-(field.fall_distance(pos.x,pos.z) if field else 99.)/42.,0,1)*.34)}
	squall+=dt
	var falling:=rainfall()
	for id in falling:levels[id]=falling[id] if weather==2 and !cold else 0.
	for id in loops:
		# Rains cross over by amplitude, or the weather would dip at every edge of a wood.
		if falling.has(id):loops[id].volume_db=linear_to_db(maxf(.0005,lerpf(db_to_linear(loops[id].volume_db),levels[id],minf(1.,dt*6.))))
		else:loops[id].volume_db=lerpf(loops[id].volume_db,linear_to_db(maxf(.0001,levels[id])),minf(1,dt*2))
	reverb.wet={"woods":.05,"open":.02,"built":.10,"snow":.01}[place]

# Every hunter's movement, worked out from the motion each machine already has.
func hear(dt:float,players:Dictionary,me,ear:Vector3,field)->void:
	if ending or !field:return
	for id in gaits.keys():
		if !players.has(id):gaits.erase(id)
	for p in players.values():
		var g:Dictionary=gaits.get_or_add(p.pid,{"life":-1,"way":0.,"air":false,"fall":0.,"stance":0,"slide":false,"foot":0,"steady":false,"aim":false,"load":0.})
		if g.life!=p.life or !p.alive():
			g.life=p.life;g.air=p.air;g.stance=p.stance;g.slide=false;g.way=0.;g.fall=0.;g.steady=false;g.load=0.
			continue
		var own:bool=p==me
		var at:Vector3=p.visual
		# The last round empties the rifle, and the change that follows sends no message.
		if p.reload>0. and g.load<=0. and p.get("gun")!=null and (own or ear.distance_squared_to(at)<30.*30.) and !reloading(p.eye_pos()):reload_at(p.eye_pos(),p.gun,own,p.reload)
		g.load=p.reload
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
			if p.aiming!=g.aim and p.reload<=0.:hold(pick("raise" if p.aiming else "lower"),-13.,randf_range(.96,1.05))
			if p.steady!=g.steady:tread_at("breath_in" if p.steady else "breath_out",at+Vector3.UP,3.,-8.,own,ear)
			feel(dt,p)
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

# Your own heart, when the breath you hold behind the sight runs out. Running stays
# silent, because the beat covered the steps of whoever was near. Nobody else hears it.
func feel(dt:float,p)->void:
	var air=p.get("breath")
	var h:=clampf((.55-float(air))/.55,0.,1.) if air!=null and p.steady else 0.
	if h<.06:
		pulse=0.;return
	pulse+=dt*lerpf(66.,148.,h)/60.
	if pulse<1.:return
	pulse=fmod(pulse,1.)
	beat.volume_db=lerpf(-24.,-9.,h);beat.pitch_scale=lerpf(.95,1.12,h);beat.play()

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
	pool.clear();echoes.clear();close.clear();strokes.clear();loads.clear();land=null;voices.clear();treads.clear();clicks.clear();gaits.clear()
	bank.clear()

# Metres at which a hunter's own movement can still be made out.
static func carry(p)->float:
	if !p.alive() or p.life<=0:return 0.
	var speed:=Vector2(p.velocity.x,p.velocity.z).length()
	if speed<.35:return 0.
	if p.sliding>0.:return 38.
	if p.posture>1.4:return 4.
	if p.posture>.6:return 11.
	return 36. if p.running else 22. if speed>2.6 else 14.
