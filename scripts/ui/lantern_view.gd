class_name LanternView
extends Control
## 소울 랜턴 강화 창의 가운데 그림: 가운데 랜턴 원 + 다섯 부위 영혼 원(투구·장갑·갑옷·신발·반지) + 연결선.
## 원을 누르면 고른다. 새기면 원에서 랜턴으로 빛이 빨려 들어가고 불꽃이 크게 일렁인다.

signal picked(id: String)

var font: Font
var font_b: Font
var selected := "gloves"
var _anim_id := ""
var _anim_t := 0.0
var _t := 0.0

## (12-02) 다섯 부위: 투구는 위, 장갑·갑옷은 양옆, 신발·반지는 아래
const POS := {"helm": Vector2(0, -1.15), "gloves": Vector2(-1.0, -0.3), "armor": Vector2(1.0, -0.3), "boots": Vector2(-0.62, 1.0), "ring": Vector2(0.62, 1.0)}
const SMALL_R := 62.0
const BIG_R := 112.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(560, 500)

func _process(delta: float) -> void:
	_t += delta
	if _anim_t > 0.0:
		_anim_t = maxf(0.0, _anim_t - delta)
	queue_redraw()

## 새기기 성공 연출
func play_imprint(id: String) -> void:
	_anim_id = id
	_anim_t = 0.9

func _center() -> Vector2:
	return size * 0.5

func _circle_pos(id: String) -> Vector2:
	var d: Vector2 = POS[id]
	return _center() + Vector2(d.x * minf(200.0, size.x * 0.36), d.y * minf(158.0, size.y * 0.33))

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_pick_at((ev as InputEventMouseButton).position)
	elif ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed:
		_pick_at((ev as InputEventScreenTouch).position)

func _pick_at(p: Vector2) -> void:
	if p.distance_to(_center()) <= BIG_R + 6.0:
		selected = "core"
		picked.emit("core")
		accept_event()
		return
	for id: String in Game.LANTERN_ORDER:
		if p.distance_to(_circle_pos(id)) <= SMALL_R + 6.0:
			selected = id
			picked.emit(id)
			accept_event()
			return

func _draw() -> void:
	var c := _center()
	var violet := Color(0.66, 0.5, 0.95)
	# 연결선 (가운데 원 가장자리 → 각인 원 가장자리)
	for id: String in Game.LANTERN_ORDER:
		var cp := _circle_pos(id)
		var col: Color = Game.LANTERN[id]["color"]
		var dir := (cp - c).normalized()
		var a := c + dir * (BIG_R + 2.0)
		var b := cp - dir * (SMALL_R + 2.0)
		var on := Game.lantern(id) > 0
		draw_line(a, b, Color(col.r, col.g, col.b, 0.55 if on else 0.22), 2.0, true)
		# 새긴 단계만큼 선 위로 빛 알갱이가 랜턴 쪽으로 흐른다
		if on:
			var k := fposmod(_t * 0.45 + float(Game.LANTERN_ORDER.find(id)) * 0.25, 1.0)
			draw_circle(b.lerp(a, k), 2.6, Color(col.r, col.g, col.b, 0.8))
	# 새기기 연출: 원 → 랜턴 빛줄기
	if _anim_t > 0.0 and _anim_id != "" and _anim_id != "core":
		var ac: Color = Game.LANTERN[_anim_id]["color"]
		var src := _circle_pos(_anim_id)
		var prog := clampf(1.0 - (_anim_t - 0.3) / 0.6, 0.0, 1.0)
		var head := src.lerp(c, prog)
		draw_line(src, head, Color(ac.r, ac.g, ac.b, 0.9 * minf(1.0, _anim_t * 2.0)), 6.0, true)
		draw_circle(head, 9.0, Color(1, 1, 1, 0.85 * minf(1.0, _anim_t * 2.0)))
	# 가운데 원
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	var burst := 0.0
	if _anim_t > 0.0 and _anim_t < 0.35:
		burst = _anim_t / 0.35
	draw_circle(c, BIG_R + 14.0 + 10.0 * burst, Color(violet.r, violet.g, violet.b, 0.05 + 0.03 * pulse + 0.2 * burst))
	draw_circle(c, BIG_R, Color(0.16, 0.12, 0.24, 0.92))
	if selected == "core":
		draw_circle(c, BIG_R + 9.0, Color(violet.r, violet.g, violet.b, 0.14 + 0.06 * sin(_t * 3.0)))
		draw_circle(c, BIG_R, Color(0.16, 0.12, 0.24, 0.92))
	draw_arc(c, BIG_R, 0, TAU, 72, Color(violet.r, violet.g, violet.b, 1.0 if selected == "core" else 0.85), 1.5, true)
	# 점선 고리 (천천히 돈다)
	var dash := 36
	for i in dash:
		var a0 := TAU * float(i) / float(dash) + _t * 0.12
		draw_arc(c, BIG_R - 20.0, a0, a0 + TAU / float(dash) * 0.5, 4, Color(violet.r, violet.g, violet.b, 0.6), 1.2, true)
	_draw_lantern(c + Vector2(0, -20), 1.0 + 0.25 * burst)
	_text(c + Vector2(0, 62), "랜턴 본체  %d / %d" % [Game.core_lv(), Game.CORE_MAX], 15, Color(0.92, 0.9, 1.0), true)
	_text(c + Vector2(0, 84), Game.core_text(Game.core_lv()) if Game.core_lv() > 0 else "눌러서 키우기", 12, Color(0.8, 0.72, 1.0), false)
	# 각인 원 네 개
	for id: String in Game.LANTERN_ORDER:
		_draw_slot(id)

