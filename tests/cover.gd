extends SceneTree
const R=preload("res://resources/rules.gd")
const L=preload("res://scripts/world/valley.gd")
func _initialize()->void:run.call_deferred()
func run()->void:
	var field:=L.new()
	root.add_child(field)
	await field.build(R.DEFAULT,true)
	var trees:=0
	var shrubs:=0
	for point in field.cover:
		if Vector2(point.x,point.z).length()>64:continue
		if point.y<3:trees+=1
		if point.y==3:shrubs+=1
	var mean:float=field.height_sum/field.grass_count
	print("Central 64 m radius. Trees ",trees," bushes ",shrubs," grass clumps ",field.grass_count," clumps at least 1 m ",field.tall_count," mean top ",mean)
	var good:=trees>=288 and shrubs>216 and field.grass_count>49952 and field.tall_count>=23040
	quit(0 if good else 1)
