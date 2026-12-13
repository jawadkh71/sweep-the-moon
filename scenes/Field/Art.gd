extends RefCounted

const GROUND := preload("res://art/basin.webp")
const WORLDS := preload("res://art/worlds.webp")
const ATLAS := preload("res://art/field_atlas.png")
const REGIONS := [Rect2(46,0,442,455),Rect2(506,0,500,448),Rect2(1015,91,520,302),
	Rect2(10,496,478,498),Rect2(514,455,464,567),Rect2(1009,450,527,570)]
const TINTS := [Color.WHITE,Color("#ffb399"),Color("#ffdc9e"),Color("#dfc3ff"),Color("#87caff"),Color("#ffd27e")]

static func terrain(canvas: CanvasItem, rect: Rect2, sector: int, tint := Color.WHITE) -> void:
	if sector == 0:
		canvas.draw_texture_rect(GROUND,rect,false,tint)
		return
	var cell := Vector2(WORLDS.get_size()) / Vector2(3,2)
	var tile := Rect2(Vector2(sector%3,floori(sector/3.0))*cell,cell).grow(-2)
	canvas.draw_texture_rect_region(WORLDS,rect,tile,tint)

static func sprite(canvas: CanvasItem, id: int, foot: Vector2, width: float, tint := Color.WHITE, flip := false) -> void:
	var src: Rect2 = REGIONS[id]
	var scale_size := Vector2(width, width * src.size.y/src.size.x)
	var rect := Rect2(foot-Vector2(scale_size.x*0.5,scale_size.y*0.88),scale_size)
	if flip:
		canvas.draw_set_transform(foot,0,Vector2(-1,1))
		canvas.draw_texture_rect_region(ATLAS, Rect2(rect.position-foot,scale_size),src,tint)
		canvas.draw_set_transform(Vector2.ZERO)
	else:
		canvas.draw_texture_rect_region(ATLAS,rect,src,tint)

static func tag(canvas: CanvasItem, at: Vector2, words: String, color: Color, px := 12) -> void:
	var font := ThemeDB.fallback_font
	var length := font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	canvas.draw_rect(Rect2(at-Vector2(length/2+6,px+3),Vector2(length+12,px+9)),Color(0.025,0.05,0.08,0.87))
	canvas.draw_line(at+Vector2(-length/2-6,5),at+Vector2(length/2+6,5),Color(color,0.73),1)
	canvas.draw_string(font,at-Vector2(length/2,0),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
