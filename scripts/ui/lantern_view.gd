class_name LanternView
extends Control
## 소울 랜턴 창의 왼쪽 그림 (12-02 19:01 팀장님: 「판 위에 있는 느낌보다 랜턴 위로 다섯 영혼이 떠 있는 느낌」).
## 아래 가운데에 랜턴(본체)을 크게 세우고, 그 위로 다섯 부위 영혼이 부채꼴로 떠 있다.
## 영혼은 장비 그림이 아니라 혼이고, 부위마다 색도 생김새도 다르다 (ui/soul_wisp_○○ · 알비온풍 손그림).
## (19:29 팀장님) 동물을 혼령으로: 투구 = 사슴(초록) · 장갑 = 맹수(붉은빛) · 갑옷 = 골렘(푸른빛) · 신발 = 정면으로 날개를 편 새(주황) · 반지 = 고리로 몸을 만 뱀(금빛)
## (19:35 팀장님) 색감 톤 낮춤: 그림은 채도 0.68 · 대비 0.94로 낮춘 판 (원본은 ui/soul_alt_○○ · ui/soul_cand_○○)
## 단계가 오를수록 영혼이 커지고 밝아진다. 영혼 아래에 단계 꼬리표 + 눈금 10칸(각인 단계는 마름모).
## 영혼이나 랜턴을 누르면 고른다. 넣기에 성공하면 랜턴에서 빛이 올라가 그 영혼이 타오른다.

signal picked(id: String)

var font: Font
var font_b: Font
var selected := "gloves"
var _anim_id := ""
var _anim_t := 0.0
var _t := 0.0
var _hover := ""

const BASE := Vector2(540, 548)               # 이 크기를 기준으로 잰 자리 (창 크기에 맞춰 늘고 준다)
const LAMP_TOP := Vector2(270, 254)           # 랜턴 고리 맨 위 (가운데)
const LAMP_H := 268.0
## 다섯 영혼은 랜턴 위에 부채꼴로 뜬다 (투구 맨 위 · 장갑·갑옷 그 양옆 · 신발·반지 바깥)
const POS := {"helm": Vector2(270, 88), "gloves": Vector2(154, 122), "armor": Vector2(386, 122), "boots": Vector2(64, 198), "ring": Vector2(476, 198)}
const SOUL_PX := 126.0                        # 영혼 그림 한 변 (1배일 때)
## (19:35 팀장님: 색감 톤을 낮춤) 둘레 빛·눈금·빛줄기 색도 그림에 맞춰 차분하게
const SOUL_COL := {"gloves": Color(0.86, 0.45, 0.42), "armor": Color(0.46, 0.58, 0.86), "helm": Color(0.5, 0.82, 0.64), "boots": Color(0.9, 0.64, 0.42), "ring": Color(0.92, 0.82, 0.52)}
const C_CORE := Color(0.74, 0.56, 1.0)        # 랜턴 불꽃 (보랏빛)
const C_GOLD := Color(0.96, 0.8, 0.42)        # 각인
const C_PICK := Color(1.0, 0.93, 0.74)        # 고른 것

static var _haze: GradientTexture2D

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

func _k() -> float:
	return size.x / BASE.x

## 영혼이 떠 있는 자리 (가운데). 천천히 오르내린다
func _pos(id: String) -> Vector2:
	var ph := float(Game.LANTERN_ORDER.find(id)) * 1.37
	return ((POS[id] as Vector2) + Vector2(sin(_t * 0.7 + ph) * 1.6, sin(_t * 1.2 + ph) * 4.0)) * _k()

func _lamp_rect() -> Rect2:
	var k := _k()
	var tex := Art.tex("ui/inv_lantern")
	var h := LAMP_H * k
	var w := h * (float(tex.get_width()) / float(tex.get_height()) if tex else 0.467)
	return Rect2(LAMP_TOP.x * k - w * 0.5, LAMP_TOP.y * k, w, h)

## 랜턴 한가운데 (누르기 점검에서도 쓴다)
func _core() -> Vector2:
	return _lamp_rect().get_center()

