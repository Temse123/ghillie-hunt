class_name FieldRifle
extends Resource
# One rifle with everything fitted to it. Get them from Kit.rifle, which keeps
# one of each, and never change the numbers of one that is handed out.

@export var title:String
@export var style:int
@export var build:int
@export var capacity:int
@export var cycle:float
@export var reload_time:float
@export var aim_time:float
@export var speed:float
@export var gravity:float
@export var life:float
@export var kick:float
# Share of walking speed that is left with this rifle in hand.
@export var weight:float
# How far wind carries the round, how quickly the rifle answers the hands, how
# much it wanders in them, and both again once it rests on something.
@export var drift:float
@export var heft:float
@export var sway:float
@export var rested_sway:float
@export var rested_kick:float
# How far a shot carries to animals, in metres, and how much it shows.
@export var noise:float
@export var flash:float
@export var dust:float
@export var powers:Array=[4,8,12]
@export var muzzle:int

const PATTERN=["M24A2 pattern  •  7.62 NATO","Barrett MRAD pattern  •  7.62 NATO","AWM pattern  •  .338 Lapua Magnum"]

func _init(i:int=0,fitted:int=0)->void:
	style=i
	build=fitted
	title=["Alder  •  Classic Marksman","Merlin  •  Modern Tactical","Cairn  •  Heavy Precision"][i]
	capacity=[5,7,4][i]
	cycle=[1.05,0.84,1.38][i]
	reload_time=[2.18,2.46,2.67][i]
	aim_time=[0.17,0.13,0.23][i]
	speed=[340.0,305.0,405.0][i]
	gravity=[6.5,7.2,5.8][i]
	life=[3.4,3.1,4.1][i]
	kick=[0.052,0.035,0.075][i]
	weight=[1.0,1.04,0.94][i]
	drift=[1.0,1.15,.75][i]
	heft=[1.,1.18,.78][i]
	sway=1.;rested_sway=1.;rested_kick=1.
	noise=75.;flash=1.;dust=1.
	for slot in Parts.SLOTS.size():
		var part:int=Parts.at(fitted,slot)
		var change:Dictionary=Parts.EFFECT[slot][part]
		for id in change:
			if id=="powers":powers=change[id]
			elif id=="rounds":capacity+=change[id][i]
			else:set(id,float(get(id))*change[id])
	muzzle=Parts.at(fitted,Parts.MUZZLE)
