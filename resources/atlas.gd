class_name MapAtlas
extends Resource
# What the Maps tab says and shows, one text for each season. The pictures are
# taken with tests/atlas.gd. A missing text or picture leaves its place empty.
const TEXT=[
	"Open farmland with long views. A village with a two-storey hall in the west, houses in the east and barns in the south, all of which you can enter. Four very tall towers have ramps to a sniping deck. Hide in the tall grass, the yellow flower field, or the dense woods along the north and east.",
	"The farmland under snow. The flower field stands dry and brown, the roofs are white, and the towers see far over open ground. The woods in the north and east stay darkest.",
]
static func about(season:int)->String:return TEXT[season] if season>=0 and season<TEXT.size() else ""
static func photo(season:int)->Texture2D:return picture("map4"+["","-snow"][season]) if season in [0,1] else null
static func layout(season:int)->Texture2D:return picture("map4"+["","-snow"][season]+"-layout") if season in [0,1] else null
static var kept:Dictionary={}
static func picture(id:String)->Texture2D:
	if !kept.has(id):
		var path:="res://resources/maps/"+id+".webp"
		kept[id]=load(path) if ResourceLoader.exists(path) else null
	return kept[id]
