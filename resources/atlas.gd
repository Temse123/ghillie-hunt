class_name MapAtlas
extends Resource
# What the Maps tab says and shows, one text for each entry of HuntRules.MAPS.
# The pictures are resources/maps/mapN.webp and mapN-layout.webp, counted from 1
# and taken with tests/atlas.gd. A missing text or picture leaves its place empty.
const TEXT=[
	"Mixed woodland with green grass and gentle hills. The open ridge in the north, with its lookout tower, watches over the middle. The pond, the river and the closest woods are in the south. A good map to start on.",
	"Mostly pine forest on rolling ground. Low branches cut long views short, so gaps between the trunks and the paths matter most. The ridge and tower in the north give the widest view, and the river runs through the woods in the south.",
	"Tall golden grass under broadleaf trees. The dips and rises are deeper than on Map#1 and Map#2, so you can cross open ground out of sight and lose a target just as fast. The pond and river lie in the south, the ridge and tower in the north.",
	"Open farmland with long views. A village with a two-storey hall in the west, houses in the east and barns in the south, all of which you can enter. Four very tall towers have ramps to a sniping deck. Hide in the tall grass, the yellow flower field, or the dense woods along the north and east.",
]
static func about(i:int)->String:return TEXT[i] if i>=0 and i<TEXT.size() else ""
static func photo(i:int)->Texture2D:return picture("map%d"%(i+1))
static func layout(i:int)->Texture2D:return picture("map%d-layout"%(i+1))
static var kept:Dictionary={}
static func picture(id:String)->Texture2D:
	if !kept.has(id):
		var path:="res://resources/maps/"+id+".webp"
		kept[id]=load(path) if ResourceLoader.exists(path) else null
	return kept[id]