func _draw_lantern(p: Vector2, flame_k: float) -> void:
	var brass := Color(0.74, 0.62, 0.42)
	var dark := Color(0.13, 0.1, 0.18)
	# 고리
	draw_arc(p + Vector2(0, -62), 11.0, 0, TAU, 24, brass, 4.0, true)
	# 지붕
	draw_colored_polygon(PackedVector2Array([p + Vector2(-26, -42), p + Vector2(26, -42), p + Vector2(14, -52), p + Vector2(-14, -52)]), brass)
	# 몸통 (위가 조금 넓은 사다리꼴)
	var body := PackedVector2Array([p + Vector2(-30, -42), p + Vector2(30, -42), p + Vector2(24, 34), p + Vector2(-24, 34)])
	draw_colored_polygon(body, dark)
	var outline := body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, brass, 4.0, true)
	# 받침
	draw_colored_polygon(PackedVector2Array([p + Vector2(-32, 34), p + Vector2(32, 34), p + Vector2(38, 46), p + Vector2(-38, 46)]), brass)
	# 영혼 불꽃 (물방울 모양, 일렁임)
	var wob := sin(_t * 6.0) * 1.5
	var fs := 1.0 * flame_k + 0.04 * sin(_t * 3.1)
	var fc := p + Vector2(0, 2)
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * float(i) / 24.0
		var r := 14.0 * fs
		var x := sin(a) * r
		var y := cos(a) * r
		if y < 0.0:
			y *= 2.0 - 0.4 * absf(sin(a))   # 위쪽은 뾰족하게
			x *= 1.0 + y / (60.0 * fs)
			x += wob * (-y / 30.0)
		pts.append(fc + Vector2(x, y))
	draw_circle(fc, 26.0 * fs, Color(0.72, 0.5, 1.0, 0.18))
	draw_colored_polygon(pts, Color(0.74, 0.52, 1.0))
	var inner := PackedVector2Array()
	for q in pts:
		inner.append(fc + (q - fc) * 0.5 + Vector2(0, 3))
	draw_colored_polygon(inner, Color(0.93, 0.86, 1.0))

