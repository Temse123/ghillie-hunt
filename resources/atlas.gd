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
# The same maps in snow.
const SNOW=[
	"The mixed woodland in winter. Snow lies on the ridge and the meadow, and the ground stays dark under thick trees. The leaves have turned brown but still hide you. The pond and river have ice along the banks.",
	"Pine forest under snow. White branches and dark trunks break up every outline, and the ground is bare under the closest trees. Pale suits suit the clearings, darker ones the woods.",
	"Dry, frosted grass under brown trees, on the deepest dips and rises. Snow fills the open ground, so choose where you cross it with care.",
	"The farmland under snow. The flower field stands dry and brown, the roofs are white, and the towers see far over open ground. The woods in the north and east stay darkest.",
]
static func about(i:int,season:int=0)->String:
	var list:Array=SNOW if season else TEXT
	return list[i] if i>=0 and i<list.size() else ""
static func photo(i:int,season:int=0)->Texture2D:return picture("map%d%s"%[i+1,"-snow" if season else ""])
static func layout(i:int,season:int=0)->Texture2D:return picture("map%d%s-layout"%[i+1,"-snow" if season else ""])
static var kept:Dictionary={}
static func picture(id:String)->Texture2D:
	if !kept.has(id):
		var path:="res://resources/maps/"+id+".webp"
		kept[id]=load(path) if ResourceLoader.exists(path) else null
	return kept[id]
