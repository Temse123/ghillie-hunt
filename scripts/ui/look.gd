class_name Look
extends RefCounted
# One place for the interface colours, type and boxes. The menus, the in-match
# display and the map all read from here.
const ACCENT=Color("cbe36b")
const INK=Color("0c0f0d")
const TEXT=Color("f4f6f2")
const DIM=Color("a3aaa5")
const FAINT=Color(1,1,1,.11)
const WARN=Color("ffb661")
const RED=Color("ff5b49")
const SHADE=Color(.02,.027,.023,.62)
const HEAD=preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
const BOLD=preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const THIN=preload("res://assets/fonts/BarlowCondensed-Medium.ttf")
const BODY=preload("res://assets/fonts/Barlow-Medium.ttf")
# Digits of equal width keep clocks and round counts from twitching.
static var digits:FontVariation=numerals(BOLD)
static var small_digits:FontVariation=numerals(HEAD)

# Shared by everything that shows text, so letters land on whole pixels.
static var crisp:ShaderMaterial=sharp()
static func sharp()->ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/crisp.gdshader")
	return m
# The same for text that is drawn among other shapes.
static func pixel(on:CanvasItem,p:Vector2)->Vector2:
	var t:=on.get_viewport_transform()*on.get_global_transform()
	return t.affine_inverse()*(t*p).round()

static func numerals(base:Font)->FontVariation:
	var f:=FontVariation.new()
	f.base_font=base
	f.opentype_features={TextServerManager.get_primary_interface().name_to_tag("tnum"):1}
	return f
# Capitals for headings and buttons. Map names keep the case they are given.
static func caps(value:String)->String:return value.to_upper().replace("MAP#","Map#") if !value.contains("Map#") else value.to_upper().replace("MAP#","Map#").replace(" SNOW"," Snow")
static func box(fill:Color,pad:int=14,edge:Color=Color.TRANSPARENT,left:int=0,bottom:int=0)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.border_width_left=left;s.border_width_bottom=bottom
	s.content_margin_left=pad;s.content_margin_right=pad
	s.content_margin_top=6;s.content_margin_bottom=6
	return s
static func rim(fill:Color,edge:Color,width:int=1,pad:int=14)->StyleBoxFlat:
	var s:=box(fill,pad,edge)
	s.set_border_width_all(width)
	return s