func _draw_slot(id: String) -> void:
	var cp := _circle_pos(id)
	var lt: Dictionary = Game.LANTERN[id]
	var col: Color = lt["color"]
	var lv := Game.lantern(id)
	var sel := id == selected
	if sel:
		draw_circle(cp, SMALL_R + 9.0, Color(col.r, col.g, col.b, 0.14 + 0.06 * sin(_t * 3.0)))
	draw_circle(cp, SMALL_R, Color(col.r * 0.22, col.g * 0.22, col.b * 0.26, 0.94))
	draw_arc(cp, SMALL_R, 0, TAU, 56, Color(col.r, col.g, col.b, 1.0 if sel else 0.75), 1.5 if sel else 1.0, true)
	_draw_icon(String(lt["icon"]), cp + Vector2(0, -24), col)
	_text(cp + Vector2(0, 8), String(lt["name"]), 15, col.lightened(0.15), true)
	_text(cp + Vector2(0, 28), "%d / %d" % [lv, Game.LANTERN_MAX], 14, Color(0.9, 0.92, 0.96), false)
	# 단계 알갱이 10개 (영혼 구슬이 드는 단계는 조금 크게)
	var w := 5.6
	var x0 := cp.x - w * 4.5
	for i in Game.LANTERN_MAX:
		var dp := Vector2(x0 + float(i) * w, cp.y + 40.0)
		draw_circle(dp, 1.6 if i + 1 < Game.ORB_FROM else 2.0, Color(col.r, col.g, col.b, 0.95) if i < lv else (Color(0.78, 0.6, 1.0, 0.3) if i + 1 >= Game.ORB_FROM else Color(1, 1, 1, 0.16)))
	# 각인 홈 두 개 (5·10단계): 고름 = 금색, 고를 수 있음 = 금색 테두리, 아직 = 흐림
	var gold := Color(0.95, 0.78, 0.4)
	for k in 2:
		var tier: int = [5, 10][k]
		var gp := Vector2(cp.x - 8.0 + 16.0 * float(k), cp.y + 51.0)
		var dia := PackedVector2Array([gp + Vector2(0, -4.5), gp + Vector2(4.5, 0), gp + Vector2(0, 4.5), gp + Vector2(-4.5, 0), gp + Vector2(0, -4.5)])
		if Game.inscribed(id, tier) >= 0 and lv >= tier:
			draw_colored_polygon(dia, gold)
		elif lv >= tier:
			draw_polyline(dia, Color(gold.r, gold.g, gold.b, 0.6 + 0.4 * sin(_t * 4.0)), 1.2, true)
		else:
			draw_polyline(dia, Color(1, 1, 1, 0.2), 1.0, true)

