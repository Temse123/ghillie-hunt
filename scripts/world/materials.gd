extends RefCounted
# The same imported texture resources back all instances, including the gear preview.
static func pbr(mat:ShaderMaterial,prefix:String,asset:String,res:String="2k",height:bool=false)->void:
	var types:={"d":"diff","n":"nor_gl","arm":"arm"}
	if height:types["h"]="disp"
	for suffix in types:
		mat.set_shader_parameter(prefix+"_"+suffix,load("res://assets/pbr/%s_%s_%s.jpg"%[asset,types[suffix],res]))

static func forest_floor(mat:ShaderMaterial)->void:
	pbr(mat,"duff","forrest_ground_01","2k",true)
	pbr(mat,"litter","forest_leaves_02","2k",true)
	pbr(mat,"mud","stony_dirt_path","2k",true)

static func surface(asset:String,res:String,rock:bool=false)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/bark.gdshader")
	pbr(mat,"base",asset,res)
	mat.set_shader_parameter("boulder",rock)
	return mat
