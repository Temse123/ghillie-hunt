extends SceneTree
const V=preload("res://scripts/movement/view.gd")
const P=preload("res://scripts/settings/preferences.gd")
const R=preload("res://resources/rules.gd")
const S=preload("res://scenes/hunter.tscn")
var checks:=0
var worst:=0.0
var closest:=INF
var max_y:=0.
const Gun=preload("res://scripts/combat/rifle.gd")
var bad:=0
func _initialize()->void:run.call_deferred()
func run()->void:
	var view:=SubViewport.new()
	view.own_world_3d=true
	root.add_child(view)
	var p=S.instantiate()
	view.add_child(p)
	p.deploy(Vector3(0,0,0),R.DEFAULT)
	var c:=V.new()
	c.cfg=P.new()
	view.add_child(c)
	c.reset(p)
	for resolution in [Vector2i(1280,720),Vector2i(1440,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3440,1440)]:
		view.size=resolution
		await process_frame
		var center:=Vector2(resolution)*.5
		for model in 3:
			p.gun=model
			for f in [60,90,120]:
				c.cfg.values.fov=f
				for w in [55,70,90]:
					c.cfg.values.weapon_fov=w
					c.reset(p)
					c.frame(.016,p,true)
					# The muzzle must clear the reticle. Test the physical firing line
					# against center separately from the cosmetic first-person mesh.
					var pix:=c.unproject_position(c.weapon.to_global(c.weapon.muzzle))
					var clearance:float=(pix.y-center.y)/resolution.y
					closest=minf(closest,clearance)
					if clearance<.045 or clearance>.19 or pix.x<center.x:bad+=1
					var miss:=c.unproject_position(p.eye_pos()+p.aim_dir()*40.).distance_to(center)
					if miss>.1:bad+=1
					worst=maxf(worst,miss)
					var glass:=c.unproject_position(c.weapon.to_global(Gun.EYEPIECE))/Vector2(resolution)
					if glass.x<.61 or glass.x>.75 or glass.y<.70 or glass.y>.81:bad+=1
					for j in 32:
						var point:=Vector2.from_angle(j*TAU/32.)*float(Gun.RADIUS[model])*1.07
						var rim:=c.unproject_position(c.weapon.to_global(Gun.EYEPIECE+Vector3(point.x,point.y,0.)))
						var q:=rim/Vector2(resolution)
						max_y=maxf(max_y,q.y)
						if q.x>.90 or q.x<.5 or q.y<.52 or q.y>.97:bad+=1
						if rim.x>resolution.x-256 and rim.y>resolution.y-105:bad+=1
					checks+=1
				c.ads=true
				for i in 3:
					c.zoom=i
					for j in 60:c.frame(.016,p,true)
					var ratio:=tan(deg_to_rad(f*.5))/tan(deg_to_rad(c.fov*.5))
					p.pitch=c.pitch+c.sway.y;p.yaw=c.yaw+c.sway.x
					var diff:float=c.project_ray_normal(center).distance_to(p.aim_dir())
					if !c.scoped or absf(ratio-c.LEVELS[i])>.01 or diff>.0001:bad+=1
					checks+=1
	print("OPTICS ",checks," checks, ",bad," failures, maximum firing line error ",worst," px, min barrel clearance ",closest," max eyepiece edge ",max_y)
	quit(0 if !bad else 1)