## 얇은 선 아이콘 (두 칼·불꽃·방패·하트)
func _draw_icon(kind: String, p: Vector2, col: Color) -> void:
	var lw := 1.6
	match kind:
		"swords":
			draw_line(p + Vector2(-10, 10), p + Vector2(10, -10), col, lw, true)
			draw_line(p + Vector2(10, 10), p + Vector2(-10, -10), col, lw, true)
			draw_line(p + Vector2(-12, 5), p + Vector2(-5, 12), col, lw, true)
			draw_line(p + Vector2(12, 5), p + Vector2(5, 12), col, lw, true)
		"flame":
			var pts := PackedVector2Array([p + Vector2(0, -12), p + Vector2(6, -3), p + Vector2(8, 4), p + Vector2(4, 10), p + Vector2(-4, 10), p + Vector2(-8, 4), p + Vector2(-5, -2), p + Vector2(-2, 2), p + Vector2(0, -12)])
			draw_colored_polygon(pts, Color(col.r, col.g, col.b, 0.25))
			draw_polyline(pts, col, lw, true)
		"shield":
			var sp := PackedVector2Array([p + Vector2(0, -12), p + Vector2(10, -8), p + Vector2(9, 3), p + Vector2(0, 12), p + Vector2(-9, 3), p + Vector2(-10, -8), p + Vector2(0, -12)])
			draw_colored_polygon(sp, Color(col.r, col.g, col.b, 0.25))
			draw_polyline(sp, col, lw, true)
		"armor":
			var ap := PackedVector2Array([p + Vector2(-6, -11), p + Vector2(-2, -8), p + Vector2(2, -8), p + Vector2(6, -11), p + Vector2(12, -6), p + Vector2(9, -1), p + Vector2(8, 11), p + Vector2(-8, 11), p + Vector2(-9, -1), p + Vector2(-12, -6), p + Vector2(-6, -11)])
			draw_colored_polygon(ap, Color(col.r, col.g, col.b, 0.25))
			draw_polyline(ap, col, lw, true)
			draw_line(p + Vector2(0, -8), p + Vector2(0, 11), Color(col.r, col.g, col.b, 0.6), 1.0, true)
		"helm":
			var hpts := PackedVector2Array()
			for i in 13:
				var a := PI + PI * float(i) / 12.0
				hpts.append(p + Vector2(cos(a) * 11.0, sin(a) * 11.0 + 3.0))
			hpts.append(p + Vector2(11, 10))
			hpts.append(p + Vector2(-11, 10))
			hpts.append(hpts[0])
			draw_colored_polygon(hpts, Color(col.r, col.g, col.b, 0.25))
			draw_polyline(hpts, col, lw, true)
			draw_line(p + Vector2(-8, 3), p + Vector2(8, 3), col, lw, true)
			draw_line(p + Vector2(0, 3), p + Vector2(0, 10), col, lw, true)
		"gloves":
			var gp := PackedVector2Array([p + Vector2(-8, 12), p + Vector2(-8, 0), p + Vector2(-11, -4), p + Vector2(-8, -7), p + Vector2(-5, -2), p + Vector2(-5, -11), p + Vector2(-2, -12), p + Vector2(0, -3), p + Vector2(1, -12), p + Vector2(4, -11), p + Vector2(5, -3), p + Vector2(6, -10), p + Vector2(9, -9), p + Vector2(8, 2), p + Vector2(8, 12), p + Vector2(-8, 12)])
			draw_colored_polygon(gp, Color(col.r, col.g, col.b, 0.25))
			draw_polyline(gp, col, lw, true)
			draw_line(p + Vector2(-8, 7), p + Vector2(8, 7), col, lw, true)
		"boots":
			var bp := PackedVector2Array([p + Vector2(-6, -12), p + Vector2(4, -12), p + Vector2(4, 3), p + Vector2(11, 6), p + Vector2(12, 11), p + Vector2(-6, 11), p + Vector2(-6, -12)])
			draw_colored_polygon(bp, Color(col.r, col.g, col.b, 0.25))
			draw_polyline(bp, col, lw, true)
			draw_line(p + Vector2(-6, -6), p + Vector2(4, -6), col, lw, true)
		"ring":
			draw_arc(p + Vector2(0, 3), 9.0, 0, TAU, 32, col, lw, true)
			var gem := PackedVector2Array([p + Vector2(0, -12), p + Vector2(5, -7), p + Vector2(0, -3), p + Vector2(-5, -7), p + Vector2(0, -12)])
			draw_colored_polygon(gem, Color(col.r, col.g, col.b, 0.35))
			draw_polyline(gem, col, lw, true)
		"heart":
			var hp := PackedVector2Array()
			for i in 33:
				var t := TAU * float(i) / 32.0
				hp.append(p + Vector2(16.0 * pow(sin(t), 3), -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))) * 0.62 + Vector2(0, -1))
			draw_colored_polygon(hp, Color(col.r, col.g, col.b, 0.25))
			draw_polyline(hp, col, lw, true)

func _text(p: Vector2, s: String, fsize: int, c: Color, bold: bool) -> void:
	var f: Font = font_b if bold and font_b else font
	if f == null:
		return
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	draw_string(f, p + Vector2(-w * 0.5, fsize * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, c)
