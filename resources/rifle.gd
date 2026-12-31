class_name FieldRifle
extends Resource

@export var title:String
@export var style:int
@export var capacity:int
@export var cycle:float
@export var reload_time:float
@export var aim_time:float
@export var speed:float
@export var gravity:float
@export var life:float
@export var kick:float
@export var weight:float

func _init(i:int=0)->void:
	style=i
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
