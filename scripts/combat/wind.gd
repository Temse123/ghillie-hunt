class_name Wind
extends RefCounted
# The air over the whole field, in metres a second. It follows from the rules and
# the shared match clock alone, so every machine works out the same wind. Hashes
# are whole numbers, because they come out alike on every processor.
# The wind right now. Grass, snow, smoke and sound may read it; only the host's
# value at the moment of a shot ever moves a bullet.
static var now:=Vector3(1.2,0.,.5)
const MEAN=[0.,1.5,4.2]
const GUST=[0.,1.1,3.2]
const CALM=[1.,.6,1.2]

static func grain(i:int,salt:int)->float:
	var h:int=(i*374761393+salt*668265263)&0x7fffffff
	h=((h^(h>>13))*1274126177)&0x7fffffff
	return float((h^(h>>16))&0xffff)/65535.
static func drift(t:float,salt:int)->float:
	var i:=floori(t)
	return lerpf(grain(i,salt),grain(i+1,salt),smoothstep(0.,1.,t-i))

static func at(rules:Dictionary,clock:float)->Vector3:
	var level:=clampi(int(rules.get("wind",1)),0,2)
	if level==0:return Vector3.ZERO
	# The heading wanders over minutes, the strength over half a minute, and a
	# gust builds and dies away in a few seconds.
	var way:=drift(clock/700.,3)*TAU*1.5+(drift(clock/64.,5)-.5)*1.4+(drift(clock/9.,7)-.5)*.3
	var force:float=MEAN[level]*(.6+.8*drift(clock/34.,11))+GUST[level]*pow(drift(clock/6.5,13),3.)
	force*=CALM[clampi(int(rules.get("weather",0)),0,2)]
	return Vector3(cos(way),0.,sin(way))*force

# Nothing to a stiff breeze as 0 to 1, for anything that sways or whistles.
static func force()->float:return clampf(now.length()/8.,0.,1.)
