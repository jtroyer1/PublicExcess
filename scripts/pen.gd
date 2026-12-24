extends RefCounted
## Sticker-style vector drawing on top of CanvasItem: everything gets a fat dark outline.

const INK := Color(0.07, 0.06, 0.055)
var c: CanvasItem
var T := Transform2D.IDENTITY
var flash := 0.0
var alpha := 1.0
var o := 3.5  # outline width


static var _disc: Texture2D
static var _round := {}   # corner radius -> nine-patch texture
var _rid: RID


func _init(ci: CanvasItem) -> void:
	c = ci
	_rid = ci.get_canvas_item()
	ci.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _disc == null:
		_disc = _make_disc(64, 62.0)


## Circles and rounded boxes are by far the most common shapes, so they are drawn
## as one textured quad each instead of being re-tessellated every frame.
static func _make_disc(half: int, r: float) -> Texture2D:
	var im := Image.create(half * 2, half * 2, false, Image.FORMAT_RGBA8)
	for y in half * 2:
		for x in half * 2:
			var d := Vector2(x + 0.5 - half, y + 0.5 - half).length()
			im.set_pixel(x, y, Color(1, 1, 1, clampf(r - d + 0.5, 0.0, 1.0)))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


func _quad(p: Vector2, rx: float, ry: float, col: Color) -> void:
	var s := Vector2(rx, ry) * (64.0 / 62.0)
	c.draw_texture_rect(_disc, Rect2(p - s, s * 2.0), false, col)


func at(pos: Vector2, rot := 0.0, sc := Vector2.ONE) -> void:
	T = Transform2D(rot, sc, 0.0, pos)
	c.draw_set_transform_matrix(T)


func sub(pos: Vector2, rot := 0.0, sc := Vector2.ONE) -> Transform2D:
	var old := T
	T = T * Transform2D(rot, sc, 0.0, pos)
	c.draw_set_transform_matrix(T)
	return old


func pop(old: Transform2D) -> void:
	T = old
	c.draw_set_transform_matrix(T)


func end() -> void:
	T = Transform2D.IDENTITY
	flash = 0.0
	alpha = 1.0
	c.draw_set_transform_matrix(T)


func k(col: Color) -> Color:
	if flash > 0.0:
		var a := col.a
		col = col.lerp(Color(1.9, 1.8, 1.7), flash)
		col.a = a
	col.a *= alpha
	return col


func circ(p: Vector2, r: float, col: Color) -> void:
	_quad(p, r, r, k(col))


func oc(p: Vector2, r: float, col: Color) -> void:
	_quad(p, r + o, r + o, k(INK))
	_quad(p, r, r, k(col))


func ring(p: Vector2, r: float, w: float, col: Color, a0 := 0.0, a1 := TAU) -> void:
	c.draw_arc(p, r, a0, a1, maxi(10, int(r * 0.5)), k(col), w)


func ell(p: Vector2, rx: float, ry: float, col: Color) -> void:
	_quad(p, rx, ry, k(col))


func oell(p: Vector2, rx: float, ry: float, col: Color) -> void:
	ell(p, rx + o, ry + o, INK)
	ell(p, rx, ry, col)


func box(x: float, y: float, w: float, h: float, col: Color) -> void:
	c.draw_rect(Rect2(x, y, w, h), k(col))


func obox(x: float, y: float, w: float, h: float, col: Color) -> void:
	c.draw_rect(Rect2(x - o, y - o, w + o * 2, h + o * 2), k(INK))
	c.draw_rect(Rect2(x, y, w, h), k(col))


func rbox(x: float, y: float, w: float, h: float, r: float, col: Color) -> void:
	var m := maxi(1, int(minf(r, minf(w, h) * 0.5)))
	var tex: Texture2D = _round.get(m)
	if tex == null:
		tex = _make_disc(m + 1, m + 0.5)
		_round[m] = tex
	var e := Vector2(m + 1, m + 1)
	RenderingServer.canvas_item_add_nine_patch(_rid, Rect2(x - 0.5, y - 0.5, w + 1, h + 1), Rect2(Vector2.ZERO, e * 2.0), tex.get_rid(), e, e,
		RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, k(col))


func orbox(x: float, y: float, w: float, h: float, r: float, col: Color) -> void:
	rbox(x - o, y - o, w + o * 2, h + o * 2, r + o, INK)
	rbox(x, y, w, h, r, col)


func ln(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	c.draw_line(a, b, k(col), w)


func oln(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	c.draw_line(a, b, k(INK), w + o * 2)
	_quad(b, w * 0.5 + o, w * 0.5 + o, k(INK))
	c.draw_line(a, b, k(col), w)
	_quad(b, w * 0.5, w * 0.5, k(col))


func poly(pts: PackedVector2Array, col: Color) -> void:
	c.draw_colored_polygon(pts, k(col))


func opoly(pts: PackedVector2Array, col: Color) -> void:
	c.draw_colored_polygon(pts, k(col))
	var cl := pts.duplicate()
	cl.append(pts[0])
	c.draw_polyline(cl, k(INK), o)


func star(p: Vector2, r: float, col: Color, n := 5, inner := 0.45, rot := -PI * 0.5) -> void:
	var pts := PackedVector2Array()
	for i in n * 2:
		pts.append(p + Vector2.from_angle(rot + i * PI / n) * (r if i % 2 == 0 else r * inner))
	opoly(pts, col)


func txt(p: Vector2, s: String, size: int, col: Color, outline := 0) -> void:
	G.text(c, p, s, size, k(col), 1, outline)


func shadow(rx: float, y := 0.0) -> void:
	ell(Vector2(0, y), rx, rx * 0.36, Color(0, 0, 0, 0.42))


## Two googly eyes looking along d.
func eyes(p: Vector2, gap: float, r: float, d: Vector2, angry := false, iris := INK) -> void:
	for s in [-1.0, 1.0]:
		var e := p + Vector2(gap * s, 0)
		var w := minf(o, r * 0.24)
		_quad(e, r + w, r + w, k(INK))
		_quad(e, r, r, k(Color(1, 1, 1)))
		circ(e + d * r * 0.42, r * 0.52, iris)
		if angry:
			ln(e + Vector2(-r * 1.15 * s, -r * 0.5), e + Vector2(r * 1.15 * s, -r * 1.3), maxf(2.0, r * 0.42), INK)
