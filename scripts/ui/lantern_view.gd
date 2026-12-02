class_name LanternView
extends Control
## 소울 랜턴 창의 왼쪽 그림 = 영혼 제련대 (12-02 개편).
## 그림(ui/soul_altar)이 곧 틀이다: 가운데 홈에 랜턴(본체), 둘레 다섯 홈에 부위 영혼(투구·장갑·갑옷·신발·반지).
## 홈 안에는 지금 낀 장비 그림, 홈 둘레 쇠 고리에는 단계 눈금 10칸(각인 단계는 마름모), 아래에는 단계 꼬리표.
## 홈을 누르면 고른다. 넣기에 성공하면 홈에서 랜턴으로 빛이 빨려 들어간다.

signal picked(id: String)

var font: Font
var font_b: Font
var selected := "gloves"
var _anim_id := ""
var _anim_t := 0.0
var _t := 0.0
var _hover := ""

## 그림마다 홈 자리가 조금 다르다 (그림 한 변 560 기준으로 잰 값)
static var art := "a"
const BASE := 560.0
const ARTS := {
	"a": {"tex": "ui/soul_altar", "core": Vector2(278.6, 279.3), "core_r": 84.7, "sock_r": 46.6,
		"pos": {"helm": Vector2(279.4, 89.4), "gloves": Vector2(97.6, 219.5), "armor": Vector2(459.9, 219.7), "boots": Vector2(166.5, 429.6), "ring": Vector2(390.5, 429.9)}},
	"b": {"tex": "ui/soul_altar_b", "core": Vector2(280.0, 278.8), "core_r": 85.7, "sock_r": 47.4,
		"pos": {"helm": Vector2(280.2, 87.4), "gloves": Vector2(98.1, 219.1), "armor": Vector2(461.1, 219.1), "boots": Vector2(167.2, 433.7), "ring": Vector2(392.6, 433.7)}},
}
const C_SOUL := Color(0.74, 0.56, 1.0)        # 영혼 빛 (랜턴 불꽃과 같은 보랏빛)
const C_SOUL_HI := Color(0.93, 0.87, 1.0)
const C_GOLD := Color(0.96, 0.8, 0.42)        # 각인
const C_PICK := Color(1.0, 0.92, 0.72)        # 고른 홈
const EMPTY_ICON := {"helm": "helm_0", "gloves": "gloves_0", "armor": "armor_0", "boots": "boots_0", "ring": "ring_lamp"}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

func _process(delta: float) -> void:
	_t += delta
	if _anim_t > 0.0:
		_anim_t = maxf(0.0, _anim_t - delta)
	queue_redraw()

## 넣기 성공 연출
func play_imprint(id: String) -> void:
	_anim_id = id
	_anim_t = 0.9

func _a() -> Dictionary:
	return ARTS[art]

func _k() -> float:
	return size.x / BASE

func _core() -> Vector2:
	return (_a()["core"] as Vector2) * _k()

func _pos(id: String) -> Vector2:
	return ((_a()["pos"] as Dictionary)[id] as Vector2) * _k()