func _id_at(p: Vector2) -> String:
	var k := _k()
	for id: String in Game.LANTERN_ORDER:
		var q := (POS[id] as Vector2) * k
		if p.distance_to(q) <= 56.0 * k or Rect2(q.x - 42.0 * k, q.y + 50.0 * k, 84.0 * k, 42.0 * k).has_point(p):
			return id
	var lr := _lamp_rect()
	if lr.grow(6.0 * k).has_point(p) or Rect2(lr.get_center().x - 52.0 * k, lr.end.y - 4.0 * k, 104.0 * k, 30.0 * k).has_point(p):
		return "core"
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

## 뒤에 깔리는 은은한 어둠 (판이 아니라 가장자리가 풀어지는 그늘)
func _haze_tex() -> Texture2D:
	if _haze == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.66, 0.86, 1.0])
		g.colors = PackedColorArray([Color(0.035, 0.025, 0.065, 0.97), Color(0.035, 0.025, 0.065, 0.95), Color(0.035, 0.025, 0.065, 0.5), Color(0.035, 0.025, 0.065, 0.0)])
		_haze = GradientTexture2D.new()
		_haze.gradient = g
		_haze.fill = GradientTexture2D.FILL_RADIAL
		_haze.fill_from = Vector2(0.5, 0.5)
		_haze.fill_to = Vector2(1.0, 0.5)
		_haze.width = 256
		_haze.height = 256
	return _haze

func _draw() -> void:
	var k := _k()
	var lr := _lamp_rect()
	var top := Vector2(lr.get_center().x, lr.position.y + lr.size.y * 0.1)   # 랜턴 고리: 영혼이 피어오르는 곳
	draw_texture_rect(_haze_tex(), Rect2(-130.0 * k, -110.0 * k, 800.0 * k, 790.0 * k), false)
	var burst := 0.0
	if _anim_t > 0.0 and _anim_t < 0.4:
		burst = _anim_t / 0.4
	# ── 랜턴에서 영혼으로 이어지는 빛줄기 ──
	for id: String in Game.LANTERN_ORDER:
		var lv := Game.lantern(id)
		var col: Color = SOUL_COL[id]
		var p := _pos(id) + Vector2(0, 46.0 * k)
		var mid := top.lerp(p, 0.5) + Vector2((p.x - top.x) * 0.3, 26.0 * k)
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var n := 22
		var a0 := 0.05 if lv <= 0 else 0.14 + 0.02 * float(lv)
		for i in n + 1:
			var f := float(i) / float(n)
			pts.append(top.lerp(mid, f).lerp(mid.lerp(p, f), f))
			cols.append(Color(col.r, col.g, col.b, a0 * (0.35 + 0.65 * f)))
		draw_polyline_colors(pts, cols, (1.2 if lv <= 0 else 2.0) * k, true)
		if lv > 0:
			var beads := 1 + int(lv >= 5) + int(lv >= 10)
			for b in beads:
				var f2 := fposmod(_t * 0.33 + float(Game.LANTERN_ORDER.find(id)) * 0.21 + float(b) / float(beads), 1.0)
				var bp := top.lerp(mid, f2).lerp(mid.lerp(p, f2), f2)
				draw_circle(bp, 4.0 * k, Color(col.r, col.g, col.b, 0.3 * sin(f2 * PI)))
				draw_circle(bp, 1.7 * k, Color(1, 1, 1, 0.85 * sin(f2 * PI)))
		# 넣기 성공: 랜턴에서 빛이 영혼으로 올라간다
		if _anim_t > 0.0 and _anim_id == id:
			var prog := clampf(1.0 - (_anim_t - 0.35) / 0.55, 0.0, 1.0)
			var head := top.lerp(mid, prog).lerp(mid.lerp(p, prog), prog)
			var fa := minf(1.0, _anim_t * 2.2)
			draw_circle(head, 11.0 * k, Color(col.r, col.g, col.b, 0.5 * fa))
			draw_circle(head, 5.0 * k, Color(1, 1, 1, 0.9 * fa))
	# ── 랜턴 본체 ──
	var core_lv := Game.core_lv()
	var pulse := 0.5 + 0.5 * sin(_t * 2.2)
	var heat := 0.6 + 0.04 * float(core_lv)   # 본체 단계가 오를수록 불빛이 짙다
	var core_burst := burst if _anim_id == "core" else burst * 0.4
	var fc := Vector2(lr.get_center().x, lr.position.y + lr.size.y * 0.66)   # 유리 안 불꽃
	var on := 1.0 if selected == "core" else (0.5 if _hover == "core" else 0.0)
	for i in 5:
		draw_circle(fc, lr.size.y * (0.62 - 0.1 * float(i)), Color(C_CORE.r, C_CORE.g, C_CORE.b, (0.03 + 0.012 * pulse + 0.02 * on + 0.1 * core_burst) * heat))
	var ltex := Art.tex("ui/inv_lantern")
	if ltex:
		draw_texture_rect(ltex, lr, false)
		draw_circle(fc, lr.size.x * (0.36 + 0.04 * pulse + 0.3 * core_burst), Color(C_CORE.r, C_CORE.g, C_CORE.b, (0.1 + 0.07 * pulse + 0.35 * core_burst) * heat))
		draw_circle(fc, lr.size.x * 0.16, Color(1, 1, 1, 0.05 + 0.05 * pulse + 0.3 * core_burst))
	var cb := Vector2(lr.get_center().x, lr.end.y + 5.0 * k)
	_badge(cb, "본체 %d단계" % core_lv, core_lv >= Game.CORE_MAX, core_lv <= 0, selected == "core")
	_marks(cb + Vector2(0, 14.0 * k), core_lv, Game.CORE_MAX, "core", C_CORE)
	# ── 랜턴 위 다섯 영혼 ──
	for id: String in Game.LANTERN_ORDER:
		_draw_soul(id, burst if _anim_id == id else 0.0)

