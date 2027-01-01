class_name Kit
extends Resource
const Rifle=preload("res://resources/rifle.gd")
const NAMES=["Woodland Green","Deep Forest","Grassland","Dry Grass","Autumn Woodland","Moss and Earth","Multicam Vegetation","Olive Scrim","Pine Forest","Alpine","Tan Strand","Olive Strand","Timber Strand","Straw Strand","Ash Strand","White Strand","Black Strand","Gunmetal Strand","White Leaf","Black Leaf","Gunmetal Leaf"]
# Suits from STRANDS up to LEAVES hang in loose yarn. All others wear leaves.
const STRANDS=10
const LEAVES=18
# Suit numbers travel between players, so new suits go at the end. Menus use
# this order, with the leaf suits first and the yarn after them.
const ORDER=[0,1,2,3,4,5,6,7,8,9,18,19,20,10,11,12,13,14,15,16,17]
# From here on a set is one colour all over, with gloves, boots and webbing to match.
const PLAIN=15
# The second yarn colour woven through each strand suit.
const ACCENT=["7b7c42","a3946a","5d6239","8d8755","6a6d52","eae7e1","31302e","646767"]
# The one-colour sets lean slightly warm, because blue sky light cools them in the field.
# Calibrated for the earth, straw and shaded leaf ranges of the three valleys.
const CLOTH=[
	["333b22","525f32","788149","675237","afa171"],
	["1f2b1b","35442a","526238","645d3e","29361e"],
	["48532c","7d893e","9eaa5d","a3985a","cabb79"],
	["56452d","887343","ac9354","c1aa68","d8c992"],
	["4b3b21","78532c","9a6230","ba8a49","6e703d"],
	["30341f","4b502d","615039","736740","928d52"],
	["393c2a","716d44","4f593a","afa575","70543a"],
	["404432","5c6039","787449","95915f","505340"],
	["202d21","354b32","455f3b","574c33","74805a"],
	["40473e","566457","747966","909789","aaa997"],
	["66563c","9f8b64","b9a57c","ccba94","ae986f"],
	["45462e","6b6a47","84815a","9c966f","77734e"],
	["3e352a","62533f","7a6a51","91816a","554736"],
	["75684a","ac9a6b","c4b387","d6c9a3","b6a475"],
	["4b4940","77736a","95907f","b0aa97","837e6f"],
	["d0cdc6","e1dfd9","eeece7","f6f4f0","d9d6cf"],
	["171716","242322","343332","464543","2b2a29"],
	["323332","454645","5a5c5c","707272","4f5150"],
	["c9c6bf","d9d7d1","e6e4df","edebe8","d1cfc8"],
	["161615","232221","323130","444341","292928"],
	["303130","434443","575959","6c6e6e","4c4e4d"]]
static var rifles:Array=[Rifle.new(0),Rifle.new(1),Rifle.new(2)]
# A rifle with the given parts on it. `rifles` are the same three without any.
static var fitted:Dictionary={}
static func rifle(gun:int,build:int=0)->FieldRifle:
	if build==0:return rifles[gun]
	var key:=build*4+gun
	if !fitted.has(key):fitted[key]=Rifle.new(gun,build)
	return fitted[key]
# The number a rifle carries instead of a suit when nothing is wrapped round it.
const BARE=250
# A kit is suit, rifle, wrap and what is fitted. Three numbers mean nothing is.
static func full(gear:Array)->Array:return gear.slice(0,3)+[gear[3] if gear.size()>3 else 0]
static func wrapped(suit:int,wrap:int)->int:return suit if wrap==-1 else BARE if wrap==-2 else wrap
static func tint(i:int,j:int)->Color:
	return Color(CLOTH[clampi(i,0,CLOTH.size()-1)][j%5])
static func limit(i:int)->int:
	return clampi(i,0,NAMES.size()-1)
static func strand(i:int)->bool:return i>=STRANDS and i<LEAVES
static func plain(i:int)->bool:return i>=PLAIN and i<BARE
# The suit whose pattern of leaves or yarn this one is cut from.
static func cut(i:int)->int:return i if i<PLAIN else PLAIN-1 if strand(i) else 0
# A part in the suit's own colours. Light and dark details stay apart, and
# openings such as the bore stay dark.
static func coat(i:int,c:Color)->Color:
	var l:=c.get_luminance()
	if l<.035:return c
	return Color(tint(i,0).lerp(tint(i,2),smoothstep(.05,.6,l)),c.a)
