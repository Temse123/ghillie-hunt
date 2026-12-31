class_name HuntRules
extends Resource

const MODES=["Free for All","King of the Hill","Team Deathmatch","Capture the Flag","Infection","Battle Royale","Stalk"]
const MAP_REV=4
# Raise when builds can no longer play together. It travels where older builds
# send MAP_REV, so either side turns the other away with a clear message.
const NET_REV=102
# Map#4 is the only map left. It keeps its number, which the terrain is grown from.
const MAPS={3:"Map#4"}
const MAP=3
const HINT=["Tag more rivals than anyone else.","Control the ring. A contested hill stops scoring.","Score tags together. Friendly fire is off.","Carry their flag home while yours is safe.","The infected convert every survivor they tag.","Stay inside the circle. Last one standing wins.","Hunt the one hunter you hold a contract on for 3 points. Anyone else is worth 1. Someone holds yours."]
const WEATHER=["Clear","Morning mist","Rain"]
const SEASONS=["Summer","Snow"]
const WINTER_WEATHER=["Light snow","Freezing mist","Heavy snow"]
static func winter(r:Dictionary)->bool:return int(r.get("season",0))==1
# The name of a map as players see it, with its season.
static func place(r:Dictionary)->String:return MAPS[MAP]+(" Snow" if winter(r) else "")
static func weathers(r:Dictionary)->Array:return WINTER_WEATHER if winter(r) else WEATHER
const COLORS=[Color("e6e9c7"),Color("66d2f4"),Color("ff9f63")]
const HILLS=[Vector2(0,0),Vector2(44,-34),Vector2(8,66),Vector2(-44,34),Vector2(-4,-70)]
const LIMITS=[7,60,18,3,1,1,15]
# Seconds before a tagged hunter is back. Stalk makes every tag cost something.
const RESPAWN=[3.,3.,3.,3.,3.,3.,10.]
const SIZES=[128,184,256]
static func diameters()->Array:
	var names:=[]
	for rad in SIZES:names.append("%d m"%(rad*2))
	return names
const BASES=[Vector2.ZERO,Vector2(-104,8),Vector2(104,-8)]
const DEFAULT={"aligned_strafe":true,"mode":6,"map":MAP,"season":0,"limit":15,"minutes":8,"max":16,"team_size":8,"respawn":10.0,"protect":2.0,"switch":0,"size":0,"radar":2,"hopping":false,"weather":0,"hour":6,"cycle":10,"rotate":0,"capture":1,"infected":1,"infect_speed":1.14,"infect_hp":1,"infect_gun":0,"br_team":false,"br_gun":0,"shrink":85,"accel":24.0,"brake":26.0,"drag":5.0,"air":11.0,"slide_time":0.68,"slide_drag":1.1,"stamina":9.0,"rate":20,"return":15,"speed":1.0,"drop":1.0,"mag":0,"tracers":false,"ragtime":8,"ragmax":8,"public":false,"warmup":true,"wind":1,"signs":true,"restless":30,"glint":true}
# Rules saved or sent by an earlier version lack the newer ones, or hold a value of
# another kind. Whatever is missing or unusable falls back to its default.
static func complete(r:Dictionary)->Dictionary:
	var out:=r.duplicate(true)
	for id in DEFAULT:
		var v=out.get(id)
		if !(v is bool or v is int or v is float) or (v is float and !is_finite(v)):out[id]=DEFAULT[id]
		elif DEFAULT[id] is bool and !(v is bool):out[id]=v!=0
		elif !(DEFAULT[id] is bool) and v is bool:out[id]=int(v)
	for pair in [["mode",MODES],["season",SEASONS],["size",SIZES],["weather",WEATHER],["radar",[0,1,2]],["switch",[0,1,2]],["wind",[0,1,2]]]:
		out[pair[0]]=clampi(int(out[pair[0]]),0,pair[1].size()-1)
	out.map=MAP
	out.restless=clampi(int(out.restless),0,120)
	return out
static func teamed(r:Dictionary)->bool:
	return r.mode in [1,2,3] or (r.mode==5 and r.br_team)
static func team(m:int,t:int)->String:
	return (["","Survivors","Infected"] if m==4 else ["","Blue","Amber"])[clampi(t,0,2)]
static func capacity(r:Dictionary)->int:
	return mini(r.max,r.team_size*2) if teamed(r) else r.max
static func radius(r:Dictionary)->float:
	return SIZES[clampi(r.size,0,SIZES.size()-1)]
# Map#4 has its own outline, bases and hills. The others share a round field.
static func plan(r:Dictionary)->FieldPlan:return FieldPlan.of(radius(r)) if r.map==3 else null
static func bases(r:Dictionary)->Array:
	var p:=plan(r)
	return [Vector2.ZERO]+p.places(FieldPlan.BASES) if p else BASES
static func hills(r:Dictionary)->Array:
	var p:=plan(r)
	return p.places(FieldPlan.HILLS) if p else HILLS
static func within(r:Dictionary,at:Vector2)->Vector2:
	var p:=plan(r)
	return p.within(at) if p else at.limit_length(radius(r))
# Farthest point of the field from its middle.
static func reach(r:Dictionary)->float:
	var p:=plan(r)
	return p.corner if p else radius(r)
static func title(r:Dictionary)->String:
	return MODES[r.mode]+"    /    "+place(r)
