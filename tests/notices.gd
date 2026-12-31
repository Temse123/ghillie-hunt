extends SceneTree
func _initialize()->void:
	var doc:=FileAccess.open("res://documentation/Godot-Notices.txt",FileAccess.WRITE)
	doc.store_line("Godot Engine "+Engine.get_version_info().string+"\n")
	doc.store_line(Engine.get_license_text())
	doc.store_line("\nThird-party component attributions\n")
	for item in Engine.get_copyright_info():
		doc.store_line("\n"+item.name)
		for part in item.parts:
			doc.store_line(part.license)
			for author in part.copyright:doc.store_line("Copyright "+str(author))
	for license in Engine.get_license_info():
		doc.store_line("\n"+str(license)+"\n")
		doc.store_line(Engine.get_license_info()[license])
	doc.close()
	quit()