func _id_at(p: Vector2) -> String:
	var k := _k()
	if p.distance_to(_core()) <= (float(_a()["core_r"]) + 11.0) * k:
		return "core"
	for id: String in Game.LANTERN_ORDER:
		if p.distance_to(_pos(id)) <= (float(_a()["sock_r"]) + 11.0) * k:
			return id
	return ""

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		_hover = _id_at((ev as InputEventMouseMotion).position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _hover != "" else Control.CURSOR_ARROW
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_pick_at((ev as InputEventMouseButton).position)
	elif ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed:
		_pick_at((ev as InputEventScreenTouch).position)

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = ""

func _pick_at(p: Vector2) -> void:
	var id := _id_at(p)
	if id == "":
		return
	selected = id
	picked.emit(id)
	accept_event()

func _draw() -> void:
	var k := _k()
	var c := _core()
	var core_r := float(_a()["core_r"]) * k
	var sock_r := float(_a()["sock_r"]) * k
	var plate := Art.tex(String(_a()["tex"]))
	if plate:
		draw_texture_rect(plate, Rect2(Vector2.ZERO, size), false)
	# ── 홈과 랜턴을 잇는 쇠 홈: 영혼이 든 부위는 빛이 랜턴 쪽으로 흐른다 ──
	for id: String in Game.LANTERN_ORDER:
		var lv := Game.lantern(id)
		if lv <= 0:
			continue
		var p := _pos(id)
		var dir := (p - c).normalized()
		var a := c + dir * (core_r + 10.0 * k)
		var b := p - dir * (sock_r + 10.0 * k)
		var glow := 0.16 + 0.016 * float(lv)
		draw_line(a, b, Color(C_SOUL.r, C_SOUL.g, C_SOUL.b, glow * 0.55), 6.0 * k, true)
		draw_line(a, b, Color(C_SOUL_HI.r, C_SOUL_HI.g, C_SOUL_HI.b, glow + 0.2), 1.6 * k, true)
		var beads := 1 + int(lv >= 5) + int(lv >= 10)
		for n in beads:
			var f := fposmod(_t * 0.4 + float(Game.LANTERN_ORDER.find(id)) * 0.23 + float(n) / float(beads), 1.0)
			var bp := b.lerp(a, f)
			draw_circle(bp, 4.2 * k, Color(C_SOUL.r, C_SOUL.g, C_SOUL.b, 0.32))
			draw_circle(bp, 1.9 * k, Color(1, 1, 1, 0.9))
	# ── 넣기 성공: 홈 → 랜턴 빛줄기 ──
	var burst := 0.0
	if _anim_t > 0.0:
		if _anim_t < 0.35:
			burst = _anim_t / 0.35
		if _anim_id != "" and _anim_id != "core":
			var src := _pos(_anim_id)
			var prog := clampf(1.0 - (_anim_t - 0.3) / 0.6, 0.0, 1.0)
			var head := src.lerp(c, prog)
			var fa := minf(1.0, _anim_t * 2.0)
			draw_line(src, head, Color(C_SOUL.r, C_SOUL.g, C_SOUL.b, 0.5 * fa), 9.0 * k, true)
			draw_line(src, head, Color(1, 1, 1, 0.9 * fa), 3.0 * k, true)
			draw_circle(head, 8.0 * k, Color(1, 1, 1, 0.85 * fa))
		elif _anim_id == "core":
			burst = maxf(burst, _anim_t / 0.9)
	# ── 가운데: 랜턴 본체 ──
	var core_lv := Game.core_lv()
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	var heat := 0.55 + 0.045 * float(core_lv)   # 본체 단계가 오를수록 불빛이 짙다
	for i in 5:
		var rr := core_r * (1.0 - 0.17 * float(i))
		draw_circle(c, rr, Color(C_SOUL.r, C_SOUL.g, C_SOUL.b, (0.035 + 0.012 * pulse + 0.1 * burst) * heat))
	var ltex := Art.tex("ui/inv_lantern")
	if ltex:
		var lh := core_r * 1.86 * (1.0 + 0.05 * burst)
		var lw := lh * float(ltex.get_width()) / float(ltex.get_height())
		var lr := Rect2(c.x - lw * 0.5, c.y - lh * 0.5 - 1.0 * k, lw, lh)
		draw_texture_rect(ltex, lr, false)
		# 유리 안 불꽃이 숨 쉬듯 밝아졌다 어두워진다
		var fc := Vector2(c.x, lr.position.y + lh * 0.66)
		draw_circle(fc, lw * (0.34 + 0.04 * pulse + 0.3 * burst), Color(C_SOUL.r, C_SOUL.g, C_SOUL.b, (0.1 + 0.07 * pulse + 0.35 * burst) * heat))
		draw_circle(fc, lw * 0.16, Color(1, 1, 1, 0.05 + 0.05 * pulse + 0.3 * burst))
	_ring_marks(c, core_r + 5.6 * k, core_lv, Game.CORE_MAX, "core", 1.25)
	_ring_pick(c, core_r + 11.5 * k, "core")
	_badge(c + Vector2(0, core_r + 7.0 * k), "본체 %d단계" % core_lv, core_lv >= Game.CORE_MAX, core_lv <= 0)
	# ── 둘레 다섯 홈: 부위 영혼 ──
	for id: String in Game.LANTERN_ORDER:
		_draw_socket(id, sock_r)

func _draw_socket(id: String, sock_r: float) -> void:
	var k := _k()
	var p := _pos(id)
	var lv := Game.lantern(id)
	if lv > 0:
		draw_circle(p, sock_r * 0.94, Color(C_SOUL.r, C_SOUL.g, C_SOUL.b, 0.05 + 0.011 * float(lv)))
	# 홈 안: 지금 낀 장비 그림 (없으면 흐린 기본 그림)
	var it: Variant = (Game.p.get("equip", {}) as Dictionary).get(id, {})
	var worn := typeof(it) == TYPE_DICTIONARY and not (it as Dictionary).is_empty()
	var key := ("icons/" + ItemDB.icon(it as Dictionary)) if worn else ("icons/" + String(EMPTY_ICON[id]))
	var tex := Art.tex(key)
	if tex:
		var box := sock_r * 1.34
		var tw := float(tex.get_width())
		var th := float(tex.get_height())
		var sc := box / maxf(tw, th)
		var ds := Vector2(tw, th) * sc
		var mod := Color(1, 1, 1, 1) if worn else Color(0.42, 0.4, 0.46, 0.5)
		if worn and ItemDB.is_soul(it as Dictionary) and not ItemDB.icon(it as Dictionary).ends_with("_soul"):
			mod = Color(0.62, 0.82, 1.0, 0.8)
		draw_texture_rect(tex, Rect2(p - ds * 0.5, ds), false, mod)
	_ring_marks(p, sock_r + 5.2 * k, lv, Game.LANTERN_MAX, id, 1.0)
	_ring_pick(p, sock_r + 11.0 * k, id)
	_badge(p + Vector2(0, sock_r + 6.0 * k), "%d단계" % lv, lv >= Game.LANTERN_MAX, lv <= 0)

## 고른 홈·마우스를 올린 홈의 테두리 빛
func _ring_pick(p: Vector2, r: float, id: String) -> void:
	var k := _k()
	if id == selected:
		var a := 0.16 + 0.07 * sin(_t * 3.0)
		draw_arc(p, r + 1.5 * k, 0, TAU, 72, Color(C_PICK.r, C_PICK.g, C_PICK.b, a), 6.0 * k, true)
		draw_arc(p, r, 0, TAU, 72, Color(C_PICK.r, C_PICK.g, C_PICK.b, 0.95), 1.6 * k, true)
	elif id == _hover:
		draw_arc(p, r, 0, TAU, 72, Color(C_PICK.r, C_PICK.g, C_PICK.b, 0.4), 1.2 * k, true)

## 쇠 고리 위 단계 눈금 10칸 (왼쪽 아래 → 위 → 오른쪽 아래). 각인·해금 단계는 마름모
func _ring_marks(p: Vector2, r: float, lv: int, mx: int, id: String, big: float) -> void:
	var k := _k() * big
	for i in mx:
		var n := i + 1
		var ang := deg_to_rad(135.0 + 270.0 * float(i) / float(mx - 1))
		var q := p + Vector2(cos(ang), sin(ang)) * r
		var lit := n <= lv
		var mark := Game.CORE_UNLOCK.has(n) if id == "core" else (n == 5 or n == 10)
		if not mark:
			if lit:
				draw_circle(q, 4.6 * k, Color(C_SOUL.r, C_SOUL.g, C_SOUL.b, 0.3))
				draw_circle(q, 2.3 * k, C_SOUL_HI)
			else:
				# 영혼 구슬이 드는 단계는 빈 눈금도 살짝 보랏빛
				draw_circle(q, 2.5 * k, Color(0.03, 0.02, 0.04, 0.8))
				if n >= Game.ORB_FROM:
					draw_circle(q, 1.5 * k, Color(C_SOUL.r, C_SOUL.g, C_SOUL.b, 0.38))
			continue
		var s := 5.4 * k
		var dia := PackedVector2Array([q + Vector2(0, -s), q + Vector2(s, 0), q + Vector2(0, s), q + Vector2(-s, 0)])
		var line := dia.duplicate()
		line.append(dia[0])
		var done := lit and (id == "core" or Game.inscribed(id, n) >= 0)
		if done:
			draw_circle(q, 7.5 * k, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.22))
			draw_colored_polygon(dia, C_GOLD)
			draw_polyline(line, Color(0.36, 0.24, 0.08), 1.0, true)
		elif lit:
			# 각인을 아직 안 골랐다: 금색 테두리가 깜빡인다
			draw_colored_polygon(dia, Color(0.1, 0.07, 0.14))
			draw_polyline(line, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.55 + 0.45 * sin(_t * 4.0)), 1.5 * k, true)
		else:
			draw_colored_polygon(dia, Color(0.03, 0.02, 0.04, 0.85))
			draw_polyline(line, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.3), 1.0, true)

## 홈 아래 단계 꼬리표
func _badge(p: Vector2, s: String, full: bool, none: bool) -> void:
	var f: Font = font_b if font_b else font
	if f == null:
		return
	var k := _k()
	var fs := int(roundf(11.0 * k))
	var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w := tw + 14.0 * k
	var h := 17.0 * k
	var r := Rect2(p.x - w * 0.5, p.y - h * 0.5, w, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.085, 0.065, 0.05, 0.96)
	sb.set_corner_radius_all(int(h * 0.5))
	sb.set_border_width_all(1)
	sb.border_color = C_GOLD.darkened(0.25) if full else Color(0.42, 0.33, 0.24)
	draw_style_box(sb, r)
	var col := C_GOLD if full else (Color(0.56, 0.5, 0.44) if none else Color(0.93, 0.86, 0.74))
	draw_string(f, Vector2(p.x - tw * 0.5, p.y + float(fs) * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
