extends SceneTree
func _initialize()->void:
	for c in ["RenderingServer","PhysicalBone3D","PhysicalBoneSimulator3D","Environment","Viewport","AudioStreamWAV"]:
		var a:PackedStringArray=[]
		for d in ClassDB.class_get_method_list(c,true):
			if c in ["RenderingServer","Viewport"] and !d.name.contains("shadow") and !d.name.contains("ssao") and !d.name.contains("ssil") and !d.name.contains("anisotropic") and !d.name.contains("render_time"):continue
			if c=="Environment":continue
			if d.name in ["environment_set_ssao_quality","environment_set_ssil_quality","directional_shadow_atlas_set_size"]:print(d.name,d.args.map(func(k):return k.name))
			a.append(d.name)
		print(c,": ",", ".join(a))
	quit()
