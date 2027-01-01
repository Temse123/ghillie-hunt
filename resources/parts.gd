class_name Parts
extends RefCounted
# What can be fitted to a rifle. A build is one number with two bits for every
# slot, so it travels in the kit, in each snapshot and with each shot. Zero is the
# rifle as it comes. New parts go at the end of a slot, new slots after the last.
enum {MUZZLE,BARREL,OPTIC,SUPPORT,MAGAZINE}
const SLOTS=["Muzzle","Barrel","Scope","Support","Magazine"]
const NAMES=[
	["Standard","Suppressor","Heavy brake"],
	["Standard","Short","Long match"],
	["4–12×","Light 2–8×","Long range 6–20×"],
	["None","Bipod","Hand stop"],
	["Standard","Extended","Quick pull"]]
const TELL=[
	["The muzzle this rifle comes with.","Muffles the shot and hides the flash. The rifle gets longer and slower to raise.","Takes almost half the kick away. Louder, with a big flash and more dust."],
	["The barrel this rifle comes with.","Quick to raise and easier to run with. Slower bullets that drop and drift more.","Faster, flatter bullets and a steadier hold. Slow to raise."],
	["The scope this rifle comes with.","Comes up quickly and shows more of the field. Less zoom.","Reaches much further. Slower to come up."],
	["Nothing under the barrel.","Very steady and little kick when you lie down or rest the rifle. Slower on the move.","Steadier on your feet and quicker to raise. No help when rested."],
	["The magazine this rifle comes with.","More rounds. Slower to change and a little heavier.","Fast to change. One round fewer."]]
# Each number multiplies the rifle's own. Rounds are added, one figure per rifle.
const EFFECT=[
	[{},{"kick":.84,"noise":.38,"flash":0.,"dust":.45,"aim_time":1.12,"heft":.92,"weight":.985},{"kick":.56,"noise":1.25,"flash":1.9,"dust":1.8,"aim_time":1.04}],
	[{},{"speed":.90,"drift":1.16,"aim_time":.84,"heft":1.14,"sway":1.14,"weight":1.03,"kick":1.08},{"speed":1.11,"drift":.88,"aim_time":1.16,"heft":.88,"sway":.90,"weight":.97,"life":1.05}],
	[{},{"powers":[2,4,8],"aim_time":.84,"heft":1.04,"weight":1.01},{"powers":[6,12,20],"aim_time":1.15,"heft":.96,"weight":.99}],
	[{},{"rested_sway":.48,"rested_kick":.55,"heft":.94,"weight":.975,"aim_time":1.05},{"sway":.80,"aim_time":.92,"kick":.94}],
	[{},{"rounds":[5,3,3],"reload_time":1.15,"weight":.985,"heft":.97},{"rounds":[-1,-1,-1],"reload_time":.80}]]

static func at(build:int,slot:int)->int:
	return mini((build>>(slot*2))&3,2)
static func with(build:int,slot:int,part:int)->int:
	return (build&~(3<<(slot*2)))|(clampi(part,0,2)<<(slot*2))
static func valid(build:int)->bool:
	if build<0 or build>=1<<(SLOTS.size()*2):return false
	for slot in SLOTS.size():
		if (build>>(slot*2))&3>2:return false
	return true
static func words(build:int)->String:
	var list:=[]
	for slot in SLOTS.size():
		if at(build,slot):list.append(NAMES[slot][at(build,slot)])
	return ", ".join(list)