func _draw_soul(id: String, flare: float) -> void:
	var k := _k()
	var p := _pos(id)
	var col: Color = SOUL_COL[id]
	var lv := Game.lantern(id)
	var ph := float(Game.LANTERN_ORDER.find(id)) * 1.37
	var sel := id == selected
	var hov := id == _hover
	var grow := (0.8 + 0.022 * float(lv)) * (1.0 + 0.3 * flare) * (1.04 if sel else 1.0)   # 0단계 0.8배 → 10단계 1.02배
	var flick := 1.0 + 0.012 * sin(_t * 4.1 + ph * 2.0)   # 숨 쉬듯 아주 조금
	if lv > 0:
		var ga := 0.035 + 0.007 * float(lv) + 0.015 * sin(_t * 2.6 + ph) + 0.25 * flare
		draw_circle(p, 62.0 * k * grow, Color(col.r, col.g, col.b, ga * 0.55))
		draw_circle(p, 42.0 * k * grow, Color(col.r, col.g, col.b, ga))
	var tex := Art.tex("ui/soul_wisp_" + id)
	if tex:
		var ds := Vector2(SOUL_PX * flick, SOUL_PX / flick) * grow * k
		var mod := Color(1, 1, 1, minf(1.0, 0.84 + 0.016 * float(lv))) if lv > 0 else Color(0.62, 0.6, 0.68, 0.5)
		if hov and not sel:
			mod = mod.lightened(0.12)
		draw_texture_rect(tex, Rect2(p - Vector2(ds.x * 0.5, ds.y * 0.54), ds), false, mod)
		if flare > 0.0:
			draw_circle(p, 26.0 * k * grow, Color(1, 1, 1, 0.5 * flare))
	if lv > 0:
		# 영혼 위로 피어오르는 불티
		for i in 3:
			var f := fposmod(_t * 0.45 + float(i) * 0.33 + ph, 1.0)
			var sp := p + Vector2(sin(f * 6.0 + float(i) * 2.1 + ph) * 12.0, -44.0 * grow - f * 30.0) * k
			draw_circle(sp, (1.9 - f) * k, Color(col.r * 0.5 + 0.5, col.g * 0.5 + 0.5, col.b * 0.5 + 0.5, 0.75 * (1.0 - f)))
	if sel:
		# 고른 영혼: 천천히 도는 점선 고리
		var rr := 60.0 * k
		draw_arc(p, rr, 0, TAU, 72, Color(C_PICK.r, C_PICK.g, C_PICK.b, 0.1 + 0.05 * sin(_t * 3.0)), 5.0 * k, true)
		var dash := 28
		for i in dash:
			var a0 := TAU * float(i) / float(dash) + _t * 0.25
			draw_arc(p, rr, a0, a0 + TAU / float(dash) * 0.55, 4, Color(C_PICK.r, C_PICK.g, C_PICK.b, 0.95), 1.5 * k, true)
	var bp := (POS[id] as Vector2) * k + Vector2(0, 68.0 * k)   # 꼬리표·눈금은 흔들리지 않는다
	_badge(bp, "%s %d단계" % [String(Game.LANTERN[id]["stat"]), lv], lv >= Game.LANTERN_MAX, lv <= 0, sel)
	_marks(bp + Vector2(0, 14.0 * k), lv, Game.LANTERN_MAX, id, col)

## 단계 눈금 10칸 (한 줄). 각인·해금 단계는 마름모
func _marks(p: Vector2, lv: int, mx: int, id: String, col: Color) -> void:
	var k := _k()
	var gap := 6.6 * k
	var x0 := p.x - gap * float(mx - 1) * 0.5
	for i in mx:
		var n := i + 1
		var q := Vector2(x0 + gap * float(i), p.y)
		var lit := n <= lv
		var mark := Game.CORE_UNLOCK.has(n) if id == "core" else (n == 5 or n == 10)
		if not mark:
			if lit:
				draw_circle(q, 3.6 * k, Color(col.r, col.g, col.b, 0.3))
				draw_circle(q, 1.9 * k, col.lightened(0.55))
			else:
				draw_circle(q, 2.1 * k, Color(0.02, 0.015, 0.04, 0.85))
				# 영혼 구슬이 드는 단계는 빈 눈금도 살짝 보랏빛
				draw_circle(q, 1.3 * k, Color(C_CORE.r, C_CORE.g, C_CORE.b, 0.5) if n >= Game.ORB_FROM else Color(1, 1, 1, 0.16))
			continue
		var s := 4.2 * k
		var dia := PackedVector2Array([q + Vector2(0, -s), q + Vector2(s, 0), q + Vector2(0, s), q + Vector2(-s, 0)])
		var line := dia.duplicate()
		line.append(dia[0])
		var done := lit and (id == "core" or Game.inscribed(id, n) >= 0)
		if done:
			draw_circle(q, 6.0 * k, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.22))
			draw_colored_polygon(dia, C_GOLD)
		elif lit:
			# 각인을 아직 안 골랐다: 금색 테두리가 깜빡인다
			draw_colored_polygon(dia, Color(0.08, 0.05, 0.12))
			draw_polyline(line, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.55 + 0.45 * sin(_t * 4.0)), 1.4 * k, true)
		else:
			draw_colored_polygon(dia, Color(0.02, 0.015, 0.04, 0.85))
			draw_polyline(line, Color(C_GOLD.r, C_GOLD.g, C_GOLD.b, 0.38), 1.0, true)

## 단계 꼬리표
func _badge(p: Vector2, s: String, full: bool, none: bool, sel: bool) -> void:
	var f: Font = font_b if font_b else font
	if f == null:
		return
	var k := _k()
	var fs := int(roundf(11.0 * k))
	var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w := tw + 16.0 * k
	var h := 17.0 * k
	var r := Rect2(p.x - w * 0.5, p.y - h * 0.5, w, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.055, 0.06, 0.94)
	sb.set_corner_radius_all(int(h * 0.5))
	sb.set_border_width_all(1)
	sb.border_color = C_PICK if sel else (C_GOLD.darkened(0.25) if full else Color(0.4, 0.33, 0.3))
	draw_style_box(sb, r)
	var col := C_GOLD if full else (Color(0.58, 0.53, 0.5) if none else Color(0.94, 0.88, 0.78))
	draw_string(f, Vector2(p.x - tw * 0.5, p.y + float(fs) * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
