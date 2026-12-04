class_name Hud
extends Control
## 화면 조작과 정보 표시.
## 전투 단추(조이스틱·공격·기술·방어)는 여러 손가락 동시 입력을 위해 터치를 직접 처리하고,
## 메뉴(가방·대화·상점)는 일반 버튼으로 만든다.

const C_PANEL := Color(0.06, 0.075, 0.105, 0.96)
const C_LINE := Color(0.32, 0.4, 0.52)
const C_BLUE := Color(0.5, 0.82, 1.0)
const C_TEXT := Color(0.9, 0.92, 0.96)
const C_DIM := Color(0.62, 0.67, 0.75)

var main: Node
var font: Font
var font_b: Font

var touch_move := Vector2.ZERO
var attack_held := false
var block_held := false
var joy_id := -1
var joy_origin := Vector2.ZERO
var joy_pos := Vector2.ZERO
var btn_touch: Dictionary = {}     # 터치 번호 → 단추 이름
var logs: Array = []               # {text, color, t}
var modal: Control = null
var btn_bag: Button
var btn_equip: Button
var btn_auto: Button
var btn_return: Button
var btn_prompt: Button
var btn_perk: Button
var btn_map: Button
var map_view: Control
var mini_view: Control
var map_open := false
var calm_t := 0.0
var perk_lock_ms := 0
var perk_deny_ms := 0
var cur_interact: Dictionary = {}
var zone_title := ""
var title_t := 99.0
var sel_uid := -1
var pc_mode := not (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")) and not OS.get_cmdline_user_args().has("--mobile-ui")
var show_guide := true
var btn_menu: Button
var _settings_back := Callable()
var modal_kind := ""
var intro: Control
var intro_img: TextureRect
var intro_lbl: Label
var intro_tw: Tween
const PORTRAITS := {"사제": "npc_priest", "교관": "npc_instructor", "대장장이": "npc_smith", "학자": "npc_scholar", "창고지기": "npc_keeper", "문지기": "npc_gatekeeper", "잡화점": "npc_merchant", "상인": "npc_merchant", "영혼 제련사 모르칸": "npc_morkan", "연금술사": "npc_scholar"}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = load("res://fonts/Pretendard-Regular.otf")
	font_b = load("res://fonts/Pretendard-Bold.otf")
	theme = _make_theme()
	btn_menu = _top_button("메뉴", show_menu)
	show_guide = bool(Game.settings.get("guide", true))
	btn_bag = _top_button("가방", show_inventory)
	btn_equip = _top_button("장비", show_equipment)
	btn_auto = _top_button("자동 사냥", _toggle_auto)
	btn_return = _top_button("귀환", _ask_return)
	btn_map = _top_button("지도", toggle_map)
	map_view = Control.new()
	map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # 큰 지도는 칸이 또렷하게
	map_view.visible = false
	map_view.draw.connect(_draw_big_map)
	add_child(map_view)
	# 미니맵: 화면과 같은 사선(쿼터뷰) 방향으로 돌려 그리고, 칸 밖은 잘라 낸다
	mini_view = Control.new()
	mini_view.clip_contents = true
	mini_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mini_view.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mini_view.offset_left = -196.0
	mini_view.offset_right = -20.0
	mini_view.offset_top = 66.0
	mini_view.offset_bottom = 66.0 + 176.0
	mini_view.visible = false
	mini_view.draw.connect(_draw_minimap_view)
	add_child(mini_view)
	move_child(mini_view, map_view.get_index())
	# 디버그 패널: 디버그가 켜지면 오른쪽에 계속 떠 있다 (12-02 팀장님)
	dbg_panel = DebugPanel.new()
	dbg_panel.hud = self
	dbg_panel.main = main
	add_child(dbg_panel)
	if pc_mode:
		btn_auto.custom_minimum_size.x = 136
	# (12-02 화면 개편 1단계, 이슈 #28) 오른쪽 위 단추: 남색 네모 → 둥근 놋쇠 그림 단추 지름 44
	HudSkin.icon_button(self, btn_map, "ui/hud_ic_map", "M", "지도")
	HudSkin.icon_button(self, btn_bag, "ui/hud_ic_bag", "I", "가방")
	HudSkin.icon_button(self, btn_equip, "ui/hud_ic_equip", "U", "장비")
	HudSkin.icon_button(self, btn_menu, "ui/hud_ic_menu", "Esc", "메뉴")
	btn_prompt = Button.new()
	HudSkin.leather_style(self, btn_prompt, 22)
	btn_prompt.custom_minimum_size = Vector2(300, 58)
	btn_prompt.pressed.connect(do_interact)
	btn_prompt.visible = false
	add_child(btn_prompt)
	btn_perk = Button.new()
	btn_perk.focus_mode = Control.FOCUS_NONE
	HudSkin.brass_style(self, btn_perk, 13)
	btn_perk.pressed.connect(open_perk_choice)
	btn_perk.visible = false
	add_child(btn_perk)
	Game.message.connect(add_log)
	intro = Control.new()
	intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro.modulate.a = 0.0
	add_child(intro)
	intro_img = _cover_img(null)
	intro.add_child(intro_img)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0, 0, 0, 0.25)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro.add_child(shade)
	intro_lbl = Label.new()
	intro_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	intro_lbl.offset_top = -170
	intro_lbl.offset_bottom = -110
	intro_lbl.offset_left = -500
	intro_lbl.offset_right = 500
	intro_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_lbl.add_theme_font_override("font", font_b)
	intro_lbl.add_theme_font_size_override("font_size", 46)
	intro_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	intro_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	intro_lbl.add_theme_constant_override("outline_size", 10)
	intro.add_child(intro_lbl)

func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 20
	var panel := StyleBoxFlat.new()
	panel.bg_color = C_PANEL
	panel.border_color = C_LINE
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(4)
	panel.set_content_margin_all(24)
	th.set_stylebox("panel", "PanelContainer", panel)
	for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.14, 0.18, 0.25)
		sb.border_color = C_LINE
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		if st == "hover": sb.bg_color = Color(0.18, 0.24, 0.33)
		if st == "pressed": sb.bg_color = Color(0.2, 0.4, 0.62)
		if st == "disabled": sb.bg_color = Color(0.1, 0.12, 0.16)
		if st == "focus": sb.draw_center = false
		th.set_stylebox(st, "Button", sb)
	th.set_color("font_color", "Button", C_TEXT)
	th.set_color("font_hover_color", "Button", Color(1, 1, 1))
	th.set_color("font_pressed_color", "Button", Color(1, 1, 1))
	th.set_color("font_disabled_color", "Button", Color(0.45, 0.48, 0.54))
	th.set_color("font_color", "Label", C_TEXT)
	var le := StyleBoxFlat.new()
	le.bg_color = Color(0.03, 0.04, 0.06)
	le.border_color = C_LINE
	le.set_border_width_all(1)
	le.set_corner_radius_all(4)
	le.set_content_margin_all(10)
	th.set_stylebox("normal", "LineEdit", le)
	th.set_stylebox("focus", "LineEdit", le)
	return th

func _top_button(text: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 18)
	b.custom_minimum_size = Vector2(96, 44)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(fn)
	add_child(b)
	return b

func has_modal() -> bool:
	return modal != null

func _cover_img(t: Texture2D) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = t
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

func on_zone(z: Zone) -> void:
	zone_title = z.title
	title_t = 99.0 if z.zone_id == "fork" else 0.0   # 갈림길에서는 큰 제목이 표지를 가리지 않게 생략
	var bg := "bg_village"
	if z.zone_id == "field":
		bg = "bg_field"
	elif z.zone_id == "dungeon":
		bg = "bg_dungeon"
	elif z is SpecialZone and (z as SpecialZone).kind == "boss":
		bg = "bg_boss"
	var t: Texture2D = null   # 지역 소개 그림은 새 분위기에 맞는 그림이 준비되면 다시 켠다 (예: Art.tex("ui/" + bg))
	if t:
		title_t = 99.0
		intro_img.texture = t
		intro_lbl.text = z.title
		move_child(intro, get_child_count() - 1)
		if intro_tw:
			intro_tw.kill()
		intro.modulate.a = 1.0
		intro_tw = create_tween()
		intro_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		intro_tw.tween_interval(0.9)
		intro_tw.tween_property(intro, "modulate:a", 0.0, 0.8)
	_release_all()

func add_log(text: String, color := C_TEXT) -> void:
	logs.append({"text": text, "color": color, "t": 0.0})
	if logs.size() > 5:
		logs.pop_front()

# ───────── 시야 밖 어둡게 ─────────
func _draw_vision(p: Player) -> void:
	if not main.view_on:
		return
	# 덕코프식 시야: 바라보는 쪽 부채꼴 + 내 몸 둘레의 작은 원이 밝고, 그 밖은 어둡다.
	# 경계는 딱 끊기지 않고 부드럽게 번진다(페더). 시야각 안쪽 지형은 전부 밝다.
	var far := 140.0
	var dark := Color(0.01, 0.015, 0.03, 0.64)
	var pp := p.position + Vector3(0, 0.05, 0)
	var uvs := PackedVector2Array()
	var half := deg_to_rad(main.VIEW_HALF)
	var feather_a := deg_to_rad(7.0)        # 부채꼴 가장자리가 번지는 각도
	var r0: float = main.VIEW_NEAR * 0.82    # 원: 여기까지는 완전히 밝다
	var r1: float = main.VIEW_NEAR * 1.18    # 여기부터 완전히 어둡다 (번지는 폭을 좁게)
	var arc := TAU - half * 2.0
	var steps := 72
	var p0 := PackedVector2Array()
	var p1 := PackedVector2Array()
	var p2 := PackedVector2Array()
	var al := PackedFloat32Array()
	for i in steps + 1:
		var g := arc * float(i) / float(steps)                 # 부채꼴 한쪽 가장자리에서 잰 각도
		var a: float = main.view_ang + half + g
		var dir := Vector3(sin(a), 0, cos(a))
		var edge := minf(g, arc - g)
		al.append(smoothstep(0.0, feather_a, edge))             # 가장자리에서 0 → 안쪽으로 갈수록 1
		p0.append(main.world_to_screen(pp + dir * r0))
		p1.append(main.world_to_screen(pp + dir * r1))
		p2.append(main.world_to_screen(pp + dir * far))
	var clear := Color(dark.r, dark.g, dark.b, 0.0)
	for i in steps:
		var j := i + 1
		var ci := Color(dark.r, dark.g, dark.b, dark.a * al[i])
		var cj := Color(dark.r, dark.g, dark.b, dark.a * al[j])
		# 원 가장자리: 안쪽은 투명, 바깥으로 갈수록 어두워진다
		draw_primitive(PackedVector2Array([p0[i], p0[j], p1[j]]), PackedColorArray([clear, clear, cj]), uvs)
		draw_primitive(PackedVector2Array([p0[i], p1[j], p1[i]]), PackedColorArray([clear, cj, ci]), uvs)
		# 그 바깥
		draw_primitive(PackedVector2Array([p1[i], p1[j], p2[j]]), PackedColorArray([ci, cj, cj]), uvs)
		draw_primitive(PackedVector2Array([p1[i], p2[j], p2[i]]), PackedColorArray([ci, cj, ci]), uvs)

## 황혼의 안개 속: 내 둘레 바로 앞만 보이고 그 밖은 보랏빛 어둠
func _draw_dusk(p: Player) -> void:
	var k: float = main.dusk_k
	var pp := p.position + Vector3(0, 0.05, 0)
	var r0: float = main.DUSK_VIEW * 0.55
	var r1: float = main.DUSK_VIEW * 1.1
	var far := 140.0
	var dark := Color(0.08, 0.04, 0.14, 0.9 * k)
	var clear := Color(dark.r, dark.g, dark.b, 0.0)
	var uvs := PackedVector2Array()
	var steps := 48
	var p0 := PackedVector2Array()
	var p1 := PackedVector2Array()
	var p2 := PackedVector2Array()
	for i in steps + 1:
		var a := TAU * float(i) / float(steps)
		var dir := Vector3(sin(a), 0, cos(a))
		p0.append(main.world_to_screen(pp + dir * r0))
		p1.append(main.world_to_screen(pp + dir * r1))
		p2.append(main.world_to_screen(pp + dir * far))
	for i in steps:
		var j := i + 1
		draw_primitive(PackedVector2Array([p0[i], p0[j], p1[j]]), PackedColorArray([clear, clear, dark]), uvs)
		draw_primitive(PackedVector2Array([p0[i], p1[j], p1[i]]), PackedColorArray([clear, dark, dark]), uvs)
		draw_primitive(PackedVector2Array([p1[i], p1[j], p2[j]]), PackedColorArray([dark, dark, dark]), uvs)
		draw_primitive(PackedVector2Array([p1[i], p2[j], p2[i]]), PackedColorArray([dark, dark, dark]), uvs)

# ───────── 전체 지도 (M): 지나온 곳만 그려진다. 지도를 보는 동안에도 시간은 흐른다 ─────────
var _bm_img: Image
var _bm_tex: ImageTexture
var _bm_ver := -1
var _bm_zone: Zone
var _bm_box := Rect2i()
var _bm_lo := Vector2i.ZERO
var _bm_hi := Vector2i(-1, -1)

func toggle_map() -> void:
	if not map_open and (main.player == null or not main.view_on or modal != null):
		if main.player != null and not main.view_on:
			add_log("지도는 미궁 안에서 볼 수 있습니다.", C_DIM)
		return
	map_open = not map_open
	main.sfx.play("ui_open", -3.0)

func _draw_big_map() -> void:
	var z: Zone = main.zone
	var p: Player = main.player
	if z == null or p == null or z.seen.size() != z.gw * z.gh:
		return
	var w := size.x
	var h := size.y
	map_view.draw_rect(Rect2(0, 0, w, h), Color(0.01, 0.015, 0.03, 0.93))
	# 지나온 곳이 바뀌었을 때만 그림을 새로 만든다
	if _bm_zone != z or _bm_img == null or _bm_img.get_width() != z.gw or _bm_ver > z.seen_log.size():
		_bm_img = Image.create(z.gw, z.gh, false, Image.FORMAT_RGBA8)
		_bm_zone = z
		_bm_ver = 0
		_bm_tex = null
		_bm_lo = Vector2i(z.gw, z.gh)
		_bm_hi = Vector2i(-1, -1)
	if _bm_ver < z.seen_log.size() or _bm_tex == null:
		# 새로 본 칸만 칠한다
		var log := z.seen_log
		for i in range(_bm_ver, log.size()):
			var ci := log[i]
			var cx := ci % z.gw
			var cz := ci / z.gw
			_bm_img.set_pixel(cx, cz, Color(0.27, 0.3, 0.37, 1.0) if z.is_blocked(cx, cz) else Color(0.66, 0.71, 0.82, 1.0))
			_bm_lo = Vector2i(mini(_bm_lo.x, cx), mini(_bm_lo.y, cz))
			_bm_hi = Vector2i(maxi(_bm_hi.x, cx), maxi(_bm_hi.y, cz))
		_bm_ver = log.size()
		if _bm_hi.x < 0:
			_bm_lo = Vector2i(int(p.position.x), int(p.position.z))
			_bm_hi = _bm_lo
		if _bm_tex == null:
			_bm_tex = ImageTexture.create_from_image(_bm_img)
		else:
			_bm_tex.update(_bm_img)
	# 나를 늘 지도 한가운데에 둔다. 지나온 곳이 다 들어오는 만큼만 넓힌다 (미궁 끝에 맞춰 자르지 않음 → 판·쏠림으로 경계를 짐작할 수 없다)
	var pc := Vector2i(int(p.position.x), int(p.position.z))
	var reach := maxi(maxi(pc.x - _bm_lo.x, _bm_hi.x - pc.x), maxi(pc.y - _bm_lo.y, _bm_hi.y - pc.y))
	var side := maxi(40, reach * 2 + 16)
	var box := Rect2i(pc.x - side / 2, pc.y - side / 2, side, side)
	_bm_box = box
	var avail := Vector2(w - 120.0, h - 170.0)
	# 화면과 같은 방향(대각선 45도 + 기울기)으로 돌려 그린다 → 돌린 뒤 크기에 맞춰 배율을 정한다
	var span := float(box.size.x + box.size.y) * 0.7072
	var k := minf(avail.x / span, avail.y / (span * ISO_SQ))
	var mid := Vector2(w * 0.5, 92.0 + avail.y * 0.5)
	var xf := _iso_xf(Vector2(p.position.x, p.position.z), k, mid)
	# 판·테두리 없이 어둠 위에 지나온 곳만 띄운다 (미궁 밖으로 나간 부분은 그냥 그리지 않음)
	var inside := Rect2(box.position, box.size).intersection(Rect2(0, 0, z.gw, z.gh))
	map_view.draw_set_transform_matrix(xf)
	if inside.size.x > 0.0 and inside.size.y > 0.0:
		map_view.draw_texture_rect_region(_bm_tex, inside, inside)
	map_view.draw_set_transform_matrix(Transform2D.IDENTITY)
	var to := func(wp: Vector3) -> Vector2:
		return xf * Vector2(wp.x, wp.z)
	var cellbox := Rect2(box.position, box.size)
	# 몰려오는 독안개
	if main.creep_r > 0.0 and Game.has_mod("creep") and z.zone_id == "dungeon":
		var pts := PackedVector2Array()
		for ai in 97:
			var a := TAU * ai / 96.0
			pts.append(xf * (Vector2(z.spawn.x, z.spawn.z) + Vector2(cos(a), sin(a)) * main.creep_r))
		map_view.draw_polyline(pts, Color(0.5, 1.0, 0.3, 0.8), 2.0)
	# 탈출구·내려가는 길·상자: 지금 시야에 보일 때만 (미니맵과 같은 규칙)
	for it: Dictionary in z.interactables:
		var ip: Vector3 = it["pos"]
		var is_exit := String(it["label"]).begins_with("탈출")
		if main.can_see(ip, 0.9):
			if is_exit:
				it["found"] = true   # 한 번 찾은 탈출구는 지도에 계속 남는다
		elif not (is_exit and bool(it.get("found", false))):
			continue
		if not cellbox.has_point(Vector2(ip.x, ip.z)):
			continue
		var mp: Vector2 = to.call(ip)
		if String(it["label"]).begins_with("탈출"):
			map_view.draw_circle(mp, 7.0, Color(1.0, 0.82, 0.35))
			map_view.draw_arc(mp, 12.0, 0, TAU, 24, Color(1.0, 0.82, 0.35, 0.6), 1.5)
		elif it.has("descent"):
			map_view.draw_colored_polygon(PackedVector2Array([mp + Vector2(0, -9), mp + Vector2(8, 0), mp + Vector2(0, 9), mp + Vector2(-8, 0)]), Color(0.5, 0.75, 1.0))
		elif it.has("chest"):
			var chc: Color = Zone.CHEST_COLORS[int(it.get("tier", 0))]
			map_view.draw_rect(Rect2(mp - Vector2(4, 4), Vector2(8, 8)), Color(chc.r, chc.g, chc.b, 1.0))
	for m: Monster in z.monsters:
		if m.visible and not m.dead and cellbox.has_point(Vector2(m.position.x, m.position.z)):
			var mm2: Vector2 = to.call(m.position)
			map_view.draw_circle(mm2, 5.0 if (m.is_boss or m.elite) else 3.5, Color(1.0, 0.5, 0.2) if (m.is_boss or m.elite) else Color(0.95, 0.3, 0.3))
	# 나 + 보는 방향
	var me: Vector2 = to.call(p.position)
	var va: float = main.view_ang
	var fd := xf.basis_xform(Vector2(sin(va), cos(va))).normalized()
	var sd := Vector2(-fd.y, fd.x)
	map_view.draw_colored_polygon(PackedVector2Array([me + fd * 15.0, me + sd * 6.5 - fd * 3.0, me - sd * 6.5 - fd * 3.0]), Color(0.6, 0.9, 1.0))
	map_view.draw_circle(me, 6.0, Color(0.6, 0.9, 1.0))
	map_view.draw_arc(me, 6.0, 0, TAU, 16, Color(0, 0, 0, 0.8), 1.5)
	# 글
	var ttl := "%s  ·  지도" % z.title
	map_view.draw_string(font_b, Vector2(w * 0.5 - font_b.get_string_size(ttl, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x * 0.5, 58), ttl, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_TEXT)
	var lg := "지나온 곳만 그려집니다   ·   ● 탈출구 (한 번 찾으면 계속 표시)  ◆ 내려가는 길  ■ 상자 (지금 보일 때만)   ·   %s 닫기" % ("M" if pc_mode else "지도 단추")
	map_view.draw_string(font, Vector2(w * 0.5 - font.get_string_size(lg, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x * 0.5, h - 30), lg, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, C_DIM)

# ───────── 미니맵 (반투명) ─────────
var _mm_img: Image
var _mm_tex: ImageTexture
var _mm_ver := -1
var _mm_zone: Zone

## 지도를 화면 시점(대각선 45도 + 기울기)과 같은 방향으로 놓는 변환: 칸 좌표 → 화면 좌표
const ISO_SQ := 0.67   # 위아래 눌림 (카메라가 42도로 내려다봄)
func _iso_xf(center_cell: Vector2, k: float, scr: Vector2) -> Transform2D:
	var xf := Transform2D.IDENTITY.translated(-center_cell)
	xf = xf.scaled(Vector2(k, k))
	xf = xf.rotated(deg_to_rad(main.CAM_YAW))
	xf = xf.scaled(Vector2(1.0, ISO_SQ))
	return xf.translated(scr)

func _draw_minimap_view() -> void:
	var p: Player = main.player
	var z: Zone = main.zone
	if p == null or z == null or not main.view_on or z.seen.size() != z.gw * z.gh:
		return
	var cv := mini_view
	var sz := cv.size
	if _mm_zone != z or _mm_img == null or _mm_img.get_width() != z.gw or _mm_ver > z.seen_log.size():
		# 지역이 바뀌면 처음부터 새로 만든다
		_mm_img = Image.create(z.gw, z.gh, false, Image.FORMAT_RGBA8)
		_mm_zone = z
		_mm_ver = 0
		_mm_tex = null
	if _mm_ver < z.seen_log.size() or _mm_tex == null:
		# 새로 본 칸만 칠한다 (전체를 다시 칠하면 순간 렉이 생긴다)
		var log := z.seen_log
		for i in range(_mm_ver, log.size()):
			var ci := log[i]
			var cx := ci % z.gw
			var cz := ci / z.gw
			_mm_img.set_pixel(cx, cz, Color(0.3, 0.33, 0.42, 0.6) if z.is_blocked(cx, cz) else Color(0.8, 0.86, 1.0, 0.5))
		_mm_ver = log.size()
		if _mm_tex == null:
			_mm_tex = ImageTexture.create_from_image(_mm_img)
		else:
			_mm_tex.update(_mm_img)
	cv.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.02, 0.03, 0.05, 0.38))
	# 나를 가운데 두고 화면과 같은 방향으로 돌려 그린다
	var k := 2.8
	var xf := _iso_xf(Vector2(p.position.x, p.position.z), k, sz * 0.5)
	cv.draw_set_transform_matrix(xf)
	cv.draw_texture_rect(_mm_tex, Rect2(0, 0, z.gw, z.gh), false)
	cv.draw_set_transform_matrix(Transform2D.IDENTITY)
	var box := Rect2(Vector2(-6, -6), sz + Vector2(12, 12))
	# 몰려오는 독안개 범위
	if main.creep_r > 0.0 and Game.has_mod("creep"):
		var pts := PackedVector2Array()
		for ai in 49:
			var a := TAU * ai / 48.0
			pts.append(xf * (Vector2(z.spawn.x, z.spawn.z) + Vector2(cos(a), sin(a)) * main.creep_r))
		cv.draw_colored_polygon(pts, Color(0.4, 0.9, 0.25, 0.16))
		cv.draw_polyline(pts, Color(0.5, 1.0, 0.3, 0.75), 1.5)
	# 탈출구·상자 (지금 시야에 보일 때만)
	for it: Dictionary in z.interactables:
		var ip: Vector3 = it["pos"]
		var is_exit := String(it["label"]).begins_with("탈출")
		if main.can_see(ip, 0.9):
			if is_exit:
				it["found"] = true
		elif not (is_exit and bool(it.get("found", false))):
			continue
		var dp: Vector2 = xf * Vector2(ip.x, ip.z)
		if not box.has_point(dp):
			continue
		var lab := String(it["label"])
		if lab.begins_with("탈출"):
			cv.draw_circle(dp, 4.5, Color(1.0, 0.82, 0.35, 0.95))
			cv.draw_arc(dp, 7.0, 0, TAU, 16, Color(1.0, 0.82, 0.35, 0.6), 1.0)
		elif it.has("descent"):
			cv.draw_colored_polygon(PackedVector2Array([dp + Vector2(0, -6), dp + Vector2(5, 0), dp + Vector2(0, 6), dp + Vector2(-5, 0)]), Color(0.5, 0.75, 1.0, 0.95))
		elif it.has("chest"):
			var cc: Color = Zone.CHEST_COLORS[int(it.get("tier", 0))]
			cv.draw_rect(Rect2(dp - Vector2(2.5, 2.5), Vector2(5, 5)), Color(cc.r, cc.g, cc.b, 0.95))
	# 보이는 몬스터
	for m: Monster in z.monsters:
		if m.visible and not m.dead:
			var mp: Vector2 = xf * Vector2(m.position.x, m.position.z)
			if box.has_point(mp):
				cv.draw_circle(mp, 4.0 if (m.is_boss or m.elite) else 2.6, Color(1.0, 0.5, 0.2, 0.95) if (m.is_boss or m.elite) else Color(0.95, 0.3, 0.3, 0.9))
	# 나 + 보는 방향 (작은 화살표)
	var me: Vector2 = sz * 0.5
	var va: float = main.view_ang
	var fd := xf.basis_xform(Vector2(sin(va), cos(va)))
	fd = fd.normalized() if fd.length() > 0.001 else Vector2(0, -1)
	var sd := Vector2(-fd.y, fd.x)
	cv.draw_colored_polygon(PackedVector2Array([me + fd * 9.0, me + sd * 4.0 - fd * 2.0, me - sd * 4.0 - fd * 2.0]), Color(0.6, 0.9, 1.0, 0.95))
	cv.draw_circle(me, 3.2, Color(0.6, 0.9, 1.0))
	cv.draw_arc(me, 3.2, 0, TAU, 12, Color(0, 0, 0, 0.7), 1.0)
	# (12-02 19:54 팀장님) 미니맵 테두리 없음 — 놋쇠 2px 테도, 예전 1px 선도 그리지 않는다

# ───────── 전투 단추 배치 ─────────
func _buttons() -> Dictionary:
	var w := size.x
	var h := size.y
	var a := Vector2(w - 124, h - 124)
	var d := {"attack": [a, 66.0]}
	var angs := [188.0, 222.0, 256.0, 290.0]
	for i in 4:
		var r := deg_to_rad(angs[i])
		d["s%d" % i] = [a + Vector2(cos(r), sin(r)) * 152.0, 40.0]
	d["awaken"] = [Vector2(w - 330, h - 206), 44.0]
	d["potion"] = [Vector2(w - 372, h - 74), 40.0]   # 방어 단추를 없앤 자리
	d["potsw"] = [Vector2(w - 372, h - 74) + Vector2(-30, -42), 16.0]   # (12-04) 하급·중급 바꾸기 (작은 딱지)
	return d

func _release_all() -> void:
	touch_move = Vector2.ZERO
	attack_held = false
	block_held = false
	joy_id = -1
	btn_touch.clear()

func _input(event: InputEvent) -> void:
	# 끄는 중 손가락·마우스 자리 (창 밖에 놓았는지 볼 때 쓴다)
	if not drag.is_empty() and (event is InputEventMouseMotion or event is InputEventMouseButton or event is InputEventScreenDrag or event is InputEventScreenTouch):
		_drag_pos = event.position
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = (event as InputEventKey).physical_keycode
		if kc == KEY_ENTER and (event as InputEventKey).alt_pressed:
			fs_set(not fs_is())   # Alt+Enter: 전체 화면 켜고 끄기
			get_viewport().set_input_as_handled()
			return
		if modal != null and modal_kind == "debug_pw":
			var dg := [KEY_0, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9].find(kc)
			if dg < 0:
				dg = [KEY_KP_0, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_7, KEY_KP_8, KEY_KP_9].find(kc)
			if dg >= 0:
				_pw_key(str(dg))
				get_viewport().set_input_as_handled()
				return
			if kc == KEY_BACKSPACE:
				_pw_key("del")
				get_viewport().set_input_as_handled()
				return
		if modal != null and modal_kind == "perk":
			if Time.get_ticks_msec() < perk_lock_ms:
				get_viewport().set_input_as_handled()   # 막 뜬 창: 잠깐은 눌러도 안 고른다
				return
			var offer: Array = Game.raid.get("offer", [])
			var pi := [KEY_1, KEY_2, KEY_3].find(kc)
			if pi >= 0 and pi < offer.size():
				_take_perk(String(offer[pi]))
			elif kc == KEY_R:
				_reroll_perk()
			get_viewport().set_input_as_handled()
			return
		if modal != null and modal_kind == "lantern_view" and kc == KEY_L:
			close_modal()
			get_viewport().set_input_as_handled()
			return
		if modal != null and modal_kind == "jobskills" and kc == KEY_K:
			close_modal()
			get_viewport().set_input_as_handled()
			return
		if modal != null and kc == KEY_ESCAPE and modal_kind != "create" and modal_kind != "title":
			close_modal()
			get_viewport().set_input_as_handled()
			return
		if modal != null and modal_kind == "inventory" and (kc == KEY_B or kc == KEY_I or kc == KEY_TAB or kc == KEY_U):
			# (12-02 팀장님) 가방 창 I · 장비 창 U 따로: 열려 있는 쪽 키를 누르면 그 창만 닫히고, 다른 쪽 키를 누르면 옆에 함께 열린다
			# (12-02 16:01 팀장님) 가방·장비를 다시 한 화면으로: I·U·B·Tab 모두 같은 창을 열고 닫는다
			# (12-02 17:52 팀장님) 다시 따로: I(B·Tab)는 가방 창만, U는 장비 창만 열고 닫는다. 둘 다 닫히면 끝
			if inv_mode == "char":
				_inv_close("eq") if kc == KEY_U and inv_eq else (_inv_close("bag") if kc != KEY_U and inv_bag else _inv_open(kc == KEY_U))
			elif kc != KEY_U:
				close_modal()
			get_viewport().set_input_as_handled()
			return
		if modal != null and modal_kind == "inventory" and (kc == KEY_R or kc == KEY_E or kc == KEY_Q):
			var rdir := -1 if kc == KEY_Q else 1
			if get_viewport().gui_is_dragging() and not drag.is_empty():
				_drag_rotate(rdir)
			else:
				_hover_pick()   # 마우스를 올려 둔 물건에 바로 (없으면 골라 둔 물건)
				_rotate_sel(rdir)
			get_viewport().set_input_as_handled()
			return
		if pc_mode and modal != null and modal_kind == "inventory" and kc == KEY_P and not get_viewport().gui_is_dragging():
			_hover_sell()
			get_viewport().set_input_as_handled()
			return
		if modal != null and modal_kind == "inventory" and inv_mode == "loot" and kc == KEY_F:
			_take_all()
			get_viewport().set_input_as_handled()
			return
	if main.player == null:
		return
	if modal != null:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			if main.player.dead:
				return
			var bs := _buttons()
			for bname: String in bs:
				var b: Array = bs[bname]
				if e.position.distance_to(b[0]) <= float(b[1]) + 8.0:
					btn_touch[e.index] = bname
					_press(bname)
					return
			for rb: Button in [btn_menu, btn_bag, btn_equip, btn_auto, btn_return, btn_prompt, btn_perk, btn_map]:
				if rb.visible and rb.get_global_rect().grow(6).has_point(e.position):
					return
			if pc_mode:
				return
			if joy_id == -1 and e.position.x < size.x * 0.5 and e.position.y > 110.0:
				joy_id = e.index
				joy_origin = e.position
				joy_pos = e.position
				touch_move = Vector2.ZERO
		else:
			if e.index == joy_id:
				joy_id = -1
				touch_move = Vector2.ZERO
			if btn_touch.has(e.index):
				var bname2: String = btn_touch[e.index]
				btn_touch.erase(e.index)
				if bname2 == "attack": attack_held = false
				if bname2 == "block": block_held = false
	elif event is InputEventScreenDrag:
		var dr := event as InputEventScreenDrag
		if dr.index == joy_id:
			joy_pos = dr.position
			var v := (joy_pos - joy_origin) / 72.0
			if v.length() > 1.0:
				v = v.normalized()
				joy_pos = joy_origin + v * 72.0
			touch_move = v

func point_on_button(pos: Vector2) -> bool:
	var bs := _buttons()
	for bname: String in bs:
		var b: Array = bs[bname]
		if pos.distance_to(b[0]) <= float(b[1]) + 8.0:
			return true
	return false

func _press(bname: String) -> void:
	var p: Player = main.player
	match bname:
		"attack": attack_held = true
		"block": block_held = true
		"awaken": p.intent["awaken"] = true
		"potion": p.intent["potion"] = true
		"potsw": Game.cycle_potion_sel()
		_:
			if bname.begins_with("s"):
				p.intent["skill"] = int(bname.substr(1))

func do_interact() -> void:
	if modal != null or cur_interact.is_empty():
		return
	var fn: Callable = cur_interact["action"]
	_release_all()
	if fn.is_valid():
		fn.call()

func _toggle_auto() -> void:
	main.auto_hunt = not main.auto_hunt
	add_log("자동 사냥을 %s." % ("켰습니다" if main.auto_hunt else "껐습니다"), C_DIM)

func _ask_return() -> void:
	show_dialog("귀환 주문서", "귀환 주문서를 사용해 등불 마을로 돌아갈까요?\n(보유: %d장)" % int(Game.p["scrolls"]), [
		["사용한다", main.use_return_scroll],
		["취소", Callable()],
	])

func _process(delta: float) -> void:
	if not Perf.on:
		_proc_body(delta)
		return
	var _t0 := Time.get_ticks_usec()
	_proc_body(delta)
	Perf.add("hud_proc", Time.get_ticks_usec() - _t0)

func _proc_body(delta: float) -> void:
	_bag_drag_scroll(delta)
	_stash_drag_scroll(delta)
	_debug_tag_update()
	title_t += delta
	for l: Dictionary in logs.duplicate():
		l["t"] = float(l["t"]) + delta
		if float(l["t"]) > 5.5:
			logs.erase(l)
	var playing: bool = main.player != null and main.zone != null
	# 미궁 레벨업: 싸우는 중에는 창을 띄우지 않고(막 누르다 잘못 고르는 일 방지) 「능력 고르기」 단추만 깜빡인다.
	# 주변이 조용해지면 저절로 뜬다. 단추를 누르거나 C 를 눌러 바로 열 수도 있다.
	var perk_wait: bool = playing and Game.in_raid() and int(Game.raid.get("pending", 0)) > 0 and not main.player.dead
	if perk_wait and modal == null and not main.chan_on and not main.in_combat():
		calm_t += delta
		if calm_t > 0.6:
			show_perk_choice()
	else:
		calm_t = 0.0
	btn_perk.visible = perk_wait and modal == null
	if btn_perk.visible:
		btn_perk.text = "능력 고르기 %d%s" % [int(Game.raid.get("pending", 0)), "   전투 중" if main.fighting_now() else ("   [C]" if pc_mode else "")]
		btn_perk.size = btn_perk.get_minimum_size()
		btn_perk.position = Vector2(328, 86.0 - btn_perk.size.y * 0.5)   # 미궁 레벨 막대 바로 오른쪽
		var pk2 := 0.78 + 0.22 * sin(Time.get_ticks_msec() * 0.008)   # 놋쇠 판은 너무 흐려지면 꺼진 단추처럼 보여 깜빡임 폭을 줄임
		btn_perk.modulate = Color(1, 1, 1, pk2)
	btn_bag.visible = playing and modal == null
	btn_equip.visible = playing and modal == null   # (12-02 화면 개편) 장비 창(U)이 따로 열리므로 단추도 따로
	btn_menu.visible = playing and modal == null
	btn_auto.visible = false   # 탈출형으로 바뀌며 자동 사냥은 뺐다
	btn_return.visible = false # 귀환 주문서 대신 탈출구로 나간다
	if playing:
		btn_auto.text = "자동 켜짐" if main.auto_hunt else "자동 사냥"
		if pc_mode:
			btn_auto.text += "  T"
		btn_map.visible = playing and modal == null and main.view_on
		if map_open and (modal != null or not main.view_on or main.player.dead):
			map_open = false
		map_view.visible = map_open
		if map_open:
			map_view.queue_redraw()
		# 오른쪽 위 둥근 단추: 왼쪽부터 지도 · 가방 · 장비 · 메뉴 (그림 단추는 글자를 쓰지 않는다)
		var x := size.x - 27.0
		for b: Button in [btn_menu, btn_equip, btn_bag, btn_map, btn_return, btn_auto]:
			if b.visible:
				b.size = b.custom_minimum_size
				x -= b.size.x
				b.position = Vector2(x, 20)
				x -= 7.0
		cur_interact = main.nearest_interact() if modal == null else {}
		btn_prompt.visible = not cur_interact.is_empty()
		if btn_prompt.visible:
			btn_prompt.text = String(cur_interact["label"]) + ("   [F]" if pc_mode else "")
			btn_prompt.size = Vector2(maxf(300.0, btn_prompt.get_minimum_size().x), 58)
			btn_prompt.position = Vector2((size.x - btn_prompt.size.x) * 0.5, size.y - 150.0)
	else:
		btn_prompt.visible = false
	queue_redraw()

# ───────── 그리기 ─────────
func _txt(pos: Vector2, text: String, fsize: int, c: Color, align := 0, bold := false, outline := 0) -> void:
	var f := font_b if bold else font
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var p := pos
	if align == 1: p.x -= w * 0.5
	elif align == 2: p.x -= w
	if outline > 0:
		draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, outline, Color(0, 0, 0, 0.85 * c.a))
	draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, c)

func _bar(r: Rect2, k: float, c: Color, bg := Color(0, 0, 0, 0.6)) -> void:
	draw_rect(r, bg)
	draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0.0, 1.0), r.size.y)), c)
	draw_rect(r, Color(0, 0, 0, 0.8), false, 1.0)

func _pie(center: Vector2, radius: float, k: float, c: Color) -> void:
	if k <= 0.0:
		return
	var pts := PackedVector2Array([center])
	var steps := 28
	for i in steps + 1:
		var a := -PI * 0.5 + TAU * k * float(i) / float(steps)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	if pts.size() >= 3:
		draw_colored_polygon(pts, c)

func _icon_circle(center: Vector2, radius: float, t: Texture2D, mod := Color(1, 1, 1)) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 32:
		var a := TAU * float(i) / 32.0
		var v := Vector2(cos(a), sin(a))
		pts.append(center + v * radius)
		uvs.append(Vector2(0.5, 0.5) + v * 0.46)
	draw_colored_polygon(pts, mod, uvs, t)

func _round_btn(center: Vector2, radius: float, label: String, held: bool, ring: Color, fsize := 16, icon: Texture2D = null) -> void:
	draw_circle(center, radius, Color(0.05, 0.065, 0.09, 0.72))
	if icon:
		_icon_circle(center, radius - 3.0, icon, Color(1.25, 1.25, 1.25) if held else Color(1, 1, 1, 0.95))
		label = ""
	if held:
		draw_circle(center, radius, Color(ring.r, ring.g, ring.b, 0.3))
	draw_arc(center, radius, 0, TAU, 40, ring, 2.0, true)
	var parts := label.split(" ")
	if parts.size() == 1:
		_txt(center + Vector2(0, fsize * 0.36), label, fsize, C_TEXT, 1, true)
	else:
		_txt(center + Vector2(0, -2), parts[0], fsize, C_TEXT, 1, true)
		_txt(center + Vector2(0, fsize + 0.0), parts[1], fsize, C_TEXT, 1, true)

func _draw() -> void:
	if not Perf.on:
		_draw_body()
		return
	var _t0 := Time.get_ticks_usec()
	_draw_body()
	Perf.add("hud_draw", Time.get_ticks_usec() - _t0)

func _draw_body() -> void:
	if main == null or main.player == null or main.zone == null:
		return
	var p: Player = main.player
	var z: Zone = main.zone
	var w := size.x
	var h := size.y
	# 각성·위험 테두리
	if p.awaken_t > 0.0:
		for i in 5:
			draw_rect(Rect2(i * 5, i * 5, w - i * 10, h - i * 10), Color(0.4, 0.75, 1.0, 0.16 - i * 0.03), false, 5.0)
	var hpk := float(Game.p["hp"]) / Game.max_hp()
	if hpk < 0.3 and not p.dead:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		for i in 4:
			draw_rect(Rect2(i * 6, i * 6, w - i * 12, h - i * 12), Color(1.0, 0.15, 0.1, (0.2 - i * 0.045) * pulse), false, 6.0)

	if main.hurt_flash > 0.0:
		for i in 5:
			draw_rect(Rect2(i * 7, i * 7, w - i * 14, h - i * 14), Color(1.0, 0.1, 0.08, (0.3 - i * 0.055) * main.hurt_flash), false, 7.0)
	# 시야 어둠은 이제 3D 화면의 어둠 판(디아블로식)이 그린다
	if pc_mode and not p.dead:
		_draw_mouse_marks()
	# 이름표(대화 상대·출입구)
	var see := 9.5 if z.is_dark else 16.0
	for lb: Dictionary in z.labels:
		var lp: Vector3 = lb["pos"]
		if bool(lb.get("far", false)):
			# 갈림길 표지: 항상 보이고, 화면 밖으로 나가지 않게 안쪽으로 당겨 그린다
			var fs := int(lb.get("size", 17))
			var fpos: Vector2 = main.world_to_screen(lp).clamp(Vector2(150, 190), Vector2(w - 150, h - 230))
			_txt(fpos, String(lb["text"]), fs, lb["color"], 1, true, 8)
			if String(lb.get("sub", "")) != "":
				_txt(fpos + Vector2(0, 26), String(lb["sub"]), 15, Color(0.84, 0.88, 0.96), 1, true, 5)
		elif Vector2(lp.x - p.position.x, lp.z - p.position.z).length() < see and main.can_see(Vector3(lp.x, 0, lp.z), 0.9):
			var lsp: Vector2 = main.world_to_screen(lp)
			var lc: Color = lb["color"]
			if bool(lb.get("dodge", false)) and not p.dead:
				# (12-02 팀장님) 방 이름처럼 빈 자리에 뜬 글자: 화면에서 내 캐릭터와 겹치면 서서히 숨긴다
				# 캐릭터 상자(머리 위 생명바 ~ 발밑, 좌우 45) 안이면 안 보이고, 상자에서 60픽셀 떨어지면 다 보인다
				var feet: Vector2 = main.world_to_screen(p.position)
				var head: Vector2 = main.world_to_screen(p.position + Vector3(0, 2.3, 0))
				var box := Rect2(feet.x - 45.0, head.y - 6.0, 90.0, feet.y - head.y + 26.0)
				var dx := maxf(0.0, maxf(box.position.x - lsp.x, lsp.x - box.end.x))
				var dy := maxf(0.0, maxf(box.position.y - lsp.y, lsp.y - box.end.y))
				lc.a *= clampf(Vector2(dx, dy).length() / 60.0, 0.0, 1.0)
			if lc.a > 0.02:
				_txt(lsp, String(lb["text"]), 17, lc, 1, true, 5)
	# (12-04) 황야 고블린: 머리 위 「?」·「!」 · 시전 막대 (알비온식)
	for m: Monster in z.monsters:
		if not (m is Goblin) or m.dead or not m.visible:
			continue
		var g := m as Goblin
		var gp: Vector2 = main.world_to_screen(g.position + Vector3(0, 2.25 * g.vis.base_s + 0.4, 0))
		if g.alert_mark == "?":
			var k := clampf(g.sus_t / Goblin.NOTICE_SEC, 0.0, 1.0)
			_txt(gp + Vector2(0, -6), "?", 30, Color(1.0, 0.86, 0.3).lerp(Color(1.0, 0.45, 0.25), k), 1, true, 6)
		elif g.alert_mark == "!":
			_txt(gp + Vector2(0, -6), "!", 34, Color(1.0, 0.32, 0.22), 1, true, 6)
		if g.cast_total > 0.0 and g.state == "cast":
			# 시전 막대: 생명 막대 바로 아래 (이름과 겹치지 않게)
			var hp_sp: Vector2 = main.world_to_screen(g.position + Vector3(0, 1.75, 0))
			var cb := Rect2(hp_sp.x - 40, hp_sp.y + 11, 80, 7)
			draw_rect(cb, Color(0, 0, 0, 0.7))
			draw_rect(Rect2(cb.position, Vector2(cb.size.x * clampf(g.state_t / g.cast_total, 0.0, 1.0), cb.size.y)), Color(1.0, 0.68, 0.25))
			draw_rect(cb, Color(HudSkin.BRASS, 0.9), false, 1.0)
			_txt(Vector2(hp_sp.x, hp_sp.y + 34), g.cast_name, 14, Color(1.0, 0.86, 0.6), 1, true, 4)
	# 몬스터 생명력
	for m: Monster in z.monsters:
		if m.is_boss or m.show_hp_t <= 0.0 or not m.visible:
			continue
		var sp: Vector2 = main.world_to_screen(m.position + Vector3(0, 1.75, 0))
		_bar(Rect2(sp.x - 26, sp.y, 52, 6), m.hp / m.max_hp, Color(0.9, 0.25, 0.22))
		if m is Goblin and (m as Goblin).shield_hp > 0.0:
			draw_rect(Rect2(sp.x - 26, sp.y - 3, 52.0 * clampf((m as Goblin).shield_hp / m.max_hp, 0.0, 1.0), 2), Color(0.65, 0.88, 1.0))
		_txt(sp + Vector2(0, -5), "Lv.%d %s" % [m.level, m.display_name()], 14 if m.elite else 13, Color(1.0, 0.72, 0.35) if m.elite else Color(0.95, 0.9, 0.85), 1, m.elite, 4)
	# 내 머리 위 작은 생명바 (설정에서 켜기·끄기, 투명도)
	if bool(Game.settings.get("mini_hp", true)) and not p.dead and not main.chan_on:
		var ma := clampf(float(Game.settings.get("mini_hp_alpha", 0.85)), 0.1, 1.0)
		var hp_sp: Vector2 = main.world_to_screen(p.position + Vector3(0, 2.15, 0))
		var hr := Rect2(hp_sp.x - 30, hp_sp.y, 60, 6)
		var hk := clampf(float(Game.p["hp"]) / Game.max_hp(), 0.0, 1.0)
		var hc := Color(0.35, 0.85, 0.4) if hk > 0.5 else (Color(0.95, 0.75, 0.25) if hk > 0.25 else Color(0.95, 0.3, 0.25))
		draw_rect(hr, Color(0, 0, 0, 0.6 * ma))
		draw_rect(Rect2(hr.position, Vector2(hr.size.x * hk, hr.size.y)), Color(hc, ma))
		draw_rect(hr, Color(0, 0, 0, 0.8 * ma), false, 1.0)
	# 상자 여는 중
	if main.chan_on:
		var cp2: Vector2 = main.world_to_screen(p.position + Vector3(0, 2.5, 0))
		_bar(Rect2(cp2.x - 70, cp2.y, 140, 10), clampf(main.chan_t / main.chan_dur, 0.0, 1.0), Color(1.0, 0.85, 0.4))
		_txt(cp2 + Vector2(0, -8), main.chan_text, 16, Color(1.0, 0.92, 0.7), 1, true, 5)
	# 떠오르는 숫자
	for f: Dictionary in main.floaters:
		var t := float(f["t"])
		var fp: Vector2 = main.world_to_screen(f["pos"]) + Vector2(0, -t * 52.0)
		var c: Color = f["color"]
		c.a = clampf(1.6 - t * 1.8, 0.0, 1.0)
		var pop := 1.0 + 0.9 * maxf(0.0, 1.0 - t / 0.13)
		_txt(fp, String(f["text"]), int((36.0 if bool(f["big"]) else 22.0) * pop), c, 1, true, 6)

	# 왼쪽 위: 내 정보 (12-02 화면 개편 1단계, 이슈 #28: 남색 상자 없이 놋쇠 테 얼굴 원 + 레벨 딱지 + 막대)
	HudSkin.draw_status(self, hpk)
	HudSkin.draw_top_strip(self, [btn_menu, btn_equip, btn_bag, btn_map])   # (12-02 20:52 팀장님) 오른쪽 위 단추도 석판
	if Game.in_raid():
		var mt: String = Game.mods_text()
		var info_line := ""
		if mt != "":
			info_line = "이번 미궁  ·  " + mt + ("   (보상 +%d%%)" % int(roundf((Game.reward_mult() - 1.0) * 100.0)) if Game.reward_mult() > 1.001 else "")
		if Game.depth() > 1 or Game.risk() > 1.0:
			# 깊은 층·보상 배율: 위험과 좋은 물건 확률이 (층수 × 배율) 배
			var dm: float = Game.depth_mult()
			info_line = "%d층%s  ·  위험 · 좋은 물건 ×%s" % [Game.depth(), "  ·  %s ×%s" % [String(Game.raid.get("risk_name", "")), str(Game.risk())] if Game.risk() > 1.0 else "", str(snappedf(dm, 0.1))] + ("      " + info_line if info_line != "" else "")
		if info_line != "":
			_txt(Vector2(size.x * 0.5, 110), info_line, 14, Color(0.82, 0.68, 1.0) if Game.has_mod("dusk") else (Color(0.75, 1.0, 0.6) if Game.has_mod("creep") or Game.has_mod("gas") else HudSkin.TXT), 1, true, 4)
		if main.in_creep(main.player.position):
			var pulse2 := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
			for i in 6:
				draw_rect(Rect2(i * 9, i * 9, size.x - i * 18, size.y - i * 18), Color(0.4, 0.9, 0.25, (0.22 - i * 0.035) * (0.6 + 0.4 * pulse2)), false, 9.0)
		var pks: String = Game.perk_summary()
		if pks != "":
			_txt(Vector2(20, 144), pks, 13, Color(HudSkin.TXT, 0.9), 0, false, 3)
		# 위 가운데: 미궁 시간 (= 랜턴 기름) — 원래의 푸른빛 + 혼 아이콘이 점점 떨어지는 식 (12-02 19:44 팀장님), 2분 남으면 보랏빛
		HudSkin.draw_oil(self)
		if z.calm:
			_txt(Vector2(size.x * 0.5, 132 if info_line != "" else 110), "쉬어 가는 곳 · 랜턴 기름이 줄지 않습니다", 13, Color(HudSkin.TXT_DIM, 0.95), 1, false, 3)

	# 위 가운데: 지역 이름 / 보스
	_txt(Vector2(w * 0.5, 38), zone_title, 18, HudSkin.TXT, 1, true, 5)
	if title_t < 2.6:
		var ta := clampf(minf(title_t * 3.0, (2.6 - title_t) * 2.0), 0.0, 1.0)
		_txt(Vector2(w * 0.5, h * 0.3), zone_title, 46, Color(HudSkin.TXT, ta), 1, true, 8)
		draw_rect(Rect2(w * 0.5 - 150, h * 0.3 + 16, 300, 1), Color(HudSkin.BRASS, ta * 0.8))
	for m: Monster in z.monsters:
		# (12-03 팀장님) 무덤지기 이름·생명 막대는 거의 코앞(7m 안)에 와야 보인다
		if m.is_boss and not m.dead and m.state != "idle" and m.position.distance_to(p.position) < 7.0:
			var by := 68.0 if Game.in_raid() else 0.0   # 층·특성 안내 줄을 가리지 않게
			_txt(Vector2(w * 0.5, 74 + by), m.display_name(), 20, Color(1.0, 0.8, 0.7), 1, true, 5)
			_bar(Rect2(w * 0.5 - 230, 84 + by, 460, 14), m.hp / m.max_hp, Color(0.75, 0.2, 0.3))
	_draw_cast(p)
	if p.awaken_t > 0.0:
		_txt(Vector2(w * 0.5, h - 196), "황혼의 룬 해방" if p.is_mage() else "검신 각성", 20, Color(0.78, 0.66, 1.0) if p.is_mage() else C_BLUE, 1, true, 5)
		_bar(Rect2(w * 0.5 - 120, h - 186, 240, 8), p.awaken_t / 10.0, C_BLUE)

	# 알림 글
	var ly := 152.0 if not Game.in_raid() else (172.0 if Game.perk_summary() != "" else 152.0)
	for l: Dictionary in logs:
		var lc: Color = l["color"]
		lc.a = clampf(5.5 - float(l["t"]), 0.0, 1.0)
		_txt(Vector2(20, ly), String(l["text"]), 16, lc, 0, false, 4)
		ly += 24.0

	if p.dead:
		draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.55))
		_txt(Vector2(w * 0.5, h * 0.48), "쓰러졌습니다", 48, Color(1.0, 0.45, 0.4), 1, true, 8)
		if Game.in_raid():
			_txt(Vector2(w * 0.5, h * 0.48 + 46), "들고 온 것을 모두 잃습니다…", 20, Color(1.0, 0.75, 0.7), 1, false, 5)
		return
	if modal != null:
		return

	mini_view.visible = not map_open and main.view_on
	if mini_view.visible:
		mini_view.queue_redraw()
	if bool(Game.settings.get("fps", false)):
		var fps := Engine.get_frames_per_second()
		var fc := Color(0.6, 1.0, 0.6) if fps >= 50 else (Color(1.0, 0.85, 0.4) if fps >= 30 else Color(1.0, 0.45, 0.4))
		_txt(Vector2(w - 20, h - 14), "초당 %d장" % fps, 14, fc, 2, true, 4)
	if pc_mode:
		_draw_guide(h)
	else:
		_draw_joystick(h)
	_draw_buttons(p)

func _ground_ring(world: Vector3, radius_px: float, c: Color, width := 2.0) -> void:
	var sp: Vector2 = main.world_to_screen(world)
	draw_set_transform(sp, 0.0, Vector2(1.0, 0.55))
	draw_arc(Vector2.ZERO, radius_px, 0, TAU, 28, c, width, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_mouse_marks() -> void:
	var tgt: Monster = main.attack_target
	if tgt != null and is_instance_valid(tgt) and not tgt.dead:
		_ground_ring(tgt.position, 30.0 + 26.0 * tgt.radius, Color(1.0, 0.3, 0.25, 0.95), 2.5)
	var hv: Monster = main.hover
	if hv != null and is_instance_valid(hv) and not hv.dead and hv != tgt:
		_ground_ring(hv.position, 30.0 + 26.0 * hv.radius, Color(1.0, 0.6, 0.5, 0.6))
	if main.marker_t < 0.45:
		var k: float = main.marker_t / 0.45
		_ground_ring(main.marker_pos, 26.0 * (1.0 - k) + 5.0, Color(0.55, 0.9, 1.0, 1.0 - k), 2.5)

func _draw_joystick(h: float) -> void:
	var jo := joy_origin if joy_id != -1 else Vector2(150, h - 150)
	var jp := joy_pos if joy_id != -1 else jo
	draw_circle(jo, 78, Color(0.05, 0.065, 0.09, 0.4))
	draw_arc(jo, 78, 0, TAU, 48, Color(0.6, 0.7, 0.85, 0.5), 2.0, true)
	draw_circle(jp, 32, Color(0.55, 0.75, 1.0, 0.55 if joy_id != -1 else 0.3))

const GUIDE := [["이동", "땅을 클릭 (누르고 있기)"], ["공격", "몬스터 클릭 · A"], ["구르기", "스페이스"], ["기술", "Q  W  E  R (마우스 방향)"], ["각성·강화", "D"], ["물약 · 바꾸기", "1 · 2"], ["말 걸기", "클릭 · F"], ["멈춤", "S"], ["가방 · 장비", "I · U"], ["기술 설명", "K"], ["소울 랜턴", "L"], ["능력 고르기", "C"], ["지도", "M"]]

func _draw_guide(h: float) -> void:
	HudSkin.draw_guide(self, h)   # (12-02 화면 개편 1단계) 남색 상자 → 가죽 쪽지 폭 260 · 글자 13

func _key_badge(c: Vector2, key: String) -> void:
	var w := 16.0 + key.length() * 3.0
	draw_rect(Rect2(c.x - w * 0.5, c.y - 9, w, 18), Color(0.04, 0.05, 0.08, 0.92))
	draw_rect(Rect2(c.x - w * 0.5, c.y - 9, w, 18), Color(0.55, 0.65, 0.8, 0.8), false, 1.0)
	_txt(c + Vector2(0, 5), key, 12, C_TEXT, 1, true)

func _draw_buttons(p: Player) -> void:
	# 전투 단추
	var bs := _buttons()
	var ab: Array = bs["attack"]
	_round_btn(ab[0], ab[1], "공격", attack_held, Color(0.9, 0.92, 0.96, 0.9), 24)
	for i in 4:
		var sb: Array = bs["s%d" % i]
		var sks := p.skill_list()
		var cdk := p.skill_cd[i] / float(sks[i]["cd"])
		var ring := Color(1.0, 0.82, 0.45, 0.9) if p.empower else Color(0.6, 0.7, 0.85, 0.9)
		_round_btn(sb[0], sb[1], String(sks[i]["name"]) if cdk <= 0.0 else "", false, ring, 14 if not p.is_mage() else 12, p.skill_icon(i))
		if cdk > 0.0:
			_pie(sb[0], float(sb[1]) - 1.0, cdk, Color(0, 0, 0, 0.62))
			_txt(Vector2(sb[0]) + Vector2(0, 9), "%.0f" % ceilf(p.skill_cd[i]), 24, Color(1, 1, 1), 1, true, 4)
	var pb: Array = bs["potion"]
	var psel := Game.potion_sel()
	var ptex := Art.tex("icons/" + String(Game.POTIONS[psel]["icon"]))
	_round_btn(pb[0], pb[1], "물약", false, Color(0.9, 0.35, 0.35, 0.9), 15, ptex if ptex else Art.tex("icons/skill_potion"))
	if p.potion_cd > 0.0:
		_pie(pb[0], float(pb[1]) - 1.0, p.potion_cd / Game.POTION_CD, Color(0, 0, 0, 0.62))
		_txt(Vector2(pb[0]) + Vector2(0, 8), "%d" % int(ceilf(p.potion_cd)), 20, Color(1, 1, 1), 1, true, 4)
	_txt(Vector2(pb[0]) + Vector2(26, -22), str(Game.potions(psel)), 17, Color(1, 1, 1), 1, true, 4)
	if Game.hot_left > 0.0:
		# 지속 회복 중: 단추 둘레에 초록 띠가 줄어든다
		draw_arc(pb[0], float(pb[1]) + 3.0, -PI * 0.5, -PI * 0.5 + TAU * Game.hot_left / Game.POTION_DUR, 40, Color(0.45, 1.0, 0.55, 0.9), 3.0, true)
	# 하급·중급 바꾸기 딱지 (누르면 바뀜, PC는 2)
	var sw: Array = bs["potsw"]
	var swr := Rect2(Vector2(sw[0]) - Vector2(21, 10), Vector2(42, 20))
	draw_rect(swr, Color(0.16, 0.1, 0.07, 0.92))
	draw_rect(swr, Color(0.85, 0.68, 0.4, 0.95), false, 1.0)
	_txt(Vector2(sw[0]) + Vector2(0, 4.5), "하급" if psel == "lo" else "중급", 12, Color(1.0, 0.9, 0.7), 1, true, 3)
	var wb: Array = bs["awaken"]
	var ready := p.orbs >= 3.0
	var glow := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.01)
	if ready:
		draw_circle(wb[0], float(wb[1]) + 6.0, Color(0.62, 0.45, 1.0, 0.25 + 0.25 * glow) if p.is_mage() else Color(0.4, 0.75, 1.0, 0.25 + 0.25 * glow))
	_round_btn(wb[0], wb[1], ("해방" if p.is_mage() else "각성") if ready or p.orbs < 1.0 else "강화", false, (Color(0.72, 0.56, 1.0, 0.95) if p.is_mage() else C_BLUE) if p.orbs >= 1.0 else Color(0.4, 0.45, 0.55, 0.8), 17, p.awaken_icon())
	if p.orbs < 1.0 and p.awaken_icon():
		draw_circle(wb[0], float(wb[1]) - 3.0, Color(0, 0, 0, 0.5))
	for i in 3:
		var oc := Vector2(wb[0]) + Vector2(-26 + i * 26, -float(wb[1]) - 16.0)
		draw_circle(oc, 10, Color(0.04, 0.06, 0.09, 0.85))
		var fill := clampf(p.orbs - float(i), 0.0, 1.0)
		if fill > 0.0:
			draw_circle(oc, 9.0 * sqrt(fill), Color(0.67, 0.46, 1.0, 0.55 + 0.45 * fill) if p.is_mage() else Color(0.5, 0.82, 1.0, 0.55 + 0.45 * fill))
		draw_arc(oc, 10, 0, TAU, 20, Color(0.78, 0.66, 1.0, 0.9) if p.is_mage() else Color(0.6, 0.8, 1.0, 0.9), 1.5, true)
	if pc_mode:
		var keys := {"attack": "A", "s0": "Q", "s1": "W", "s2": "E", "s3": "R", "awaken": "D", "potion": "1"}
		for bn: String in keys:
			var bt: Array = bs[bn]
			_key_badge(Vector2(bt[0]) + Vector2(float(bt[1]) * 0.72, float(bt[1]) * 0.72), keys[bn])
		_key_badge(Vector2(bs["potsw"][0]) + Vector2(-31, 0), "2")   # 하급·중급 바꾸기 딱지 왼쪽

# ───────── 창(대화·가방·상점·캐릭터 만들기) ─────────
func _open_modal(panel: Control, kind := "") -> void:
	if modal_kind == "inventory" and inv_mode == "sell" and kind != "inventory":
		Game.return_sell()
	if kind != "inventory":
		_close_discard_box()
	_drop_modal()
	modal_kind = kind
	_release_all()
	modal = panel
	if panel.has_meta("slate"):
		HudSkin.fit_panel(panel)   # 석판 창: 단추 높이 46
	add_child(panel)
	# 버리기 확인 상자는 새로 그린 창보다 항상 위 (창이 다시 그려지면 상자가 밑에 깔려 단추가 안 눌리던 것)
	if is_instance_valid(_discard_box):
		move_child(_discard_box, -1)
	# 가방·상자를 보는 동안에는 시간이 멈추지 않는다 (다른 창은 멈춤)
	get_tree().paused = kind != "inventory"
	_center.call_deferred(panel)

func _center(p0) -> void:
	# 창이 곧바로 닫혀 사라졌으면 아무것도 안 한다
	if not is_instance_valid(p0):
		return
	var panel: Control = p0
	if modal_kind == "create" or modal_kind == "title" or panel.has_meta("free_layout"):
		return
	panel.reset_size()
	# 창이 화면보다 크면 잘리지 않게 줄여서 보여 준다 (12-02: 아이템 창 아래가 잘리던 것)
	panel.scale = Vector2.ONE
	var fit := minf(1.0, minf((size.x - 16.0) / maxf(1.0, panel.size.x), (size.y - 16.0) / maxf(1.0, panel.size.y)))
	if fit < 0.999:
		panel.pivot_offset = Vector2.ZERO
		panel.scale = Vector2(fit, fit)
	panel.position = ((size - panel.size * panel.scale) * 0.5).max(Vector2(8, 8))

func close_modal() -> void:
	if modal_kind == "inventory" and inv_mode == "sell":
		Game.return_sell()   # 팔지 않은 것은 가방으로 돌려놓는다
	_close_discard_box()
	# (12-02 23:17 팀장님) 끌어 옮긴 창 자리는 창을 닫으면 처음 자리로 돌아간다
	_pos_main.clear()
	_pos_sell.clear()
	_drop_modal()

func _drop_modal() -> void:
	if modal != null:
		modal.queue_free()
		modal = null
	modal_kind = ""
	get_tree().paused = false

## slate = true: (12-02 화면 개편 2단계, 이슈 #28) 남색 창 대신 황혼빛 석판 · 제목 놋쇠빛 24 · 안의 단추는 놋쇠 선 단추(높이 46)
func _panel(title: String, min_w: float, slate := false) -> Array:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(min_w, 0)
	if slate:
		pc.theme = HudSkin.panel_theme(self)
		pc.set_meta("slate", true)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12 if slate else 14)
	pc.add_child(vb)
	var t := Label.new()
	t.text = title
	t.add_theme_font_override("font", font_b)
	t.add_theme_font_size_override("font_size", 24 if slate else 26)
	t.add_theme_color_override("font_color", HudSkin.PAN_TITLE if slate else C_BLUE)
	vb.add_child(t)
	var line := ColorRect.new()
	line.color = Color(HudSkin.BRASS_LINE, 0.55) if slate else Color(C_LINE.r, C_LINE.g, C_LINE.b, 0.7)
	line.custom_minimum_size = Vector2(0, 1)
	vb.add_child(line)
	return [pc, vb]

func _set_icon(b: Button, t: Texture2D, w := 36) -> void:
	if t:
		b.icon = t
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", w)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT

func _btn(text: String, fn: Callable, min_w := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if min_w > 0.0:
		b.custom_minimum_size = Vector2(min_w, 50)
	else:
		b.custom_minimum_size = Vector2(0, 50)
	b.pressed.connect(fn)
	return b

## 닫기 단추의 ✕는 글자가 아니라 선으로 그린다 (12-02 19:59 팀장님: 「닫기 버튼이 깨져 있는데 x로 정확하게」).
## 게임 글꼴(프리텐다드)에 ✕(U+2715) 글자가 없어서, 다른 글꼴을 빌려 올 수 없는 기기에서는 깨진 네모로 보였다.
func _x_mark(b: Button, arm := 6.0, col := Color(0.9, 0.78, 0.58), w := 2.0) -> void:
	b.text = ""
	b.set_meta("close_x", true)
	b.draw.connect(func() -> void:
		var c := b.size * 0.5
		b.draw_line(c + Vector2(-arm, -arm), c + Vector2(arm, arm), col, w, true)
		b.draw_line(c + Vector2(arm, -arm), c + Vector2(-arm, arm), col, w, true))

## 둥근 가죽 닫기 단추 (가방·장비·창고·랜턴·상점 창 공통). px = 지름
func _x_btn(fn: Callable, px := 40.0) -> Button:
	var b := _btn("", fn, px)
	b.custom_minimum_size = Vector2(px, px)
	b.size = Vector2(px, px)
	for stn: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(stn, _box(Color(0.24, 0.15, 0.1, 0.95) if stn == "normal" else Color(0.32, 0.21, 0.13, 0.98), int(px * 0.5), Color(0.62, 0.45, 0.28), 0))
	_x_mark(b, roundf(px * 0.16))
	return b

func _with_portrait(pv: Array, who: String) -> void:
	var pt := Art.tex("portraits/" + String(PORTRAITS.get(who, "")))
	if pt == null:
		return
	var pc: PanelContainer = pv[0]
	var vb: VBoxContainer = pv[1]
	pc.remove_child(vb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 22)
	pc.add_child(hb)
	var img := TextureRect.new()
	img.texture = pt
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.custom_minimum_size = Vector2(190, 260)
	img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	img.size_flags_vertical = Control.SIZE_SHRINK_END
	hb.add_child(img)
	hb.add_child(vb)

func show_dialog(title: String, text: String, options: Array) -> void:
	var pv := _panel(title, 560, true)
	var vb: VBoxContainer = pv[1]
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(540, 0)
	l.add_theme_constant_override("line_spacing", 6)
	vb.add_child(l)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 4)
	vb.add_child(sp)
	for o: Array in options:
		vb.add_child(_btn(String(o[0]), _pick.bind(o[1])))
	_with_portrait(pv, title)
	_open_modal(pv[0])

func _pick(fn: Callable) -> void:
	close_modal()
	if fn.is_valid():
		fn.call()

# ───────── 미궁 레벨업: 능력 3개 중 하나 고르기 ─────────
## 「능력 고르기」 단추·C: 전투 중에는 열리지 않는다 (12-01 팀장님)
func open_perk_choice() -> void:
	if main.player != null and main.zone != null and main.fighting_now():
		if Time.get_ticks_msec() - perk_deny_ms > 700:
			perk_deny_ms = Time.get_ticks_msec()
			add_log("전투 중에는 능력을 고를 수 없습니다.", C_BLUE)
		return
	if modal == null and Game.in_raid() and int(Game.raid.get("pending", 0)) > 0 and not main.player.dead:
		show_perk_choice()

func show_perk_choice(lock_sec := 0.7) -> void:
	var offer: Array = Game.raid.get("offer", [])
	if offer.is_empty():
		offer = Game.roll_offer()
	if offer.is_empty():
		Game.raid["pending"] = 0
		return
	var pv := _panel("미궁 레벨 %d  ·  능력을 하나 고르세요" % Game.run_level(), 760)
	var vb: VBoxContainer = pv[1]
	var lock_btns: Array = []
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	for i in offer.size():
		var id := String(offer[i])
		var b := _perk_card(id, i)
		b.pressed.connect(_take_perk.bind(id))
		lock_btns.append(b)
		row.add_child(b)
	var left := int(Game.raid.get("reroll", 0))
	var rb := _btn("다시 뽑기 (%d번 남음)%s" % [left, "   [R]" if pc_mode else ""], _reroll_perk)
	rb.disabled = left <= 0
	vb.add_child(rb)
	if left > 0:
		lock_btns.append(rb)
	# 창이 뜬 직후 잠깐은 눌러도 고르지 않는다: 몬스터를 누르던 손이 그대로 능력을 고르는 일 방지
	perk_lock_ms = Time.get_ticks_msec() + int(lock_sec * 1000.0)
	if lock_sec > 0.0:
		for lb: Button in lock_btns:
			lb.disabled = true
			lb.modulate = Color(1, 1, 1, 0.55)
		get_tree().create_timer(lock_sec, true, false, true).timeout.connect(_perk_unlock.bind(lock_btns))
	var more := int(Game.raid.get("pending", 0)) - 1
	if more > 0:
		var ml := Label.new()
		ml.text = "고를 능력이 %d개 더 남았습니다." % more
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ml.add_theme_color_override("font_color", C_DIM)
		vb.add_child(ml)
	_open_modal(pv[0], "perk")

const PERK_CAT_COL := {"공격": Color(1.0, 0.55, 0.42), "생존": Color(0.5, 0.9, 0.6), "탐험": Color(0.55, 0.8, 1.0)}
const PERK_TIER_COL := {"일반": Color(0.36, 0.42, 0.52), "희귀": Color(0.38, 0.62, 1.0), "전설": Color(1.0, 0.78, 0.32), "대가": Color(0.9, 0.32, 0.3)}

## 능력 카드 한 장: 맨 위 분류 제목(공격·생존·탐험) → 이름 → 효과 → 단계
func _perk_card(id: String, i: int) -> Button:
	var pk: Dictionary = Game.PERKS[id]
	var cat := String(pk["cat"])
	var tier := String(pk["tier"])
	var cc: Color = PERK_CAT_COL[cat]
	var tc: Color = PERK_TIER_COL[tier]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(240, 200)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for stn: String in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.085, 0.095, 0.125, 0.98) if stn != "hover" else Color(0.12, 0.135, 0.17, 0.98)
		sb.border_color = tc if stn != "hover" else tc.lightened(0.25)
		sb.set_border_width_all(1)
		sb.border_width_top = 3
		sb.set_corner_radius_all(6)
		b.add_theme_stylebox_override(stn, sb)
	var cv := VBoxContainer.new()
	cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	cv.add_theme_constant_override("separation", 6)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cv)
	# 분류 제목 줄: 왼쪽 「공격」 · 오른쪽 등급
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(top)
	var ct := Label.new()
	ct.text = cat
	ct.add_theme_font_override("font", font_b)
	ct.add_theme_font_size_override("font_size", 17)
	ct.add_theme_color_override("font_color", cc)
	ct.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(ct)
	if tier != "일반":
		var tl := Label.new()
		tl.text = tier
		tl.add_theme_font_size_override("font_size", 13)
		tl.add_theme_color_override("font_color", tc.lightened(0.2))
		top.add_child(tl)
	var ln := ColorRect.new()
	ln.color = Color(cc.r, cc.g, cc.b, 0.35)
	ln.custom_minimum_size = Vector2(0, 1)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(ln)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(sp)
	var n1 := Label.new()
	n1.text = String(pk["name"])
	n1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n1.add_theme_font_override("font", font_b)
	n1.add_theme_font_size_override("font_size", 21)
	n1.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45) if tier != "대가" else Color(1.0, 0.62, 0.55))
	cv.add_child(n1)
	var have: int = Game.perk(id)
	var n2 := Label.new()
	n2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n2.add_theme_font_size_override("font_size", 15)
	n2.add_theme_color_override("font_color", C_TEXT)
	cv.add_child(n2)
	var n3 := Label.new()
	n3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n3.add_theme_font_size_override("font_size", 13)
	n3.add_theme_color_override("font_color", C_DIM)
	if pk.has("vals"):
		n2.text = String(pk["desc"])
		var nv := Label.new()
		nv.text = Game.perk_line(id, have + 1)
		nv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nv.add_theme_font_override("font", font_b)
		nv.add_theme_font_size_override("font_size", 24)
		nv.add_theme_color_override("font_color", cc.lightened(0.15))
		cv.add_child(nv)
		n3.text = ("%d단계 → %d단계  (지금 %s)" % [have, have + 1, Game.perk_line(id, have)] if have > 0 else "1단계 · 최대 %d단계" % Game.perk_max(id))
	else:
		n2.text = String(pk["desc"])
		var mx := Game.perk_max(id)
		n3.text = "한 판에 한 번" if mx == 1 else "이번 판 %d / %d번" % [have, mx]
	n3.text += ("     [%d]" % (i + 1) if pc_mode else "")
	cv.add_child(n3)
	return b

func _perk_unlock(btns: Array) -> void:
	for b in btns:
		if is_instance_valid(b):
			(b as Button).disabled = false
			(b as Button).modulate = Color(1, 1, 1, 1)

func _take_perk(id: String) -> void:
	Game.take_perk(id)
	main.sfx.play("perk")
	var pk: Dictionary = Game.PERKS[id]
	var dtxt := (String(pk["desc"]) + " " + Game.perk_line(id, Game.perk(id))) if pk.has("vals") else String(pk["desc"]).replace("\n", " ")
	add_log("능력 획득: [%s] %s (%s)" % [String(pk["cat"]), String(pk["name"]), dtxt], Color(1.0, 0.88, 0.45))
	close_modal()

func _reroll_perk() -> void:
	if int(Game.raid.get("reroll", 0)) <= 0:
		return
	Game.raid["reroll"] = int(Game.raid["reroll"]) - 1
	Game.roll_offer()
	show_perk_choice(0.25)

# ───────── 메인 능력 (은신처에서 포인트로 올린다) ─────────
func show_skills() -> void:
	var pv := _panel("능력  ·  메인 레벨 %d" % Game.level(), 640)
	var vb: VBoxContainer = pv[1]
	var can: bool = not Game.in_raid()
	var info := Label.new()
	info.text = "남은 포인트 %d      (뒤 단계일수록 포인트가 더 들고, 그만큼 크게 오릅니다)" % Game.skill_points() if can else "능력은 은신처에서만 바꿀 수 있습니다."
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	vb.add_child(info)
	var eb := Label.new()
	eb.text = "다음 레벨까지  %d / %d" % [int(Game.p["exp"]), int(Game.exp_need())]
	eb.add_theme_font_size_override("font_size", 13)
	eb.add_theme_color_override("font_color", C_DIM)
	vb.add_child(eb)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)
	for id: String in Game.SKILL_ORDER:
		var sk: Dictionary = Game.SKILLS[id]
		var rank: int = Game.skill(id)
		var mx := Game.skill_max(id)
		var cost := Game.skill_cost(id, rank)
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_theme_stylebox_override("panel", _box(Color(0.085, 0.082, 0.08), 8, Color(0.26, 0.25, 0.23), 8))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		pc.add_child(hb)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 0)
		hb.add_child(tv)
		var a := Label.new()
		a.text = "%s   %d / %d" % [String(sk["name"]), rank, mx]
		a.add_theme_font_override("font", font_b)
		a.add_theme_font_size_override("font_size", 16)
		a.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45) if rank > 0 else C_TEXT)
		tv.add_child(a)
		var d := Label.new()
		var now_t := Game.skill_text(id, rank) if (rank > 0 or sk.has("base")) else "없음"
		var nxt := ("%s  (포인트 %d)" % [Game.skill_text(id, rank + 1), cost]) if rank < mx else "다 올림"
		d.text = "%s\n지금 %s  →  다음 %s" % [String(sk["desc"]), now_t, nxt]
		d.add_theme_font_size_override("font_size", 13)
		d.add_theme_color_override("font_color", C_DIM)
		tv.add_child(d)
		var plus := _btn("+", _skill_up.bind(id), 0)
		plus.custom_minimum_size = Vector2(44, 40)
		plus.add_theme_font_size_override("font_size", 22)
		plus.disabled = not can or rank >= mx or Game.skill_points() < cost
		hb.add_child(plus)
		grid.add_child(pc)
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 10)
	vb.add_child(br)
	var rs := _btn("전부 되돌리기 (무료)", _skill_reset, 220)
	rs.disabled = not can
	br.add_child(rs)
	var cl := _btn("닫기", close_modal, 0)
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br.add_child(cl)
	_open_modal(pv[0], "skills")

func _skill_up(id: String) -> void:
	if Game.skill_up(id):
		main.sfx.play("perk")
	show_skills()

func _skill_reset() -> void:
	Game.skill_reset()
	show_skills()

func show_shop() -> void:
	if Art.tex("ui/inv_roll") != null:
		_shop_b_village()
		return
	var pv := _panel("잡화점", 560)
	var vb: VBoxContainer = pv[1]
	var l := Label.new()
	l.text = "어서 오세요! 물약은 연금술사에게 재료를 가져가 만드세요.\n맨몸이면 초심자 장비라도 걸치고 가세요.\n가져온 장비는 제가 사 드립니다."
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(500, 0)
	vb.add_child(l)
	var info := Label.new()
	info.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	vb.add_child(info)
	var upd := func() -> void:
		info.text = "금화 %d   ·   물약 %s" % [Game.gold(), "하급 %d · 중급 %d" % [Game.potions("lo"), Game.potions("hi")]]
	upd.call()
	vb.add_child(_btn("초심자의 허리 주머니 구매  (%d 골드 · 가방 +2칸)" % Game.BAG_PRICE, _shop_bag.bind(upd)))
	# (12-02) 초심자 장비: 수치 고정, 되팔면 1골드
	var sg := GridContainer.new()
	sg.columns = 2
	sg.add_theme_constant_override("h_separation", 8)
	sg.add_theme_constant_override("v_separation", 8)
	vb.add_child(sg)
	for sb: String in ItemDB.STARTER_ORDER:
		var st: Dictionary = ItemDB.STARTER[sb]
		var sbtn := _btn("%s  (%d 골드)" % [String(st["name"]).replace("초심자의 ", "초심자 "), int(st["price"])], _shop_starter.bind(sb, upd), 0)
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.tooltip_text = "%s\n%s" % [String(st["name"]), ItemDB.stat_text(ItemDB.make_starter(sb, 0))]
		var stex := Art.tex("icons/%s_0" % String(st["slot"]))
		if stex:
			_set_icon(sbtn, stex)
		sg.add_child(sbtn)
	vb.add_child(_btn("가방 열고 장비 팔기", _shop_sell_open))
	vb.add_child(_btn("나가기", _shop_close))
	_with_portrait(pv, "잡화점")
	_open_modal(pv[0])


func _shop_starter(base: String, upd: Callable) -> void:
	if Game.buy_starter(base):
		add_log("%s을(를) 샀습니다. 가방(B)에서 장착하세요." % String(ItemDB.STARTER[base]["name"]), C_BLUE)
	else:
		add_log("골드가 부족하거나 가방에 자리가 없습니다.", Color(1, 0.6, 0.5))
	upd.call()

func _shop_bag(upd: Callable) -> void:
	if Game.buy_bag():
		add_log("초심자의 허리 주머니를 샀습니다. 가방에서 장착하세요.", C_BLUE)
	else:
		add_log("골드가 부족하거나 가방이 가득 찼습니다.", Color(1, 0.6, 0.5))
	upd.call()

## 미궁 속 떠돌이 상인 (「?」 방): 가방 금화로 사고, 가방 물건을 판다 (판 돈도 가방 금화로 — 12-04)
func show_deep_shop(sz: SpecialZone) -> void:
	if Art.tex("ui/inv_roll") != null:
		_shop_b_deep(sz)
		return
	var pv := _panel("떠돌이 상인", 600)
	var vb: VBoxContainer = pv[1]
	vb.add_theme_constant_override("separation", 8)   # 물건이 많아 촘촘하게 (한 화면에 다 들어오게)
	var l := Label.new()
	l.text = "이런 깊은 데서 손님을 다 보네. 주운 물건이 있으면 내가 사 주지.\n값은 금화로 쳐 주네. 가방에 넣어 가게나."
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(540, 0)
	vb.add_child(l)
	var info := Label.new()
	info.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	info.text = "가방 금화 %d   ·   물약 %s   ·   가방 %d/%d칸" % [Game.gold(), "하급 %d · 중급 %d" % [Game.potions("lo"), Game.potions("hi")], Game.cells_used("bag"), Game.cells_total("bag")]   # 랜턴 시간은 보이지 않게 (12-02 23:17)
	vb.add_child(info)
	for i in sz.stock.size():
		var s: Dictionary = sz.stock[i]
		var left := int(s["left"])
		var txt := "%s   (%d 골드)" % [String(s["name"]), int(s["price"])]
		if String(s["id"]) == "item":
			txt = "%s   %s   (%d 골드)" % [String(s["name"]), ItemDB.stat_text(s["item"]), int(s["price"])]
		elif left > 0:
			txt += "   · %d개 남음" % left
		var b := _btn(txt if left > 0 else "%s   (다 팔림)" % String(s["name"]), _deep_buy.bind(sz, i))
		b.custom_minimum_size = Vector2(0, 42)
		b.disabled = left <= 0
		if String(s["id"]) == "item":
			b.add_theme_color_override("font_color", ItemDB.color(s["item"]))
			_set_icon(b, Art.tex("icons/" + ItemDB.icon(s["item"])), 28)
		elif String(s["id"]) == "potion":
			_set_icon(b, Art.tex("icons/potion_red"), 28)
		elif String(s["id"]) == "oil":
			_set_icon(b, Art.tex("icons/lantern"), 28)
		vb.add_child(b)
	var sb := _btn("가방 물건 팔기  (판 돈은 죽어도 남음)", _shop_sell_open)
	sb.custom_minimum_size = Vector2(0, 42)
	sb.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	vb.add_child(sb)
	var xb := _btn("나가기", close_modal)
	xb.custom_minimum_size = Vector2(0, 42)
	vb.add_child(xb)
	_with_portrait(pv, "상인")
	_open_modal(pv[0], "deepshop")

func _deep_buy(sz: SpecialZone, i: int) -> void:
	var err := sz.buy(i)
	if err == "":
		main.sfx.play("buy")
		add_log("%s 구매" % String(sz.stock[i]["name"]).strip_edges(), Color(1.0, 0.85, 0.4))
	else:
		main.sfx.play("ui_deny")
		add_log(err, Color(1, 0.6, 0.5))
	show_deep_shop(sz)

## 창고지기: 창고·가방 넓히기
func show_keeper() -> void:
	var pv := _panel("창고지기", 560, true)
	var vb: VBoxContainer = pv[1]
	var l := Label.new()
	l.text = "자리가 모자라면 말하게. 값만 치르면 넓혀 주지.\n넓힌 자리는 쓰러져도 사라지지 않네."
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(500, 0)
	vb.add_child(l)
	var info := Label.new()
	info.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	info.text = "금화 %d   ·   창고 %d칸   ·   가방 %d칸" % [Game.gold(), Game.cells_total("stash"), Game.cells_total("bag")]
	vb.add_child(info)
	if int(Game.p.get("stash_up", 0)) < Game.STASH_UP_MAX:
		vb.add_child(_btn("창고 +2줄 (16칸)  (%d 골드)" % Game.stash_up_price(), _keeper_buy.bind(true)))
	if int(Game.p.get("bag_up", 0)) < Game.BAG_UP_MAX:
		vb.add_child(_btn("가방 +1줄 (5칸)  (%d 골드)" % Game.bag_up_price(), _keeper_buy.bind(false)))
	vb.add_child(_btn("창고 열기", _shop_sell))
	vb.add_child(_btn("나가기", close_modal))
	_with_portrait(pv, "창고지기")
	_open_modal(pv[0])

func _keeper_buy(stash: bool) -> void:
	var ok := Game.buy_stash_up() if stash else Game.buy_bag_up()
	if not ok:
		add_log("골드가 부족합니다.", Color(1, 0.6, 0.5))
	show_keeper()

## 상인: 창고·가방 + 아래쪽 일괄 판매 칸
func _shop_sell_open() -> void:
	close_modal()
	inv_mode = "sell"
	inv_stash = true
	inv_eq = false    # 팔기 창의 ✕는 창을 닫는다
	inv_bag = true
	sel_uid = -1
	_show_inv()

func _sell_all() -> void:
	var imp := 0
	for o: Dictionary in Game.sell_items:
		if _sell_needs_ask(o):
			imp += 1
	if imp > 0:
		_ask_box("모두 판매하시겠습니까?", Color(1.0, 0.85, 0.4),
			"고급·희귀·재료 %d개가 들어 있습니다. (+%d 골드)" % [imp, Game.sell_total()], "판매한다", _sell_all_do)
	else:
		_sell_all_do()

func _sell_all_do() -> void:
	_close_discard_box()
	var n := Game.sell_all()
	if n > 0:
		main.sfx.play("sell")
		add_log("판매 칸의 물건을 모두 팔았습니다. +%d 골드" % n, Color(1.0, 0.85, 0.4))
	sel_uid = -1
	_show_inv()

func _shop_sell() -> void:
	close_modal()
	show_inventory(true)

func _shop_close() -> void:
	Game.save()
	close_modal()

var inv_stash := false
var sel_src := "bag"

func _item_button(it: Dictionary, src: String, selected: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.text = "%s   %s" % [ItemDB.title(it), ItemDB.stat_text(it)]
	b.add_theme_color_override("font_color", ItemDB.color(it))
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(_select_item.bind(int(it["uid"]), src))
	_set_icon(b, Art.tex("icons/" + ItemDB.icon(it)), 36)
	if selected:
		b.add_theme_stylebox_override("normal", theme.get_stylebox("pressed", "Button"))
	return b

func _item_list(parent: Control, items: Array, src: String, empty_text: String, h := 300.0) -> Dictionary:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, h)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	sc.add_child(list)
	var sel := {}
	if items.is_empty():
		var em := Label.new()
		em.text = empty_text
		em.add_theme_color_override("font_color", C_DIM)
		em.add_theme_font_size_override("font_size", 16)
		list.add_child(em)
	for it: Dictionary in items:
		var on := int(it["uid"]) == sel_uid and sel_src == src
		if on:
			sel = it
		list.add_child(_item_button(it, src, on))
	return sel

# ───────── 가방 · 캐릭터 정보 창 (칸 격자 + 장비 칸) ─────────
const SLOT_PX := 62.0
const CAT_NAMES := {"ring": "반지", "rune": "룬", "weapon": "룬", "shield": "룬", "armor": "방어구", "helm": "방어구", "gloves": "방어구", "boots": "방어구", "bag": "가방"}
const CAT_ORDER := ["무기", "방어구", "가방"]
const C_WIN := Color(0.115, 0.11, 0.105, 0.97)
const C_SLOT := Color(0.19, 0.18, 0.17)
const C_SLOT_EMPTY := Color(0.15, 0.145, 0.14)
var _inv_preview: ModelActor

func _box(bg: Color, radius := 12, border := Color(0, 0, 0, 0), pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	if border.a > 0.0:
		s.set_border_width_all(1)
		s.border_color = border
	return s

## 물건 한 칸. it가 비어 있으면 빈 칸(empty_text는 칸 이름)
func _slot(it: Dictionary, src: String, empty_text := "", px := SLOT_PX, sz := Vector2.ZERO, drop := {}) -> Button:
	var b := ItemTipButton.new()
	b.focus_mode = Control.FOCUS_NONE
	if sz == Vector2.ZERO:
		b.custom_minimum_size = Vector2(px, px)
	else:
		b.size = sz
		px = sz.x
	b.clip_contents = true
	var has := not it.is_empty()
	var on := has and int(it["uid"]) == sel_uid and sel_src == src
	var edge := Color(0.3, 0.29, 0.27)
	if has:
		edge = ItemDB.color(it).darkened(0.25) if int(it.get("rarity", 0)) > 0 else Color(0.4, 0.38, 0.35)
		if ItemDB.is_soul(it):
			edge = ItemDB.SOUL_COLOR   # 혼은 푸른 테두리 (등급 색과 구분)
	if on:
		edge = Color(1.0, 0.92, 0.7)
	var sb := _box(C_SLOT if has else C_SLOT_EMPTY, 9 if drop.get("kind", "") != "grid" else 0, edge, 0)   # 격자 안 물건은 직각
	for stn: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(stn, sb)
	if has:
		var tex := Art.tex("icons/" + ItemDB.icon(it))
		if tex:
			var ic := TextureRect.new()
			ic.texture = tex
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if sz == Vector2.ZERO:
				ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
			else:
				# 칸 격자 안: 돌린 만큼 그림도 돌려서 보여 준다
				var bs := ItemDB.base_size(it)
				ic.size = Vector2(bs.x * CELL - _icon_pad(it), bs.y * CELL - _icon_pad(it))
				ic.position = (sz - ic.size) * 0.5
				ic.pivot_offset = ic.size * 0.5
				ic.rotation = float(int(it.get("rot", 0))) * PI * 0.5
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.material = Art.soul_mat(it)
			b.add_child(ic)
		else:
			b.text = String(it["name"]).substr(0, 4)
			b.add_theme_font_size_override("font_size", 12)
			b.add_theme_color_override("font_color", ItemDB.color(it))
		# 오른쪽 위 표시: 착용(E)
		var tag := "E" if src == "equip" else ""
		if tag != "":
			var tg := Label.new()
			tg.text = tag
			tg.add_theme_font_override("font", font_b)
			tg.add_theme_font_size_override("font_size", 11)
			tg.add_theme_color_override("font_color", Color(0.1, 0.08, 0.05))
			tg.add_theme_stylebox_override("normal", _box(Color(0.93, 0.6, 0.25) if tag == "E" else Color(0.55, 0.82, 1.0), 4, Color(0, 0, 0, 0), 0))
			tg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tg.size = Vector2(16, 16)
			tg.position = Vector2(px - 19, 3)
			tg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(tg)
		# 겹친 재료 개수 (오른쪽 아래)
		if ItemDB.stack_max(it) > 1:
			var cn := Label.new()
			cn.text = "%d" % ItemDB.count(it)
			cn.add_theme_font_override("font", font_b)
			cn.add_theme_font_size_override("font_size", 13)
			cn.add_theme_color_override("font_color", Color(1, 1, 1))
			cn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
			cn.add_theme_constant_override("outline_size", 4)
			cn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			var bh := sz.y if sz != Vector2.ZERO else px
			cn.size = Vector2(px - 6.0, 18)
			cn.position = Vector2(0, bh - 20.0)
			cn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(cn)
		# 지금 낀 것보다 좋으면 초록 화살표
		if src != "equip" and src != "rune" and _is_upgrade(it):
			var up := Label.new()
			up.text = "▲"
			up.add_theme_font_size_override("font_size", 12)
			up.add_theme_color_override("font_color", Color(0.45, 0.95, 0.5))
			up.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
			up.add_theme_constant_override("outline_size", 4)
			up.position = Vector2(4, (sz.y if sz != Vector2.ZERO else px) - 20.0)
			up.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(up)
		b.tooltip_text = _item_tip(it, src)   # 비교창이 못 뜰 때 쓰는 글 (평소엔 ItemTipButton 비교창)
		b.tip_it = it
		b.tip_src = src
		b.tip_hint = _key_hint(it, src) if pc_mode else ""
		b.pressed.connect(_select_item.bind(int(it["uid"]), src))
		b.gui_input.connect(_slot_input.bind(int(it["uid"]), src))
		b.set_drag_forwarding(_drag_get.bind(b, it, src), _drag_can, _drag_drop.bind(drop))
	else:
		if not drop.is_empty():
			b.set_drag_forwarding(Callable(), _drag_can, _drag_drop.bind(drop))
		b.disabled = true
		b.text = empty_text
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_disabled_color", Color(0.42, 0.4, 0.37))
	return b

## 룬 조합식 목록 (이슈 #19): 룬 판 왼쪽에 반투명으로 작게, 룬 그림으로 보여 준다 (안쪽 스크롤)
## 그림 테두리 색 = 등급. 판에 이미 낀 룬은 밝게, 모자란 룬은 흐리게. 켜진 조합식 → 가까운 조합식 순서로 위에 온다
## big = 조합표(크게 보기): 룬 그림을 키우고 보너스를 글로도 적는다
func _recipe_list(big := false) -> Control:
	var runes: Array = Game._list("rune")
	var have := ItemDB.rune_counts(runes)
	var on := Game.rune_recipe()
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(Color(0.1, 0.09, 0.13, 0.55), 6, Color(0.36, 0.3, 0.48, 0.5), 6) if not big else StyleBoxEmpty.new())
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	pc.add_child(v)
	var hd := Label.new()
	hd.text = "조합식 · 판을 딱 채우면 보너스"
	hd.add_theme_font_size_override("font_size", 11)
	hd.add_theme_color_override("font_color", Color(0.8, 0.74, 0.95, 0.75))
	v.add_child(hd)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(214, 104) if not big else Vector2(434, 456)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(lv)
	# 가까운 순서로 줄 세우기 (모자란 룬 수 + 빼야 할 룬 수 × 2)
	var order: Array = []
	for r0: Dictionary in ItemDB.RECIPES:
		var g0: Array = ItemDB.recipe_gap(r0, runes)
		var n0 := int(g0[1]) * 2
		for mk: String in (g0[0] as Dictionary):
			n0 += int(g0[0][mk])
		# (12-02 팀장님) 가방 + 판의 룬으로 바로 맞출 수 있는 조합식은 맨 위로 (켜진 것 바로 다음)
		var can0 := Game.recipe_can(r0)
		if can0:
			n0 = -1
		if not on.is_empty() and String(on["id"]) == String(r0["id"]):
			n0 = -2
		order.append([n0, r0, g0, can0])
	order.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	var cols := [Color(0.72, 0.72, 0.69), Color(0.42, 0.86, 0.5), Color(0.45, 0.68, 1.0)]
	for idx in order.size():
		var r: Dictionary = order[idx][1]
		var g: Array = order[idx][2]
		var is_on := not on.is_empty() and String(on["id"]) == String(r["id"])
		var can_fit: bool = order[idx][3]
		var is_near := can_fit or (on.is_empty() and not runes.is_empty() and idx == 0)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 1)
		box.mouse_filter = Control.MOUSE_FILTER_STOP
		var nm := Label.new()
		nm.text = ("▶ %s  켜짐" if is_on else "%s") % String(r["name"])
		nm.add_theme_font_size_override("font_size", 12)
		if is_on:
			nm.add_theme_font_override("font", font_b)
		nm.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4) if is_on else (Color(0.86, 0.83, 0.92) if is_near else Color(0.66, 0.63, 0.72)))
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if can_fit:
			# 「맞추기」: 누르면 필요한 룬을 판에 자동으로 끼우고, 판의 다른 룬은 가방으로 내린다
			var nrow := HBoxContainer.new()
			nrow.add_theme_constant_override("separation", 6)
			nrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if big:
				nrow.alignment = BoxContainer.ALIGNMENT_CENTER   # 조합표: 이름 + 「맞추기」를 가운데로
			else:
				nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nrow.add_child(nm)
			var fb := Button.new()
			fb.text = "맞추기"
			fb.focus_mode = Control.FOCUS_NONE
			fb.add_theme_font_size_override("font_size", 11)
			fb.custom_minimum_size = Vector2(52, 22)
			fb.tooltip_text = "가방과 룬 판의 룬으로 이 조합식을 자동으로 맞춥니다.\n판에 있던 다른 룬은 가방으로 내려갑니다."
			fb.pressed.connect(_fit_recipe.bind(String(r["id"])))
			nrow.add_child(fb)
			box.add_child(nrow)
		else:
			box.add_child(nm)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if big:
			row.alignment = BoxContainer.ALIGNMENT_CENTER   # 조합표: 룬 줄을 가운데로
			if not can_fit:
				nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(row)
		for gr in [2, 1, 0]:
			for b: String in ItemDB.RUNE_ORDER:
				var k := "%s:%d" % [b, gr]
				var need_n := int((r["need"] as Dictionary).get(k, 0))
				var lit := mini(need_n, int(have.get(k, 0)))
				for i in need_n:
					var got := i < lit
					var cell := PanelContainer.new()
					var c: Color = cols[gr]
					cell.add_theme_stylebox_override("panel", _box(Color(c.r * 0.22, c.g * 0.22, c.b * 0.22, 0.9), 4, Color(c.r, c.g, c.b, 0.95 if got else 0.5), 1))
					cell.custom_minimum_size = Vector2(23, 23) if not big else Vector2(34, 34)
					cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
					var ic := TextureRect.new()
					ic.texture = Art.tex("icons/%s_%d" % [String(ItemDB.RUNES[b]["icon"]), gr])
					ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					ic.custom_minimum_size = Vector2(21, 21) if not big else Vector2(32, 32)
					ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
					cell.add_child(ic)
					cell.modulate.a = 1.0 if (got or is_on) else 0.42
					row.add_child(cell)
		box.modulate.a = 1.0 if (is_on or is_near) else 0.72
		var tip := "「%s」\n%s" % [String(r["name"]), ItemDB.recipe_bonus_text(r, "\n")]
		var need_t: Array[String] = []
		for nk: String in (r["need"] as Dictionary):
			need_t.append("%s %d개" % [ItemDB.rune_key_text(nk), int(r["need"][nk])])
		tip += "\n\n구성: " + ", ".join(need_t)
		if not is_on and not runes.is_empty():
			var ms: Array[String] = []
			for mk2: String in (g[0] as Dictionary):
				ms.append("%s %d개" % [ItemDB.rune_key_text(mk2), int(g[0][mk2])])
			if not ms.is_empty():
				tip += "\n모자란 룬: " + ", ".join(ms)
			if int(g[1]) > 0:
				tip += "\n빼야 할 룬: %d개" % int(g[1])
		box.tooltip_text = tip
		if big:
			nm.add_theme_font_size_override("font_size", 15)
			var bl := Label.new()
			bl.text = ItemDB.recipe_bonus_text(r)
			bl.add_theme_font_size_override("font_size", 13)
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # 보너스가 길어도 가죽 판 밖으로 밀어내지 않게
			bl.add_theme_color_override("font_color", Color(0.82, 0.76, 0.98) if is_on else Color(0.74, 0.68, 0.6))
			bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(bl)
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(0, 6)
			box.add_child(gap)
		lv.add_child(box)
	var lg := Label.new()
	lg.text = "테두리 색 = 등급 · 밝은 룬 = 낀 것 · 올리면 보너스"
	lg.add_theme_font_size_override("font_size", 10)
	lg.add_theme_color_override("font_color", Color(0.54, 0.52, 0.6, 0.8))
	v.add_child(lg)
	return pc

func _fit_recipe(id: String) -> void:
	for r: Dictionary in ItemDB.RECIPES:
		if String(r["id"]) == id:
			if Game.recipe_apply(r):
				main.sfx.play("rune_set")
			sel_uid = -1
			_show_inv()
			return

func _cat_header(parent: Control, text: String, right := "") -> void:
	var hb := HBoxContainer.new()
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", _box(Color(0.2, 0.19, 0.18), 7, Color(0, 0, 0, 0), 6))
	var row := HBoxContainer.new()
	pc.add_child(row)
	var l := Label.new()
	l.text = "  " + text
	l.add_theme_font_override("font", font_b)
	l.add_theme_font_size_override("font_size", 15)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	if right != "":
		var r := Label.new()
		r.text = right + "  "
		r.add_theme_font_size_override("font_size", 13)
		r.add_theme_color_override("font_color", C_DIM)
		row.add_child(r)
	hb.add_child(pc)
	parent.add_child(hb)

const CELL := 54.0
const GRIDS := ["bag", "stash", "loot", "sell", "rune"]
var inv_mode := "char"      # char: 캐릭터+가방 / stash: 창고+가방 / loot: 상자+가방

## 칸 격자 한 판: 빈 칸을 누르면 고른 물건이 그 자리로 옮겨진다
func _grid_view(title: String, src: String, max_h: float, extra_btn := "", extra_fn := Callable()) -> PanelContainer:
	var dims: Vector2i = Game._dims(src)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(Color(0.085, 0.082, 0.08), 12, Color(0.26, 0.25, 0.23), 12))
	var compact := src == "sell"   # 일괄 판매 칸: 이름·단추를 왼쪽에 두고 납작하게
	var vb: BoxContainer = HBoxContainer.new() if compact else VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12 if compact else 8)
	pc.add_child(vb)
	var top: BoxContainer = VBoxContainer.new() if compact else HBoxContainer.new()
	top.add_theme_constant_override("separation", 4 if compact else 8)
	if compact:
		top.custom_minimum_size = Vector2(132, 0)
		top.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(top)
	var tl := Label.new()
	tl.text = title
	tl.add_theme_font_override("font", font_b)
	tl.add_theme_font_size_override("font_size", 18)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tl)
	if extra_btn != "":
		var eb := _btn(extra_btn, extra_fn, 0)
		eb.custom_minimum_size = Vector2(0, 30)
		eb.add_theme_font_size_override("font_size", 14)
		top.add_child(eb)
	if compact:
		var hint := Label.new()
		hint.text = "팔 물건을 여기에 올리세요"
		hint.add_theme_font_size_override("font_size", 12)
		hint.add_theme_color_override("font_color", C_DIM)
		top.add_child(hint)
		var tot: int = Game.sell_total()
		var sbtn := _btn("모두 판매  +%d" % tot, _sell_all, 0)
		sbtn.custom_minimum_size = Vector2(0, 40)
		sbtn.add_theme_font_size_override("font_size", 15)
		sbtn.disabled = tot <= 0
		top.add_child(sbtn)
	var used: int = Game.cells_used(src)
	var cnt := Label.new()
	cnt.text = "%d / %d칸" % [used, Game.cells_total(src)]
	cnt.add_theme_font_override("font", font_b)
	cnt.add_theme_font_size_override("font_size", 15)
	cnt.add_theme_color_override("font_color", Color(1.0, 0.6, 0.4) if used >= Game.cells_total(src) else Color(0.85, 0.83, 0.78))
	cnt.add_theme_stylebox_override("normal", _box(Color(0.2, 0.19, 0.18), 12, Color(0, 0, 0, 0), 5))
	if not compact:
		top.add_child(cnt)
	if src == "bag":
		vb.add_child(_bag_frame(dims))
		return pc
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(dims.x * CELL + 12.0, minf(max_h, dims.y * CELL + 4.0))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	sc.add_child(_grid_canvas(src))
	return pc

# ───────── 가방 창 = 가방 그림 (12-02) ─────────
## 그림은 2배 크기(칸 108). gx·gy: 칸판 왼쪽 위, h: 2줄일 때 그림 높이
## band: 줄이 늘 때 되풀이하는 띠(한 줄 높이 108)의 시작 — 한 줄을 늘이면 세로 줄무늬가 생겨서 진짜 그림 띠를 반복한다
const BAG_BAND := 108
const BAG_FRAMES := {
	"none": {"tex": "ui/bag_none", "h": 372, "gx": 80, "gy": 78, "band": 90},
	"bag_pouch": {"tex": "ui/bag_pouch", "h": 442, "gx": 80, "gy": 158, "band": 170},
	"bag_satchel": {"tex": "ui/bag_satchel", "h": 472, "gx": 80, "gy": 138, "band": 150},
	"bag_raider": {"tex": "ui/bag_raider", "h": 512, "gx": 80, "gy": 178, "band": 190},
}
const BAG_FRAME_W := 350.0     # 그림 폭 (칸판 270 + 양옆 가죽)
const BAG_FRAME_MAX_H := 420.0 # 이보다 높아지면 안쪽 칸만 스크롤
var _bag_sc: ScrollContainer = null
var _bag_scroll := 0           # 다시 그려도 스크롤 자리를 잃지 않게

## (12-02 16:15 팀장님) 가방 그림 통일: 낀 가방에 따라 겉 그림이 바뀌지 않는다. 틀 크기도 고정
## — 줄이 적으면 아래를 비워 두고, 5줄을 넘으면 안쪽 칸만 스크롤. 그림 ui/inv_bag (708×964, 내용물에 맞춘 날씬한 가방, 절반 크기로 그림 · 12-02 17:30 갈색 가죽·놋쇠, 박음질 줄임, 보석은 보랏빛)
const BAG_U_SIZE := Vector2(354.0, 482.0)
const BAG_U_IN := Rect2(32.5, 123.5, 284.0, 273.5)   # 그림 속 어두운 안쪽
const BAG_U_ROWS := 5
func _bag_frame(dims: Vector2i) -> Control:
	var utex := Art.tex("ui/inv_bag")
	if utex == null:
		return _bag_frame_old(dims)
	var rows := dims.y
	var view := mini(rows, BAG_U_ROWS)
	var box := Control.new()
	box.custom_minimum_size = BAG_U_SIZE
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_tex_rect("ui/inv_bag", BAG_U_SIZE))
	var sc := ScrollContainer.new()
	sc.position = Vector2(BAG_U_IN.position.x + (BAG_U_IN.size.x - dims.x * CELL) * 0.5, BAG_U_IN.position.y + (BAG_U_IN.size.y - BAG_U_ROWS * CELL) * 0.5)
	sc.size = Vector2(dims.x * CELL + 6.0, view * CELL)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if view < rows else ScrollContainer.SCROLL_MODE_DISABLED
	var vs := sc.get_v_scroll_bar()
	vs.custom_minimum_size = Vector2(5, 0)
	vs.custom_step = CELL   # 휠 한 칸 = 한 줄
	vs.add_theme_stylebox_override("scroll", _box(Color(0.12, 0.11, 0.1, 0.6), 3, Color(0, 0, 0, 0), 0))
	for gk: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		vs.add_theme_stylebox_override(gk, _box(Color(0.74, 0.68, 0.58) if gk == "grabber" else Color(0.9, 0.84, 0.72), 3, Color(0, 0, 0, 0), 0))
	box.add_child(sc)
	sc.add_child(_grid_canvas("bag"))
	_bag_sc = sc
	if view < rows:
		var more := Label.new()
		more.add_theme_font_override("font", font_b)
		more.add_theme_font_size_override("font_size", 13)
		more.add_theme_color_override("font_color", Color(0.92, 0.89, 0.82))
		more.add_theme_stylebox_override("normal", _box(Color(0.08, 0.075, 0.07, 0.92), 11, Color(0.45, 0.42, 0.37), 0))
		more.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(more)
		var upd := func(v: float) -> void:
			_bag_scroll = int(v)
			var left := rows - view - int(roundf(v / CELL))
			more.visible = left > 0
			more.text = "   ▼ %d줄 더   " % left
			more.reset_size()
			more.position = Vector2(sc.position.x + (dims.x * CELL - more.size.x) * 0.5, sc.position.y + view * CELL - more.size.y - 4.0)
		# 다시 그려도 보던 줄 그대로: 기억한 자리를 먼저 읽고(아래 upd 가 0으로 덮기 전에), 칸판이 자리 잡은 다음 되돌린다 (창고와 같은 방식)
		var keep := clampi(_bag_scroll, 0, int((rows - view) * CELL))
		vs.value_changed.connect(upd)
		upd.call(float(keep))
		(func() -> void:
			if is_instance_valid(sc):
				sc.scroll_vertical = keep
				upd.call(float(keep))).call_deferred()
		# 휠 한 칸 = 정확히 한 줄 (기본 휠은 보이는 높이의 1/8씩이라 줄에 안 맞는다)
		sc.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
				var bi := (ev as InputEventMouseButton).button_index
				if bi == MOUSE_BUTTON_WHEEL_DOWN or bi == MOUSE_BUTTON_WHEEL_UP:
					sc.scroll_vertical = clampi(int(roundf(sc.scroll_vertical / CELL)) + (1 if bi == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, rows - view) * int(CELL)
					sc.accept_event())
	else:
		_bag_scroll = 0
	return box

## (옛) 낀 가방마다 다른 그림 — 통일 그림이 없을 때만 쓴다
func _bag_frame_old(dims: Vector2i) -> Control:
	var key := String(Game._bag_item().get("base", "none"))
	var fd: Dictionary = BAG_FRAMES.get(key, BAG_FRAMES["none"])
	var rows := dims.y
	var fh := func(v: int) -> float: return (float(fd["h"]) + float(v - 2) * CELL * 2.0) * 0.5
	var view := rows
	while view > 3 and float(fh.call(view)) > BAG_FRAME_MAX_H:
		view -= 1
	var box := Control.new()
	box.custom_minimum_size = Vector2(BAG_FRAME_W, fh.call(view))
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tex := Art.tex(String(fd["tex"]))
	if tex:
		var np := NinePatchRect.new()
		np.texture = tex
		np.patch_margin_top = int(fd["band"])
		np.patch_margin_bottom = int(fd["h"]) - int(fd["band"]) - BAG_BAND
		np.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE
		np.size = Vector2(BAG_FRAME_W * 2.0, float(fd["h"]) + float(view - 2) * CELL * 2.0)
		np.scale = Vector2(0.5, 0.5)
		np.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(np)
	var sc := ScrollContainer.new()
	sc.position = Vector2(float(fd["gx"]) * 0.5, float(fd["gy"]) * 0.5)
	sc.size = Vector2(dims.x * CELL + 6.0, view * CELL)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if view < rows else ScrollContainer.SCROLL_MODE_DISABLED
	var vs := sc.get_v_scroll_bar()
	vs.custom_minimum_size = Vector2(5, 0)
	vs.custom_step = CELL   # 휠 한 칸 = 한 줄
	vs.add_theme_stylebox_override("scroll", _box(Color(0.12, 0.11, 0.1, 0.6), 3, Color(0, 0, 0, 0), 0))
	vs.add_theme_stylebox_override("grabber", _box(Color(0.74, 0.68, 0.58), 3, Color(0, 0, 0, 0), 0))
	vs.add_theme_stylebox_override("grabber_highlight", _box(Color(0.9, 0.84, 0.72), 3, Color(0, 0, 0, 0), 0))
	vs.add_theme_stylebox_override("grabber_pressed", _box(Color(0.9, 0.84, 0.72), 3, Color(0, 0, 0, 0), 0))
	box.add_child(sc)
	sc.add_child(_grid_canvas("bag"))
	_bag_sc = sc
	if view < rows:
		# 아래에 가려진 줄 안내 「▼ ○줄 더」
		var more := Label.new()
		more.add_theme_font_override("font", font_b)
		more.add_theme_font_size_override("font_size", 13)
		more.add_theme_color_override("font_color", Color(0.92, 0.89, 0.82))
		more.add_theme_stylebox_override("normal", _box(Color(0.08, 0.075, 0.07, 0.92), 11, Color(0.45, 0.42, 0.37), 0))
		more.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(more)
		var upd := func(v: float) -> void:
			_bag_scroll = int(v)
			var left := rows - view - int(roundf(v / CELL))
			more.visible = left > 0
			more.text = "   ▼ %d줄 더   " % left
			more.reset_size()
			more.position = Vector2(sc.position.x + (dims.x * CELL - more.size.x) * 0.5, sc.position.y + view * CELL - more.size.y - 4.0)
		# 다시 그려도 보던 줄 그대로: 기억한 자리를 먼저 읽고(아래 upd 가 0으로 덮기 전에), 칸판이 자리 잡은 다음 되돌린다 (창고와 같은 방식)
		var keep := clampi(_bag_scroll, 0, int((rows - view) * CELL))
		vs.value_changed.connect(upd)
		upd.call(float(keep))
		(func() -> void:
			if is_instance_valid(sc):
				sc.scroll_vertical = keep
				upd.call(float(keep))).call_deferred()
		# 휠 한 칸 = 정확히 한 줄 (기본 휠은 보이는 높이의 1/8씩이라 줄에 안 맞는다)
		sc.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
				var bi := (ev as InputEventMouseButton).button_index
				if bi == MOUSE_BUTTON_WHEEL_DOWN or bi == MOUSE_BUTTON_WHEEL_UP:
					sc.scroll_vertical = clampi(int(roundf(sc.scroll_vertical / CELL)) + (1 if bi == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, rows - view) * int(CELL)
					sc.accept_event())
	else:
		_bag_scroll = 0
	return box

## 물건을 끌고 가방 위·아래 끝에 가면 저절로 넘어간다
func _bag_drag_scroll(delta: float) -> void:
	if not is_instance_valid(_bag_sc) or not _bag_sc.is_visible_in_tree() or not get_viewport().gui_is_dragging():
		return
	var m := _bag_sc.get_local_mouse_position()
	if m.x < -10.0 or m.x > _bag_sc.size.x + 10.0:
		return
	if m.y < 26.0 and m.y > -40.0:
		_bag_sc.scroll_vertical -= int(420.0 * delta)
	elif m.y > _bag_sc.size.y - 26.0 and m.y < _bag_sc.size.y + 40.0:
		_bag_sc.scroll_vertical += int(420.0 * delta)

## 칸판 그림: 빈 칸(누르기·놓기) + 물건
## 격자 안 그림 둘레 여백 합 (양쪽). 룬은 그림 자체에 빈 둘레가 있어 덜 뺀다 (12-02 팀장님: 룬 안쪽 여백이 커 보임)
func _icon_pad(it: Dictionary) -> float:
	var src: Dictionary = ItemDB.soul_of(it) if ItemDB.is_soul(it) else it
	return 8.0 if ItemDB.is_rune(src) else 16.0

## 격자 칸 상자: 모서리 직각, 오른쪽·아래에만 1px 선 → 옆 칸과 선이 겹치지 않고 십자로 만난다
func _grid_cell_box(bg: Color, line: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = line
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	return sb

func _grid_canvas(src: String) -> Control:
	var items: Array = Game._list(src)
	var dims: Vector2i = Game._dims(src)
	var canvas := Control.new()
	canvas.custom_minimum_size = Vector2(dims.x * CELL, dims.y * CELL)
	# (12-02 팀장님) 칸 사이 여백·둥근 모서리 없이 1px 선이 십자로 만나는 격자
	var line := Color(0.3, 0.285, 0.26) if src != "rune" else Color(0.36, 0.3, 0.48)
	var cell_sb: StyleBox = _grid_cell_box(C_SLOT_EMPTY if src != "rune" else Color(0.13, 0.115, 0.17), line)
	var cell_hv: StyleBox = _grid_cell_box(Color(0.22, 0.21, 0.19), line)
	var blocked: int = Game._blocked(dims) if (src == "bag" or src == "stash") else 0   # 가방: 마지막 줄 오른쪽 끝의 막힌 칸은 그리지 않는다
	for y in dims.y:
		for x in dims.x:
			if blocked > 0 and y == dims.y - 1 and x >= dims.x - blocked:
				if src == "stash":
					canvas.add_child(_stash_lock_cell(x, y, x == dims.x - blocked))
				continue
			var cb := Button.new()
			cb.focus_mode = Control.FOCUS_NONE
			cb.position = Vector2(x * CELL, y * CELL)
			cb.size = Vector2(CELL, CELL)
			cb.add_theme_stylebox_override("normal", cell_sb)
			cb.add_theme_stylebox_override("hover", cell_hv)
			cb.add_theme_stylebox_override("pressed", cell_hv)
			cb.pressed.connect(_cell_click.bind(src, x, y))
			cb.set_drag_forwarding(Callable(), _drag_can, _drag_drop.bind({"kind": "grid", "src": src, "gx": x, "gy": y}))
			canvas.add_child(cb)
	# 왼쪽·위 바깥 선 (칸은 오른쪽·아래 선만 그린다)
	var fr := Panel.new()
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0, 0, 0, 0)
	fsb.border_color = line
	fsb.border_width_left = 1
	fsb.border_width_top = 1
	fr.add_theme_stylebox_override("panel", fsb)
	fr.size = Vector2(dims.x * CELL, dims.y * CELL)
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(fr)
	if src == "bag" and Game.perk("pack") > 0:
		# 짐꾼 칸 = 맨 아래 한 줄 (이번 판만) → 금색 테두리
		var pr := Panel.new()
		pr.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0), 0, Color(0.84, 0.67, 0.35), 0))
		pr.position = Vector2(0, (dims.y - 1) * CELL)
		pr.size = Vector2((dims.x - blocked) * CELL, CELL)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pr.tooltip_text = "짐꾼 칸 (이번 판만)"
		canvas.add_child(pr)
	for it: Dictionary in items:
		var sz := ItemDB.size(it)
		var ib := _slot(it, src, "", CELL, Vector2(sz.x * CELL - 1.0, sz.y * CELL - 1.0), {"kind": "grid", "src": src, "gx": int(it.get("gx", 0)), "gy": int(it.get("gy", 0))})
		ib.position = Vector2(int(it.get("gx", 0)) * CELL, int(it.get("gy", 0)) * CELL)
		canvas.add_child(ib)
	return canvas

## (12-02 23:41 팀장님) 창고의 잠긴 칸: 어둡게. 첫 잠긴 칸만 「+」 단추 (누르면 골드를 내고 한 칸 연다)
func _stash_lock_cell(x: int, y: int, first: bool) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2(x * CELL, y * CELL)
	b.size = Vector2(CELL, CELL)
	var lk := _grid_cell_box(Color(0.06, 0.055, 0.05), Color(0.3, 0.285, 0.26))
	for st: String in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, lk)
	if first:
		var rich := Game.gold() >= Game.stash_cell_price()
		b.add_theme_stylebox_override("normal", _grid_cell_box(Color(0.11, 0.09, 0.06), Color(0.3, 0.285, 0.26)))
		var pl := Label.new()
		pl.text = "+"
		pl.add_theme_font_override("font", font_b)
		pl.add_theme_font_size_override("font_size", 26)
		pl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42) if rich else Color(0.5, 0.46, 0.4))
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.position = Vector2(0, 2)
		pl.size = Vector2(CELL, 30)
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pl)
		var gl := Label.new()
		gl.text = "%dG" % Game.stash_cell_price()
		gl.add_theme_font_size_override("font_size", 11)
		gl.add_theme_color_override("font_color", Color(0.86, 0.74, 0.5) if rich else Color(0.9, 0.5, 0.4))
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gl.position = Vector2(0, CELL - 18)
		gl.size = Vector2(CELL, 14)
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(gl)
		var hv := _grid_cell_box(Color(0.18, 0.14, 0.09), Color(0.62, 0.48, 0.28))
		b.add_theme_stylebox_override("hover", hv)
		b.add_theme_stylebox_override("pressed", hv)
		b.tooltip_text = "창고 한 칸 열기 · %d 골드\n(열 때마다 %d골드씩 비싸집니다)" % [Game.stash_cell_price(), Game.STASH_CELL_STEP]
		b.pressed.connect(func() -> void:
			if Game.buy_stash_cell():
				main.sfx.play("buy")
				add_log("창고 한 칸을 열었습니다.", Color(1.0, 0.85, 0.4))
			else:
				main.sfx.play("ui_deny")
				add_log("골드가 부족합니다. (%d 골드)" % Game.stash_cell_price(), Color(1, 0.6, 0.5))
			_show_inv())
	else:
		b.disabled = true
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func _cell_click(src: String, x: int, y: int) -> void:
	if sel_uid < 0 or not (sel_src in GRIDS):
		return
	var from := sel_src
	if src == "rune" and not ItemDB.is_rune(_find_sel()):
		add_log("룬 판에는 황혼의 룬만 낄 수 있습니다.", Color(1, 0.6, 0.5))
		return
	if Game.move_item(sel_uid, from, src, x, y):
		if from == "loot" and (src == "bag" or src == "rune") and Game.in_raid():
			Game.raid["items"] = int(Game.raid.get("items", 0)) + 1
		sel_src = src
		main.sfx.play("place", -3.0)
	else:
		add_log("그 자리에는 들어가지 않습니다.", Color(1, 0.6, 0.5))
	_show_inv()

func _take_all() -> void:
	for it: Dictionary in Game.loot.duplicate():
		Game.take_loot(int(it["uid"]))   # 큰 것이 안 들어가도 작은 것은 마저 담는다
	if Game.loot.is_empty():
		close_modal()   # 다 담았으면 창을 닫아 바로 움직일 수 있게
		return
	_show_inv()

# ───────── 끌어다 놓기 · 회전 · 빠른 동작 ─────────
var drag := {}
var _drag_root: Control

func _is_upgrade(it: Dictionary) -> bool:
	if ItemDB.is_valuable(it):
		return false
	if ItemDB.is_material(it):
		return false
	var eq: Dictionary = Game.p["equip"]
	var slot := String(it.get("slot", ""))
	if ItemDB.is_rune(it):
		# 룬 판에 들어갈 자리가 있거나, 판 위 가장 약한 룬보다 좋으면
		var runes: Array = Game._list("rune")
		if Game.find_spot_rot(runes, it.duplicate(), ItemDB.RUNE_DIMS).x >= 0:
			return true
		for r: Dictionary in runes:
			if ItemDB.power(it) > ItemDB.power(r):
				return true
		return false
	if not eq.has(slot) or typeof(eq[slot]) != TYPE_DICTIONARY:
		return true
	return ItemDB.power(it) > ItemDB.power(eq[slot])

func _item_tip(it: Dictionary, src: String) -> String:
	var t := "%s\n%s" % [ItemDB.title(it), ItemDB.stat_text(it)]
	var eq: Dictionary = Game.p["equip"]
	var slot := String(it.get("slot", ""))
	if src == "equip":
		t += "\n착용 중"
	elif eq.has(slot) and typeof(eq[slot]) == TYPE_DICTIONARY:
		var diff := ItemDB.power(it) - ItemDB.power(eq[slot])
		t += "\n착용 중인 %s 보다 %s" % [String(eq[slot]["name"]), "좋음 ▲" if diff > 0.0 else ("비슷함" if diff == 0.0 else "약함 ▼")]
	t += "\n판매가 %d 골드" % ItemDB.sell_price(it)
	return t

func _slot_input(ev: InputEvent, uid: int, src: String) -> void:
	var mb := ev as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT or (mb.button_index == MOUSE_BUTTON_LEFT and mb.double_click):
		get_viewport().set_input_as_handled()
		_quick(uid, src)

## 우클릭·두 번 누르기: 그 자리에서 가장 흔히 하는 일을 바로 한다
func _quick(uid: int, src: String) -> void:
	match src:
		"loot":
			# 가방이 꽉 찼어도 낄 수 있는 더 좋은 물건이면 바로 낀다 (낀 것은 상자 그 자리로)
			var lit := _find_any(uid, "loot")
			if not ItemDB.is_loot_only(lit) and _is_upgrade(lit) and Game.find_spot_rot(Game._list("bag"), lit.duplicate(), Game._dims("bag")).x < 0:
				Game.equip(uid, "loot")
			else:
				Game.take_loot(uid)
		"stash":
			if inv_mode == "sell":
				Game.to_sell(uid, "stash")
			else:
				var sit := _find_any(uid, "stash")
				if not ItemDB.is_loot_only(sit) and Game.find_spot_rot(Game._list("bag"), sit.duplicate(), Game._dims("bag")).x < 0:
					Game.equip(uid, "stash")   # 가방이 꽉 찼으면 낀 것과 맞바꾼다
				else:
					Game.from_stash(uid)
		"rune": Game.unrune(uid, "stash" if inv_mode == "stash" else "bag")
		"equip": Game.unequip(uid)
		"sell": Game.from_sell(uid)
		"bag":
			if inv_mode == "sell":
				Game.to_sell(uid, "bag")
			elif inv_mode == "stash":
				Game.to_stash(uid)
			elif not ItemDB.is_loot_only(_find_any(uid, "bag")):
				Game.equip(uid)
			elif ItemDB.is_soul(_find_any(uid, "bag")):
				add_log("혼은 다시 낄 수 없습니다. 은신처 모르칸의 「혼 되살리기」로 원래 물건으로 되돌리세요.", ItemDB.SOUL_COLOR)
			elif ItemDB.is_material(_find_any(uid, "bag")):
				add_log("영혼 구슬은 낄 수 없습니다. 은신처 모르칸이 각인 재료로 씁니다.", ItemDB.ORB_COLOR)
			else:
				add_log("귀중품은 낄 수 없습니다. 은신처 상인에게 팔면 골드가 됩니다.", Color(1.0, 0.85, 0.4))
	main.sfx.play("equip", -3.0)
	sel_uid = -1
	_show_inv()

func _inv_open(equip: bool) -> void:
	if equip:
		inv_eq = true
	else:
		inv_bag = true
	inv_top = "eq" if equip else "bag"
	_show_inv()

## 마우스를 올려 둔 물건 [uid, src] (없으면 빈 배열)
func _hover_item() -> Array:
	var c: Control = get_viewport().gui_get_hovered_control()
	while c != null:
		if c is ItemTipButton and not (c as ItemTipButton).tip_it.is_empty():
			return [int((c as ItemTipButton).tip_it["uid"]), (c as ItemTipButton).tip_src]
		c = c.get_parent() as Control
	# 창을 막 다시 그린 직후에는 「올려 둔 칸」이 아직 안 잡힌다: 마우스 자리로 직접 찾는다 (나중에 그린 것이 위)
	var found: Array = []
	if modal != null:
		_tip_at(modal, get_viewport().get_mouse_position(), found)
	return found

func _tip_at(n: Node, p: Vector2, out: Array) -> void:
	if n is ItemTipButton and not (n as ItemTipButton).tip_it.is_empty() and (n as Control).is_visible_in_tree() and (n as Control).get_global_rect().has_point(p):
		out.clear()
		out.append(int((n as ItemTipButton).tip_it["uid"]))
		out.append((n as ItemTipButton).tip_src)
	for c: Node in n.get_children():
		_tip_at(c, p, out)

func _hover_pick() -> bool:
	var h := _hover_item()
	if h.is_empty():
		return false
	sel_uid = int(h[0])
	sel_src = String(h[1])
	return true

## P: 마우스를 올려 둔 물건 판매 (은신처에서만 · 고급·희귀·재료·혼은 한 번 묻는다)
func _hover_sell() -> void:
	var in_home: bool = main.zone != null and main.zone.zone_id == "village"
	if not in_home or not _hover_pick():
		return
	if sel_src == "bag":
		_sell_one(_sell_sel)
	elif sel_src == "stash":
		_sell_one(_inv_act.bind("sell_stash"))

## 설명 창 맨 아래 조작 표기 (PC): 그 물건에 되는 것만
func _key_hint(it: Dictionary, src: String) -> String:
	var in_home: bool = main.zone != null and main.zone.zone_id == "village"
	var parts: Array[String] = []
	if src in GRIDS:
		var bs := ItemDB.base_size(it)
		if bs.x != bs.y:
			parts.append("R 회전")
	match src:
		"loot": parts.append("우클릭 가방으로")
		"stash": parts.append("우클릭 판매 칸으로" if inv_mode == "sell" else "우클릭 가방으로")
		"rune": parts.append("우클릭 빼기")
		"equip": parts.append("우클릭 벗기")
		"sell": parts.append("우클릭 도로 꺼내기")
		"bag":
			if inv_mode == "sell":
				parts.append("우클릭 판매 칸으로")
			elif inv_mode == "stash":
				parts.append("우클릭 창고로")
			elif not ItemDB.is_loot_only(it):
				parts.append("우클릭 장착")
	if in_home and (src == "bag" or src == "stash"):
		parts.append("P 판매 +%d" % ItemDB.sell_price(it))
	if src == "bag" and inv_mode == "char" and not in_home:
		parts.append("창 밖으로 끌면 버리기")
	return "  ·  ".join(parts)

func _rotate_sel(dir: int) -> void:
	if sel_uid < 0 or not (sel_src in GRIDS):
		return
	if not Game.rotate_item(sel_src, sel_uid, dir):
		add_log("돌릴 자리가 없습니다.", Color(1, 0.6, 0.5))
	_show_inv()

func _drag_fill(it: Dictionary, off: Vector2) -> void:
	if not is_instance_valid(_drag_root):
		return
	for c in _drag_root.get_children():
		c.queue_free()
	var sz := ItemDB.size(it)
	var px := Vector2(sz.x * CELL - 1.0, sz.y * CELL - 1.0)
	var pn := Panel.new()
	pn.add_theme_stylebox_override("panel", _box(Color(0.24, 0.23, 0.2, 0.8), 0, Color(1.0, 0.92, 0.7), 0))
	pn.size = px
	pn.position = -off
	pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_root.add_child(pn)
	var tex := Art.tex("icons/" + ItemDB.icon(it))
	if tex:
		var ic := TextureRect.new()
		ic.texture = tex
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var bs := ItemDB.base_size(it)
		ic.size = Vector2(bs.x * CELL - _icon_pad(it), bs.y * CELL - _icon_pad(it))
		ic.position = (px - ic.size) * 0.5
		ic.pivot_offset = ic.size * 0.5
		ic.rotation = float(int(it.get("rot", 0))) * PI * 0.5
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.material = Art.soul_mat(it)
		pn.add_child(ic)

func _drag_get(at: Vector2, b: Button, it: Dictionary, src: String) -> Variant:
	if it.is_empty():
		return null
	sel_uid = int(it["uid"])
	sel_src = src
	var in_grid := src in GRIDS
	var off := at if in_grid else Vector2(CELL, CELL) * 0.5
	drag = {"uid": sel_uid, "src": src, "rot0": int(it.get("rot", 0)), "grab": Vector2i(int(off.x / CELL), int(off.y / CELL))}
	_drag_pos = b.get_global_rect().get_center()
	_drag_root = Control.new()
	_drag_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_root.z_index = 50
	_drag_fill(it, off)
	b.set_drag_preview(_drag_root)
	return drag

func _drag_can(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).has("uid")

func _drag_revert() -> void:
	if drag.has("rot0") and String(drag.get("src", "")) in GRIDS:
		var it := _find_sel()
		if not it.is_empty():
			it["rot"] = int(drag["rot0"])
	drag = {}

## 끄는 중에 R: 들고 있는 물건을 돌린다 (놓을 때 그 방향으로 들어간다)
func _drag_rotate(dir: int) -> void:
	if not (String(drag.get("src", "")) in GRIDS):
		return
	var it := _find_sel()
	if it.is_empty():
		return
	it["rot"] = posmod(int(it.get("rot", 0)) + dir, 4)
	drag["grab"] = Vector2i.ZERO
	_drag_fill(it, Vector2(CELL, CELL) * 0.5)

func _drag_drop(at: Vector2, data: Variant, target: Dictionary) -> void:
	if target.is_empty() or not _drag_can(at, data):
		return
	var d: Dictionary = data
	var uid := int(d["uid"])
	var src := String(d["src"])
	var it := _find_sel()
	if it.is_empty():
		drag = {}
		return
	var ok := false
	match String(target["kind"]):
		"grid":
			var dst := String(target["src"])
			var grab: Vector2i = drag.get("grab", Vector2i.ZERO)
			var dims: Vector2i = Game._dims(dst)
			var sz := ItemDB.size(it)
			var x := clampi(int(target["gx"]) + int(at.x / CELL) - grab.x, 0, maxi(0, dims.x - sz.x))
			var y := clampi(int(target["gy"]) + int(at.y / CELL) - grab.y, 0, maxi(0, dims.y - sz.y))
			# 같은 재료 묶음 위에 놓으면 겹친다
			if src in GRIDS and ItemDB.stack_max(it) > 1:
				for o: Dictionary in Game._list(dst):
					var os := ItemDB.size(o)
					if int(o["uid"]) != uid and String(o.get("base", "")) == String(it.get("base", "")) and x >= int(o.get("gx", 0)) and x < int(o.get("gx", 0)) + os.x and y >= int(o.get("gy", 0)) and y < int(o.get("gy", 0)) + os.y:
						if Game.merge_onto(uid, src, int(o["uid"]), dst):
							drag = {}
							main.sfx.play("place", -3.0)
							_show_inv()
							return
			if dst == "rune" and not ItemDB.is_rune(it):
				add_log("룬 판에는 황혼의 룬만 낄 수 있습니다.", Color(1, 0.6, 0.5))
				_drag_revert()
				_show_inv()
				return
			if src in GRIDS:
				ok = Game.move_item(uid, src, dst, x, y)
				if not ok and Game.swap_move(uid, src, dst, x, y):
					ok = true
					add_log("두 물건의 자리를 바꿨습니다.", Color(1.0, 0.85, 0.5))
				if not ok and src != dst:
					# 놓은 칸이 막혀 있으면 빈자리를 찾아 넣는다
					var sp := Game.find_spot(Game._list(dst), it, dims)
					ok = sp.x >= 0 and Game.move_item(uid, src, dst, sp.x, sp.y)
				if ok and src == "loot" and (dst == "bag" or dst == "rune") and Game.in_raid():
					Game.raid["items"] = int(Game.raid.get("items", 0)) + 1
			elif src == "equip":
				ok = Game.unequip_to(uid, dst, x, y)
			if ok:
				sel_src = dst
			elif src in GRIDS:
				add_log("그 자리에는 들어가지 않습니다.", Color(1, 0.6, 0.5))
		"equip":
			if src in GRIDS:
				var tslot := String(target["slot"])
				if String(it.get("slot", "")) == tslot:
					ok = Game.equip(uid, src)
					if ok:
						sel_uid = -1
				elif ItemDB.is_soul(it):
					add_log("혼은 다시 낄 수 없습니다. 은신처 모르칸의 「혼 되살리기」로 원래 물건으로 되돌리세요.", ItemDB.SOUL_COLOR)
				else:
					add_log("그 칸에는 낄 수 없는 물건입니다. (%s 칸에 놓으세요)" % String(ItemDB.SLOT_NAMES.get(String(it.get("slot", "")), "")), Color(1, 0.6, 0.5))
	if ok:
		drag = {}
		main.sfx.play("place" if String(target["kind"]) == "grid" and String(target.get("src", "")) != "rune" else "equip", -3.0)
	else:
		_drag_revert()
	_show_inv()

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and not drag.is_empty():
		# 놓을 곳이 아닌 데서 놓았다: 창 바깥이면 버리고, 창 안이면 돌려 둔 것을 되돌린다
		var d := drag.duplicate()
		var outside := modal_kind == "inventory" and modal != null and not get_viewport().gui_is_drag_successful() \
			and not _inv_inside(_drag_pos)
		_drag_revert()
		if outside:
			_drop_out(int(d["uid"]), String(d["src"]))
		if modal_kind == "inventory":
			_show_inv.call_deferred()

# ───────── 끌어서 버리기 (12-02 팀장님): 창 바깥에 놓으면 버린다 ─────────
## 일반 물건·잡동사니는 바로, 고급·희귀·귀중품·재료는 한 번 묻는다. 미궁에서는 발밑에 떨어뜨려 다시 주울 수 있다.
var _discard_box: Control = null
var _drag_pos := Vector2.ZERO

func _drop_out(uid: int, src: String) -> void:
	if src == "loot" or src == "sell":
		return   # 상자 속 물건은 상자에, 팔 물건은 판매 칸에 그대로 둔다
	var it := _find_any(uid, src) if src in GRIDS else (_find_sel() if sel_uid == uid else {})
	if it.is_empty():
		return
	var ask := not bool(it.get("junk", false)) and (int(it.get("rarity", 0)) >= 1 or ItemDB.is_valuable(it) or ItemDB.is_material(it))
	if ask:
		_ask_discard(uid, src, it)
	else:
		_do_discard(uid, src)

## 이름 뒤 을/를 (받침 있으면 을)
func _eul(n: String) -> String:
	if n.is_empty():
		return "물건을"
	var c := n.unicode_at(n.length() - 1)
	if c >= 0xAC00 and c <= 0xD7A3:
		return n + ("을" if (c - 0xAC00) % 28 != 0 else "를")
	return n + "을(를)"

func _in_dungeon() -> bool:
	return main.zone != null and main.zone.zone_id != "village" and Game.in_raid()

func _do_discard(uid: int, src: String) -> void:
	_close_discard_box()
	var it := Game.take_out(uid, src)
	if it.is_empty():
		return
	if sel_uid == uid:
		sel_uid = -1
	if _in_dungeon():
		var dr: Drop = main.spawn_drop("item", main.player.position, 0, it)
		dr.hold = true   # 버린 것을 바로 다시 줍지 않게: 한 번 멀어졌다 돌아와야 줍는다
		add_log("%s 발밑에 버렸습니다. 다시 주울 수 있습니다." % _eul(String(it.get("name", ""))), Color(0.85, 0.85, 0.8))
	else:
		add_log("%s 버렸습니다." % _eul(String(it.get("name", ""))), Color(0.85, 0.85, 0.8))
	main.sfx.play("drop", -2.0)
	if modal_kind == "inventory":
		_show_inv()

func _close_discard_box() -> void:
	if is_instance_valid(_discard_box):
		_discard_box.queue_free()
	_discard_box = null

func _ask_discard(uid: int, src: String, it: Dictionary) -> void:
	var rc: Color = ItemDB.RARITY_COLORS[clampi(int(it.get("rarity", 0)), 0, 2)]
	_ask_box("%s 버릴까요?" % _eul(String(it.get("name", ""))), rc,
		"발밑에 떨어뜨립니다. 다시 주울 수 있습니다." if _in_dungeon() else "버리면 되돌릴 수 없습니다.",
		"버린다", _do_discard.bind(uid, src))

## 한 번 묻는 작은 상자 (버리기·판매 공용). 창이 다시 그려져도 맨 위에 남는다 (_open_modal)
func _ask_box(title: String, title_color: Color, sub_text: String, yes_text: String, yes_cb: Callable) -> void:
	_close_discard_box()
	var pc := PanelContainer.new()
	pc.theme = HudSkin.panel_theme(self)   # (12-02 화면 개편 2단계) 작은 석판
	pc.z_index = 80
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", title_color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(l)
	var sub := Label.new()
	sub.text = sub_text
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", HudSkin.PAN_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	vb.add_child(hb)
	hb.add_child(_btn(yes_text, yes_cb, 120))
	hb.add_child(_btn("그만둔다", _close_discard_box, 120))
	HudSkin.fit_panel(pc)
	add_child(pc)
	_discard_box = pc
	pc.reset_size()
	pc.position = ((size - pc.size) * 0.5).round()

# ───────── 판매 확인 (12-02 팀장님): 고급·희귀·재료·혼은 팔기 전에 한 번 묻는다. 귀중품·잡동사니·일반 등급은 바로 ─────────
func _sell_needs_ask(it: Dictionary) -> bool:
	if it.is_empty() or bool(it.get("junk", false)) or ItemDB.is_valuable(it):
		return false
	return int(it.get("rarity", 0)) >= 1 or ItemDB.is_material(it) or ItemDB.is_soul(it)

## 하나 팔기 (가방·창고 공용). act: 확인 뒤 실제로 파는 함수
func _sell_one(act: Callable) -> void:
	var it := _find_sel()
	if not _sell_needs_ask(it):
		act.call()
		return
	var rc: Color = ItemDB.RARITY_COLORS[clampi(int(it.get("rarity", 0)), 0, 2)]
	_ask_box("%s 판매하시겠습니까?" % _eul(String(it.get("name", ""))), rc,
		"+%d 골드 · 팔면 되돌릴 수 없습니다." % ItemDB.sell_price(it), "판매한다",
		func() -> void:
			_close_discard_box()
			act.call())

func _find_sel() -> Dictionary:
	var eq: Dictionary = Game.p["equip"]
	if sel_src in GRIDS:
		for it: Dictionary in Game._list(sel_src):
			if int(it["uid"]) == sel_uid:
				return it
	elif sel_src == "equip":
		for k in eq:
			if typeof(eq[k]) == TYPE_DICTIONARY and int(eq[k]["uid"]) == sel_uid:
				return eq[k]
	return {}

var inv_eq := false    # 장비 창(U)이 열려 있나
var inv_bag := true    # 가방 창(I)이 열려 있나
## 장비 창 (U): 장비·룬 판·능력치만. 가방(I)과 따로 열고, 둘 다 열면 나란히 보인다
func show_equipment() -> void:
	show_inventory(false, true)

func show_inventory(stash := false, equip := false) -> void:
	inv_eq = equip and not stash
	inv_bag = not inv_eq
	inv_recipes = false
	inv_mode = "stash" if stash else "char"
	inv_stash = stash
	_show_inv()

## 상자를 열었을 때: 왼쪽 상자 속, 오른쪽 내 가방
var loot_tier := 0
func show_loot(items: Array, tier := 0) -> void:
	loot_tier = tier
	Game.loot = items
	inv_mode = "loot"
	inv_stash = false
	inv_eq = false    # 상자 창의 ✕는 창을 닫는다 (전에 장비 창을 열어 둔 적이 있어도)
	inv_bag = true
	sel_uid = -1
	_show_inv()

func _show_inv() -> void:
	if main.player == null:
		return
	inv_pos = _pos_sell if inv_mode == "sell" else _pos_main   # 팔기 창은 창 자리를 따로 기억 (판매대와 겹치지 않게)
	if inv_mode == "char":
		_show_inv_b()
		return
	if inv_mode == "loot" and Art.tex("ui/inv_loot") != null:
		_show_loot_b()
		return
	if inv_mode == "sell" and Art.tex(SELL_TEX) != null:
		_show_sell_b()   # (12-02 19:06) 팔기 창도 검은 창 없이: 창고 궤짝 + 가방 + 나무 판매대
		return
	if inv_mode == "stash" and Art.tex(STASH_TEX) != null:
		_show_stash_b()   # (12-02 18:07) 창고도 검은 창 없이 궤짝 그림 + 가방 그림
		return
	var in_home: bool = main.zone != null and main.zone.zone_id == "village"
	var eq: Dictionary = Game.p["equip"]
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(C_WIN, 16, Color(0.33, 0.31, 0.28), 18))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	pc.add_child(root)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	var hname := String(ModelActor.HERO_NAMES.get(String(Game.p.get("hero", "knight")), "영웅"))
	var t1 := Label.new()
	t1.text = ("가방" if not inv_eq else "레벨 %d  %s" % [Game.level(), hname]) if inv_mode == "char" else ("창고" if inv_mode == "stash" else ("상인에게 팔기" if inv_mode == "sell" else String(Zone.CHEST_NAMES[loot_tier])))
	t1.add_theme_font_override("font", font_b)
	t1.add_theme_font_size_override("font_size", 24)
	head.add_child(t1)
	var powv := int(Game.atk() * 10.0 + Game.defense() * 8.0 + Game.max_hp())
	var chips := [["전투력", str(powv), Color(1.0, 0.7, 0.3)], ["물약", "하급 %d · 중급 %d" % [Game.potions("lo"), Game.potions("hi")], Color(1.0, 0.6, 0.6)]]
	var sp0 := Control.new()
	sp0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp0)
	for c: Array in chips:
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", _box(Color(0.085, 0.082, 0.08), 10, Color(0.26, 0.25, 0.23), 8))
		var cr := HBoxContainer.new()
		cr.add_theme_constant_override("separation", 8)
		chip.add_child(cr)
		var c1 := Label.new()
		c1.text = " " + String(c[0])
		c1.add_theme_font_size_override("font_size", 13)
		c1.add_theme_color_override("font_color", C_DIM)
		cr.add_child(c1)
		var c2 := Label.new()
		c2.text = String(c[1]) + " "
		c2.add_theme_font_override("font", font_b)
		c2.add_theme_font_size_override("font_size", 17)
		c2.add_theme_color_override("font_color", c[2])
		cr.add_child(c2)
		head.add_child(chip)
	var xb := _btn("", close_modal, 44)
	xb.custom_minimum_size = Vector2(44, 40)
	_x_mark(xb, 7.0, Color(0.92, 0.9, 0.86))
	head.add_child(xb)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	root.add_child(body)
	var grid_h := 250.0 if inv_mode == "sell" else 330.0
	if inv_mode == "stash" or (inv_mode == "sell" and not Game.in_raid()):
		body.add_child(_grid_view("창고  (쓰러져도 안전)", "stash", grid_h, "창고 정리", _tidy_stash))
	elif inv_mode == "loot":
		body.add_child(_grid_view("상자 속", "loot", 330.0, "모두 담기 [F]" if pc_mode else "모두 담기", _take_all))
	elif inv_mode == "sell":
		pass   # 미궁 떠돌이 상인: 가방만 보여 준다 (창고는 못 씀, 창이 화면을 넘지 않게)
	elif inv_eq:
		var lp := PanelContainer.new()
		lp.add_theme_stylebox_override("panel", _box(Color(0.085, 0.082, 0.08), 12, Color(0.26, 0.25, 0.23), 14))
		var lv := VBoxContainer.new()
		lv.add_theme_constant_override("separation", 10)
		lp.add_child(lv)
		_cat_header(lv, "장비", "쓰러지면 잃음" if Game.in_raid() else "")
		var erow := HBoxContainer.new()
		erow.add_theme_constant_override("separation", 10)
		erow.alignment = BoxContainer.ALIGNMENT_CENTER
		lv.add_child(erow)
		var colL := VBoxContainer.new()
		colL.add_theme_constant_override("separation", 8)
		erow.add_child(colL)
		for sl: String in ["helm", "armor", "gloves"]:
			colL.add_child(_slot(eq.get(sl, {}), "equip", String(ItemDB.SLOT_NAMES[sl]), 70.0, Vector2.ZERO, {"kind": "equip", "slot": sl}))
		var stage := Control.new()
		stage.custom_minimum_size = Vector2(190, 226)
		erow.add_child(stage)
		var floor_p := Panel.new()
		floor_p.add_theme_stylebox_override("panel", _box(Color(0.2, 0.19, 0.18), 40, Color(0, 0, 0, 0), 0))
		floor_p.size = Vector2(150, 34)
		floor_p.position = Vector2(20, 180)
		stage.add_child(floor_p)
		var hero := String(Game.p.get("hero", "knight"))
		if ModelActor.available(hero):
			_inv_preview = ModelActor.new()
			_inv_preview.rotation.y = PI * 0.25
			stage.add_child(_inv_preview)
			_inv_preview.setup_model(hero)
			_inv_preview.vp.size = Vector2i(96, 96)
			_inv_preview.quad.visible = false
			_inv_preview.shadow.visible = false
			var ch := TextureRect.new()
			ch.texture = _inv_preview.vp.get_texture()
			ch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ch.size = Vector2(288, 288)
			ch.position = Vector2(-49, -62)
			ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stage.add_child(ch)
		var colR := VBoxContainer.new()
		colR.add_theme_constant_override("separation", 8)
		erow.add_child(colR)
		for sl2: String in ["boots", "ring", "bag"]:
			colR.add_child(_slot(eq.get(sl2, {}), "equip", String(ItemDB.SLOT_NAMES[sl2]), 70.0, Vector2.ZERO, {"kind": "equip", "slot": sl2}))
		# 황혼의 룬 판: 4×2 = 8칸, 룬 모양대로 채운다
		_cat_header(lv, "황혼의 룬", "%d / %d칸 · 같은 룬은 두 번째부터 절반 (등은 예외)" % [Game.cells_used("rune"), Game.cells_total("rune")])
		var rrow := HBoxContainer.new()
		rrow.add_theme_constant_override("separation", 14)
		rrow.alignment = BoxContainer.ALIGNMENT_CENTER
		lv.add_child(rrow)
		rrow.add_child(_recipe_list())
		rrow.add_child(_grid_canvas("rune"))
		var rsum := Label.new()
		var rparts: Array[String] = []
		for rk: String in ItemDB.RUNE_STATS:
			var rv := Game.rune_sum(rk) + Game.recipe_bonus(rk)   # 조합식 보너스 포함
			if rv > 0.0:
				var rinf: Dictionary = ItemDB.RUNE_STAT_INFO[rk]
				rparts.append("%s %s" % [String(rinf["label"]), String(rinf["fmt"]) % rv])
		if Game.rune_sum("dr") + Game.recipe_bonus("dr") > ItemDB.RUNE_DR_CAP:
			rparts.append("(받는 피해 감소는 최대 %d%%)" % int(ItemDB.RUNE_DR_CAP))
		var rcp := Game.rune_recipe()
		rsum.text = "룬 효과\n" + ("\n".join(rparts) if not rparts.is_empty() else "없음")
		if not rcp.is_empty():
			rsum.text = "룬 효과  ·  「%s」 포함\n" % String(rcp["name"]) + "\n".join(rparts)
		rsum.custom_minimum_size = Vector2(150, 0)
		rsum.add_theme_font_size_override("font_size", 13)
		rsum.add_theme_color_override("font_color", Color(0.8, 0.74, 0.95))
		rrow.add_child(rsum)
		var stats := HBoxContainer.new()
		stats.add_theme_constant_override("separation", 8)
		lv.add_child(stats)
		var stat_list: Array = [["공격", int(Game.atk())], ["방어", int(Game.defense())], ["생명", int(Game.max_hp())], ["공격 속도", "+%d%%" % int(Game.aspd_bonus())]]
		for sv2: Array in stat_list:
			var sp := PanelContainer.new()
			sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sp.add_theme_stylebox_override("panel", _box(Color(0.2, 0.19, 0.18), 8, Color(0, 0, 0, 0), 7))
			var sl2 := VBoxContainer.new()
			sl2.add_theme_constant_override("separation", 0)
			sp.add_child(sl2)
			var a1 := Label.new()
			a1.text = String(sv2[0])
			a1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			a1.add_theme_font_size_override("font_size", 12)
			a1.add_theme_color_override("font_color", C_DIM)
			sl2.add_child(a1)
			var a2 := Label.new()
			a2.text = str(sv2[1])
			a2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			a2.add_theme_font_override("font", font_b)
			a2.add_theme_font_size_override("font_size", 19)
			sl2.add_child(a2)
			stats.add_child(sp)
		body.add_child(lp)
	if inv_mode != "char" or inv_bag:
		body.add_child(_grid_view("가방  (쓰러지면 잃음)" if Game.in_raid() else "가방  (출격 때 들고 감)", "bag", grid_h))
	if inv_mode == "sell":
		var vr := HBoxContainer.new()
		vr.add_theme_constant_override("separation", 10)
		root.add_child(vr)
		var vt := Game.valuables_total()
		var vbtn := _btn("귀중품 일괄 판매  +%d 골드" % vt, _sell_valuables, 0)
		vbtn.disabled = vt <= 0
		vbtn.custom_minimum_size = Vector2(0, 40)
		vbtn.add_theme_font_size_override("font_size", 15)
		vr.add_child(vbtn)
		var jt := Game.valuables_total(true)
		var jbtn := _btn("잡동사니 일괄 판매  +%d 골드" % jt, _sell_junk, 0)
		jbtn.disabled = jt <= 0
		jbtn.custom_minimum_size = Vector2(0, 40)
		jbtn.add_theme_font_size_override("font_size", 15)
		vr.add_child(jbtn)
		var vh := Label.new()
		vh.text = ("가방의" if Game.in_raid() else "가방과 창고의") + " 귀중품(금반지·보석·골드바) 또는 잡동사니(못·뼛조각·천·도자기)를 한 번에 팝니다." + ("\n판 돈은 바로 금고로 — 쓰러져도 잃지 않습니다." if Game.in_raid() else "")
		vh.add_theme_font_size_override("font_size", 13)
		vh.add_theme_color_override("font_color", C_DIM)
		vr.add_child(vh)
		root.add_child(_grid_view("일괄 판매", "sell", 120.0))

	root.add_child(_inv_foot(eq, in_home))
	_open_modal(pc, "inventory")

## 한글이 낱말 중간(「확 / 률」)에서 끊기지 않게: 낱말 안 글자 사이에 「붙임 표시」를 넣어 띄어쓰기에서만 줄이 바뀌게 한다
func _keep_words(t: String) -> String:
	var out := ""
	for i in t.length():
		var ch := t[i]
		out += ch
		if i + 1 < t.length() and ch != " " and ch != "\n" and t[i + 1] != " " and t[i + 1] != "\n":
			out += char(0x2060)
	return out

## 창 아래 띠: 고른 물건의 단추들 (터치·판매 창에서는 설명 글도)
func _inv_foot(eq: Dictionary, in_home: bool) -> PanelContainer:
	var sel := _find_sel()
	var foot := PanelContainer.new()
	foot.add_theme_stylebox_override("panel", _box(Color(0.085, 0.082, 0.08), 12, Color(0.26, 0.25, 0.23), 12))
	var fr := HBoxContainer.new()
	fr.add_theme_constant_override("separation", 10)
	foot.add_child(fr)
	var detail := Label.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_font_size_override("font_size", 15)
	detail.add_theme_constant_override("line_spacing", 3)
	detail.custom_minimum_size = Vector2(260, 44)
	# 긴 설명이 창을 옆으로 밀어 넓히지 않게 (가방 오른쪽에 빈 자리가 생기던 버그): 창 너비 안에서 줄을 바꾼다
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fr.add_child(detail)
	# (12-02 팀장님) PC는 올려 보면 설명 창이 뜨므로 아래 설명 글을 뺀다. 고른 물건의 단추만 오른쪽에 남는다 (터치는 그대로)
	var no_desc: bool = pc_mode and inv_mode != "sell"
	if no_desc:
		detail.visible = false
		var fsp := Control.new()
		fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fr.add_child(fsp)
	if sel.is_empty() and inv_mode == "sell":
		detail.text = "팔 물건을 아래 「일괄 판매」 칸으로 끌어다 놓고(우클릭·두 번 누르기도 됨) 「모두 판매」를 누르세요.\n창을 닫으면 팔지 않은 물건은 가방으로 돌아갑니다."
		detail.add_theme_color_override("font_color", C_DIM)
	elif sel.is_empty():
		detail.text = ("끌어서 옮기기 · 장비 칸·룬 판에 놓으면 장착 · 우클릭: 바로 장착/옮기기 · R: 돌리기\n같거나 작은 물건 위에 놓으면 두 물건의 자리가 서로 바뀝니다 · 룬 판이 꽉 차면 가장 약한 룬과 바꿔 낍니다" if pc_mode else "끌어서 옮기기 · 장비 칸·룬 판에 놓으면 장착 · 두 번 누르기: 바로 장착/옮기기\n고른 뒤 「회전」으로 돌리기 · 초록 ▲ 는 지금 낀 것보다 좋은 물건")
		detail.add_theme_color_override("font_color", C_DIM)
	else:
		var line2 := "빈 칸을 누르면 그 자리로 옮깁니다."
		if ItemDB.is_soul(sel):
			line2 = "능력이 꺼진 혼입니다. 모르칸의 「혼 되살리기」로 원래 물건으로 되돌립니다. (%d골드)" % ItemDB.soul_cost(sel)
		elif ItemDB.is_material(sel):
			line2 = "모르칸에게 가져가는 재료입니다. 창고·가방에 있으면 바로 씁니다."
		elif ItemDB.is_valuable(sel):
			line2 = "상인에게 팔아 골드로 바꾸는 물건입니다."
		elif ItemDB.is_rune(sel) and sel_src == "rune":
			line2 = "룬 판에 낀 룬"
		elif ItemDB.is_rune(sel):
			line2 = "룬 판 위 가장 약한 룬보다 좋음 ▲ (장착하면 맞바꿈)" if _is_upgrade(sel) else "룬 판의 룬들보다 약하거나 비슷함"
		elif sel_src != "equip" and eq.has(sel["slot"]):
			var diff := ItemDB.power(sel) - ItemDB.power(eq[sel["slot"]])
			line2 = "착용 중인 %s 보다 %s" % [String(eq[sel["slot"]]["name"]), "좋음 ▲" if diff > 0.0 else ("비슷함" if diff == 0.0 else "약함 ▼")]
		elif sel_src == "equip":
			line2 = "착용 중"
		detail.text = "%s    %s\n%s" % [ItemDB.title(sel), ItemDB.stat_text(sel), line2]
		detail.add_theme_color_override("font_color", ItemDB.color(sel))
		if sel_src in GRIDS:
			var bs0 := ItemDB.base_size(sel)
			if bs0.x != bs0.y:
				fr.add_child(_btn("◀ 회전", _rotate_sel.bind(-1), 84))
				fr.add_child(_btn("회전 ▶", _rotate_sel.bind(1), 84))
		match sel_src:
			"bag":
				if not ItemDB.is_loot_only(sel):
					fr.add_child(_btn("장착", _equip_sel, 90))
				if inv_mode == "sell":
					fr.add_child(_btn("판매 칸으로", _inv_act.bind("to_sell"), 120))
				if inv_mode == "stash" or inv_mode == "sell":
					fr.add_child(_btn("창고로", _inv_act.bind("to_stash"), 100))
				elif inv_mode == "loot":
					fr.add_child(_btn("상자에 두기", _inv_act.bind("leave_loot"), 120))
				if in_home:
					fr.add_child(_btn("판매 +%d" % ItemDB.sell_price(sel), _sell_one.bind(_sell_sel), 120))
				elif inv_mode != "loot":
					fr.add_child(_btn("버리기", _inv_act.bind("discard"), 90))
			"stash":
				if not ItemDB.is_loot_only(sel):
					fr.add_child(_btn("장착", _equip_sel, 90))
				fr.add_child(_btn("가방으로", _inv_act.bind("from_stash"), 110))
				fr.add_child(_btn("판매 +%d" % ItemDB.sell_price(sel), _sell_one.bind(_inv_act.bind("sell_stash")), 120))
			"loot":
				if not ItemDB.is_loot_only(sel):
					fr.add_child(_btn("바로 장착", _equip_sel, 110))
				fr.add_child(_btn("가방으로", _inv_act.bind("take_loot"), 110))
			"rune":
				fr.add_child(_btn("빼기", _inv_act.bind("unrune"), 90))
			"sell":
				fr.add_child(_btn("도로 꺼내기", _inv_act.bind("from_sell"), 120))
			"equip":
				fr.add_child(_btn("벗기", _inv_act.bind("unequip"), 90))
	detail.text = _keep_words(detail.text)
	# (12-02 17:52 팀장님) PC는 단추를 전부 없앤다: 올려 보면 뜨는 설명 창 아래에 조작(R 회전 · 우클릭 장착 · P 판매)만 적는다
	if pc_mode:
		for fc0: Node in fr.get_children():
			if fc0 is Button:
				fr.remove_child(fc0)
				fc0.queue_free()
	if no_desc and fr.get_child_count() <= 2:
		foot.visible = false   # 단추도 없으면 아래 띠 자체를 숨긴다
	for fc: Node in fr.get_children():
		if fc is Button:
			(fc as Button).size_flags_vertical = Control.SIZE_SHRINK_CENTER   # 설명이 여러 줄이어도 단추는 늘어나지 않게
	return foot

# ───────── 가방·장비 창 개편 (12-02 팀장님 가안 B): 검은 창 없이, 펼친 가죽 두루마리(장비) + 가방 그림(인벤토리) ─────────
const INV_ROLL := Vector2(600, 650)
const C_LEATHER_TXT := Color(0.9, 0.78, 0.58)   # 갈색 가죽 위 글자 (12-02 17:23 팀장님: 갈색 톤으로 되돌림)
const C_LEATHER_DIM := Color(0.66, 0.55, 0.42)
const C_BRASS_TXT := Color(0.2, 0.13, 0.06)   # 꼬리표·놋쇠 판 위 글자 (짙은 갈색)

func _tex_rect(key: String, sz: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Art.tex(key)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.size = sz
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## 가죽 꼬리표 (가방 칸 수 · 골드 등)
func _leather_tag(text: String, w := 150.0, strong := "") -> Control:
	var h := w * 193.0 / 512.0
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.add_child(_tex_rect("ui/inv_tag", Vector2(w, h)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.position = Vector2(w * 0.2, 0)
	row.size = Vector2(w * 0.76, h)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(row)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.36, 0.24, 0.13))
	row.add_child(l)
	if strong != "":
		var l2 := Label.new()
		l2.text = strong
		l2.add_theme_font_override("font", font_b)
		l2.add_theme_font_size_override("font_size", 16)
		l2.add_theme_color_override("font_color", C_BRASS_TXT)
		row.add_child(l2)
	return c

## 장비 칸을 꿰맨 가죽 주머니로 (등급 색 테두리는 안쪽에 얇게)
func _leather_slot(b: Button, it: Dictionary) -> void:
	# (12-02 17:13 팀장님) 박음질 테두리 없이: 가죽이 살짝 눌린 어두운 자리만
	for stn: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(stn, _box(Color(0.05, 0.035, 0.08, 0.62 if stn == "hover" else 0.46), 7, Color(0, 0, 0, 0), 0))
	b.add_theme_color_override("font_disabled_color", C_LEATHER_DIM)
	b.add_theme_color_override("font_color", C_LEATHER_DIM)
	if it.is_empty():
		return
	var edge: Color = ItemDB.color(it).darkened(0.1) if int(it.get("rarity", 0)) > 0 else Color(0, 0, 0, 0)
	if ItemDB.is_soul(it):
		edge = ItemDB.SOUL_COLOR
	if int(it["uid"]) == sel_uid and sel_src == "equip":
		edge = Color(1.0, 0.92, 0.7)
	if edge.a > 0.0:
		var fr := Panel.new()
		fr.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0), 8, edge, 0))
		fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(fr)
		b.move_child(fr, 0)

var inv_recipes := false   # 조합표를 보는 중인가 (가죽 판 위에 덮어 보여 준다)

func _show_inv_b() -> void:
	var in_home: bool = main.zone != null and main.zone.zone_id == "village"
	var eq: Dictionary = Game.p["equip"]
	# (12-02 17:52 팀장님) 장비 창(U)·가방 창(I) 따로. 창마다 제자리에 뜨고, PC는 윗부분을 잡고 끌어 옮긴다 (터치는 고정)
	var pc := Control.new()
	pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.set_meta("free_layout", true)
	var wins := {}
	if inv_eq:
		wins["eq"] = _inv_roll(eq)
	if inv_bag:
		wins["bag"] = _inv_bagwin(eq, in_home)
	for k: String in (["eq", "bag"] if inv_top == "bag" else ["bag", "eq"]):
		if wins.has(k):
			var w: Control = wins[k]
			w.position = _win_pos(k)
			pc.add_child(w)
	_open_modal(pc, "inventory")
	if not pc_mode:
		# 터치 화면: 뒤 화면을 어둡게 (창은 고정)
		var shade := ColorRect.new()
		shade.color = Color(0.03, 0.025, 0.07, 0.62)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(shade)
		move_child(shade, pc.get_index())
		pc.tree_exited.connect(shade.queue_free)

## 창 닫기 단추: 그 창만 닫는다. 둘 다 닫히면 끝
func _inv_close(k: String) -> void:
	inv_pos.erase(k)   # 닫은 창은 다음에 처음 자리에서 열린다
	if k == "eq":
		inv_eq = false
	else:
		inv_bag = false
	if inv_eq or inv_bag:
		_show_inv()
	else:
		close_modal()

## 창이 뜨는 자리. 처음엔 장비 창 왼쪽·가방 창 오른쪽(둘을 나란히 놓고 가운데 맞춘 자리), 끌어 옮겼으면 그 자리 (창을 닫으면 잊는다)
var _pos_main := {}
var _pos_sell := {}
var inv_pos := _pos_main
var inv_top := "bag"   # 마지막에 잡은 창이 위에 온다
var _win_drag := {}
func _win_size(k: String) -> Vector2:
	if k == "stash":
		return _stash_win_size()
	if k == "loot":
		return LOOT_FRAME["size"]
	if k == "sell":
		return SELL_SIZE
	return INV_ROLL if k == "eq" else BAG_U_SIZE
func _win_pos(k: String) -> Vector2:
	if pc_mode and inv_pos.has(k):
		return _win_clamp(inv_pos[k], k)
	var x0 := (size.x - (INV_ROLL.x + 22.0 + BAG_U_SIZE.x)) * 0.5
	if k == "eq":
		return Vector2(x0, (size.y - INV_ROLL.y) * 0.5).round()
	return Vector2(x0 + INV_ROLL.x + 22.0, (size.y - BAG_U_SIZE.y) * 0.5 - (0.0 if pc_mode else 30.0)).round()
func _win_clamp(p: Vector2, k: String) -> Vector2:
	var ws := _win_size(k)
	return Vector2(clampf(p.x, 60.0 - ws.x, size.x - 60.0), clampf(p.y, -8.0, size.y - 60.0))

## 창 윗부분 손잡이: 잡고 끌면 창이 움직인다 (PC만)
func _win_grip(w: Control, k: String, r: Rect2) -> void:
	if not pc_mode:
		return
	var g := Control.new()
	g.position = r.position
	g.size = r.size
	g.mouse_default_cursor_shape = Control.CURSOR_MOVE
	g.gui_input.connect(_win_grip_input.bind(w, k))
	w.add_child(g)
func _win_grip_input(ev: InputEvent, w: Control, k: String) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if (ev as InputEventMouseButton).pressed:
			_win_drag = {"k": k, "off": w.position - (ev as InputEventMouseButton).global_position}
			if inv_top != k:
				inv_top = k
				w.get_parent().move_child(w, -1)
		else:
			_win_drag = {}
	elif ev is InputEventMouseMotion and String(_win_drag.get("k", "")) == k:
		w.position = _win_clamp((ev as InputEventMouseMotion).global_position + (_win_drag["off"] as Vector2), k).round()
		inv_pos[k] = w.position

## 놓은 자리가 창 안인가 (밖이면 버리기)
func _inv_inside(p: Vector2) -> bool:
	if modal == null:
		return false
	if not modal.has_meta("free_layout"):
		return modal.get_global_rect().grow(4.0).has_point(p)
	for c: Node in modal.get_children():
		if c is Control and (c as Control).get_global_rect().grow(4.0).has_point(p):
			return true
	return false

## 장비 창: 펼친 가죽 두루마리 = 장비·룬·능력치
func _inv_roll(eq: Dictionary) -> Control:
	# ── 왼쪽: 펼친 가죽 두루마리 = 장비·룬·능력치 ──
	var roll := Control.new()
	roll.custom_minimum_size = INV_ROLL
	roll.add_child(_tex_rect("ui/inv_roll", INV_ROLL))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	lv.position = Vector2(132, 34)
	lv.size = Vector2(434, 582)   # 갈색 가죽 판은 왼쪽 말린 부분이 더 두껍다
	roll.add_child(lv)
	var hname := String(ModelActor.HERO_NAMES.get(String(Game.p.get("hero", "knight")), "영웅"))
	var head := HBoxContainer.new()
	lv.add_child(head)
	var t1 := Label.new()
	t1.text = "레벨 %d  %s" % [Game.level(), hname]
	t1.add_theme_font_override("font", font_b)
	t1.add_theme_font_size_override("font_size", 17)
	t1.add_theme_color_override("font_color", C_LEATHER_TXT)
	t1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t1)
	# (12-02 17:23 팀장님) 전투력은 맨 처음 방식대로: 제목 줄 오른쪽에 작게
	var powv := int(Game.atk() * 10.0 + Game.defense() * 8.0 + Game.max_hp())
	var t2 := Label.new()
	t2.text = "전투력 %d%s" % [powv, "   ·   쓰러지면 잃음" if Game.in_raid() else ""]
	t2.add_theme_font_size_override("font_size", 13)
	t2.add_theme_color_override("font_color", C_LEATHER_DIM)
	head.add_child(t2)
	var erow := HBoxContainer.new()
	erow.add_theme_constant_override("separation", 22)
	erow.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_child(erow)
	var colL := VBoxContainer.new()
	colL.add_theme_constant_override("separation", 6)
	erow.add_child(colL)
	for sl: String in ["helm", "armor", "gloves"]:
		var sb1 := _slot(eq.get(sl, {}), "equip", String(ItemDB.SLOT_NAMES[sl]), 70.0, Vector2.ZERO, {"kind": "equip", "slot": sl})
		_leather_slot(sb1, eq.get(sl, {}))
		colL.add_child(sb1)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(190, 222)
	erow.add_child(stage)
	var glow := Panel.new()
	glow.add_theme_stylebox_override("panel", _box(Color(1.0, 0.85, 0.6, 0.05), 100, Color(0.85, 0.66, 0.42, 0.2), 0))
	glow.size = Vector2(178, 206)
	glow.position = Vector2(6, 6)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(glow)
	var floor_p := Panel.new()
	floor_p.add_theme_stylebox_override("panel", _box(Color(0.0, 0.0, 0.0, 0.3), 40, Color(0, 0, 0, 0), 0))
	floor_p.size = Vector2(130, 28)
	floor_p.position = Vector2(30, 172)
	floor_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(floor_p)
	var hero := String(Game.p.get("hero", "knight"))
	if ModelActor.available(hero):
		_inv_preview = ModelActor.new()
		_inv_preview.rotation.y = PI * 0.25
		stage.add_child(_inv_preview)
		_inv_preview.setup_model(hero)
		_inv_preview.vp.size = Vector2i(96, 96)
		_inv_preview.quad.visible = false
		_inv_preview.shadow.visible = false
		var ch := TextureRect.new()
		ch.texture = _inv_preview.vp.get_texture()
		ch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ch.size = Vector2(288, 288)
		ch.position = Vector2(-49, -70)
		ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(ch)
	var colR := VBoxContainer.new()
	colR.add_theme_constant_override("separation", 6)
	erow.add_child(colR)
	for sl2: String in ["boots", "ring", "bag"]:
		var sb2 := _slot(eq.get(sl2, {}), "equip", String(ItemDB.SLOT_NAMES[sl2]), 70.0, Vector2.ZERO, {"kind": "equip", "slot": sl2})
		_leather_slot(sb2, eq.get(sl2, {}))
		colR.add_child(sb2)
	# 황혼의 룬 + 「조합식 보기」 (12-02 16:40 팀장님: 조합식은 여기 바로 두지 않고, 눌러서 조합표로 본다)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 10)
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_child(crow)
	var cap := Label.new()
	cap.text = "황혼의 룬  %d / %d칸" % [Game.cells_used("rune"), Game.cells_total("rune")]
	cap.add_theme_font_size_override("font_size", 14)
	cap.add_theme_color_override("font_color", C_LEATHER_TXT)
	cap.tooltip_text = "같은 룬은 두 번째부터 절반 (등은 예외)"
	cap.mouse_filter = Control.MOUSE_FILTER_STOP
	crow.add_child(cap)
	var can_n := 0
	for r0: Dictionary in ItemDB.RECIPES:
		if Game.recipe_can(r0):
			can_n += 1
	var rb := _btn("조합식 보기" + (" · 맞출 수 있음 %d" % can_n if can_n > 0 else ""), func() -> void:
		inv_recipes = true
		_show_inv(), 0)
	rb.custom_minimum_size = Vector2(0, 26)
	rb.add_theme_font_size_override("font_size", 12)
	for stn4: String in ["normal", "hover", "pressed"]:
		rb.add_theme_stylebox_override(stn4, _box(Color(0.2, 0.13, 0.09, 0.9) if stn4 == "normal" else Color(0.32, 0.21, 0.13, 0.98), 6, Color(1.0, 0.82, 0.45) if can_n > 0 else Color(0.62, 0.45, 0.28), 8))
	rb.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5) if can_n > 0 else C_LEATHER_TXT)
	crow.add_child(rb)
	# (12-02 16:47 팀장님) 룬 고리 없이, 8칸 전체를 룬 판 테두리(룬이 새겨진 황혼석 판)로 감싼다
	var rwrap := CenterContainer.new()
	lv.add_child(rwrap)
	var rb_k := 0.2
	var rb_in := Vector2(4.0 * CELL, 2.0 * CELL)
	var rb_m := Vector4(141, 150, 138, 163)   # 그림 테두리 두께 (왼·위·오른·아래, 원본 1288×680)
	var rboard := Control.new()
	rboard.custom_minimum_size = rb_in + Vector2(rb_m.x + rb_m.z, rb_m.y + rb_m.w) * rb_k
	rwrap.add_child(rboard)
	var rtex := Art.tex("ui/inv_runeboard")
	if rtex:
		var np := NinePatchRect.new()
		np.texture = rtex
		np.patch_margin_left = int(rb_m.x)
		np.patch_margin_top = int(rb_m.y)
		np.patch_margin_right = int(rb_m.z)
		np.patch_margin_bottom = int(rb_m.w)
		np.size = rboard.custom_minimum_size / rb_k
		np.scale = Vector2(rb_k, rb_k)
		np.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rboard.add_child(np)
	var rgrid := _grid_canvas("rune")
	rgrid.position = Vector2(rb_m.x, rb_m.y) * rb_k
	rboard.add_child(rgrid)
	var rparts: Array[String] = []
	for rk: String in ItemDB.RUNE_STATS:
		var rv := Game.rune_sum(rk) + Game.recipe_bonus(rk)
		if rv > 0.0:
			var rinf: Dictionary = ItemDB.RUNE_STAT_INFO[rk]
			rparts.append("%s %s" % [String(rinf["label"]), String(rinf["fmt"]) % rv])
	var rcp := Game.rune_recipe()
	var rsum := Label.new()
	rsum.text = _keep_words(("「%s」  " % String(rcp["name"]) if not rcp.is_empty() else "") + ("  ·  ".join(rparts) if not rparts.is_empty() else "룬 효과 없음"))
	rsum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rsum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rsum.add_theme_font_size_override("font_size", 12)
	rsum.add_theme_color_override("font_color", C_LEATHER_DIM)
	lv.add_child(rsum)
	# 능력치: 놋쇠 판 하나 (12-02 17:23 팀장님 — 맨 처음 방식으로 되돌림)
	var plate := PanelContainer.new()
	var pst := StyleBoxTexture.new()
	pst.texture = Art.tex("ui/inv_plate")
	pst.texture_margin_left = 70
	pst.texture_margin_right = 70
	pst.content_margin_left = 26
	pst.content_margin_right = 26
	pst.content_margin_top = 11
	pst.content_margin_bottom = 11
	plate.add_theme_stylebox_override("panel", pst)
	plate.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	lv.add_child(plate)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 0)
	plate.add_child(stats)
	var stat_list: Array = [["공격", int(Game.atk())], ["방어", int(Game.defense())], ["생명", int(Game.max_hp())], ["공격 속도", "+%d%%" % int(Game.aspd_bonus())]]
	for si in stat_list.size():
		if si > 0:
			var dv := ColorRect.new()
			dv.color = Color(0.25, 0.16, 0.06, 0.45)
			dv.custom_minimum_size = Vector2(1, 0)
			stats.add_child(dv)
		var sv2: Array = stat_list[si]
		var sl3 := VBoxContainer.new()
		sl3.add_theme_constant_override("separation", -2)
		sl3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats.add_child(sl3)
		var a1 := Label.new()
		a1.text = String(sv2[0])
		a1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		a1.add_theme_font_size_override("font_size", 11)
		a1.add_theme_color_override("font_color", Color(0.36, 0.25, 0.1))
		sl3.add_child(a1)
		var a2 := Label.new()
		a2.text = str(sv2[1])
		a2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		a2.add_theme_font_override("font", font_b)
		a2.add_theme_font_size_override("font_size", 19)
		a2.add_theme_color_override("font_color", C_BRASS_TXT)
		sl3.add_child(a2)
	# 소울 랜턴: 가죽 판 옆에 세워 둔다
	var lt := _tex_rect("ui/inv_lantern", Vector2(100, 214))
	lt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	lt.position = Vector2(-10, INV_ROLL.y - 196.0)
	roll.add_child(lt)
	# 조합표: 가죽 판 위에 덮어서 보여 준다
	if inv_recipes:
		lv.visible = false
		var rv2 := VBoxContainer.new()
		rv2.add_theme_constant_override("separation", 8)
		rv2.position = Vector2(132, 34)   # (12-02 23:17 팀장님 「왼쪽으로 치우침」) 장비 화면과 같은 자리·폭
		rv2.size = Vector2(434, 582)
		roll.add_child(rv2)
		var rh := HBoxContainer.new()
		rv2.add_child(rh)
		var rt1 := Label.new()
		rt1.text = "룬 조합표"
		rt1.add_theme_font_override("font", font_b)
		rt1.add_theme_font_size_override("font_size", 18)
		rt1.add_theme_color_override("font_color", C_LEATHER_TXT)
		rt1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rh.add_child(rt1)
		var bk := _btn("◀ 장비로 돌아가기", func() -> void:
			inv_recipes = false
			_show_inv(), 0)
		bk.custom_minimum_size = Vector2(0, 30)
		bk.add_theme_font_size_override("font_size", 13)
		for stn5: String in ["normal", "hover", "pressed"]:
			bk.add_theme_stylebox_override(stn5, _box(Color(0.2, 0.13, 0.09, 0.9) if stn5 == "normal" else Color(0.32, 0.21, 0.13, 0.98), 6, Color(0.62, 0.45, 0.28), 8))
		bk.add_theme_color_override("font_color", C_LEATHER_TXT)
		rh.add_child(bk)
		var rt2 := Label.new()
		rt2.text = "룬 판 8칸을 정해진 구성으로 딱 채우면 보너스가 붙습니다. 가방과 판의 룬으로 맞출 수 있으면 「맞추기」가 나옵니다."
		rt2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rt2.add_theme_font_size_override("font_size", 12)
		rt2.add_theme_color_override("font_color", C_LEATHER_DIM)
		rv2.add_child(rt2)
		rv2.add_child(_recipe_list(true))
	_win_grip(roll, "eq", Rect2(96, 8, INV_ROLL.x - 150.0, 54))
	var exb := _x_btn(_inv_close.bind("eq"), 36)
	exb.position = Vector2(INV_ROLL.x - 34.0, 2)
	roll.add_child(exb)
	return roll

## 가방 창: 가방 그림 = 인벤토리
func _inv_bagwin(eq: Dictionary, in_home: bool) -> Control:
	# ── 오른쪽: 가방 그림 = 인벤토리 ──
	var dims: Vector2i = Game._dims("bag")
	var used: int = Game.cells_used("bag")
	# 칸 수·닫기 단추는 가방 그림 위에 얹는다 (자리를 따로 차지하지 않게)
	var hold := Control.new()
	hold.custom_minimum_size = BAG_U_SIZE
	hold.size = BAG_U_SIZE
	hold.add_child(_bag_frame(dims))
	# (12-02 19:59 팀장님: 「가방 이것도 없애 · 칸은 여기 가방 중앙에 숫자로만」) 가죽 이름표 삭제
	# → 덮개 아래 가운데(칸 바로 위 가죽)에 「쓴 칸 / 전체 칸」 숫자만. 꽉 차면 붉게
	var total: int = Game.cells_total("bag")
	var cnt := HBoxContainer.new()
	cnt.add_theme_constant_override("separation", 4)
	cnt.alignment = BoxContainer.ALIGNMENT_CENTER
	cnt.position = Vector2(BAG_U_SIZE.x * 0.5 - 60.0, 88.0)
	cnt.size = Vector2(120, 28)
	cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for cp: Array in [[str(used), 18, Color(1.0, 0.66, 0.5) if used >= total else C_LEATHER_TXT], ["/ %d" % total, 14, Color(0.84, 0.7, 0.52)]]:
		var cl := Label.new()
		cl.text = String(cp[0])
		cl.add_theme_font_override("font", font_b)
		cl.add_theme_font_size_override("font_size", int(cp[1]))
		cl.add_theme_color_override("font_color", cp[2])
		cl.add_theme_color_override("font_shadow_color", Color(0.12, 0.05, 0.03, 0.8))
		cl.add_theme_constant_override("shadow_offset_x", 0)
		cl.add_theme_constant_override("shadow_offset_y", 1)
		cl.size_flags_vertical = Control.SIZE_SHRINK_END
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cnt.add_child(cl)
	hold.add_child(cnt)
	_win_grip(hold, "bag", Rect2(0, 0, BAG_U_SIZE.x - 40.0, 112))
	var xb := _x_btn(_inv_close.bind("bag"), 40)
	xb.position = Vector2(BAG_U_SIZE.x - 34.0, 4)
	hold.add_child(xb)
	# 물약: 가방 앞 놋쇠 판에 새긴 글씨 (12-04 팀장님: 골드 표시 없음 — 금화는 칸 속 물건)
	for pl: Array in [["하급 물약", str(Game.potions("lo")), 54.5], ["중급 물약", str(Game.potions("hi")), 211.0]]:
		var pl_l := Label.new()
		pl_l.text = "%s  %s" % [String(pl[0]), String(pl[1])]
		pl_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pl_l.add_theme_font_override("font", font_b)
		pl_l.add_theme_font_size_override("font_size", 12)
		pl_l.add_theme_color_override("font_color", C_BRASS_TXT)   # 놋쇠 판에 새긴 짙은 갈색 글씨
		pl_l.position = Vector2(float(pl[2]), 412.0)
		pl_l.size = Vector2(84, 30)
		pl_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hold.add_child(pl_l)
	# (12-02 17:52 팀장님) PC는 단추 줄이 없다 (설명 창 아래 조작 표기). 터치 화면만 가방 아래에 단추를 둔다
	if not pc_mode:
		var foot := _inv_foot(eq, in_home)
		foot.custom_minimum_size = Vector2(BAG_FRAME_W, 0)
		foot.position = Vector2((BAG_U_SIZE.x - BAG_FRAME_W) * 0.5, BAG_U_SIZE.y + 8.0)
		hold.add_child(foot)
	return hold

# ───────── 창고 창 = 호두색 나무 궤짝 그림 (12-02 18:07 팀장님 「진행해」) ─────────
## 검은 창·제목 줄·상자 없이 궤짝 그림이 곧 틀. 오른쪽에는 가방 창(_inv_bagwin)이 그대로 뜬다.
## 그림 ui/inv_stash (1069×868, 2배 크기 · 칸 108). 안쪽 빈 자리 (103, 237) 864×490.
## 줄 수에 맞춰 옆 널빤지 가운데(세로 결이라 늘여도 티가 안 남)만 늘인다. 뚜껑·바닥·쇠 모서리는 그대로.
const STASH_TEX := "ui/inv_stash"
const STASH_TEX_SIZE := Vector2(1069, 868)
const STASH_IN := Rect2(103, 237, 864, 490)
const STASH_BAND := Vector2(300, 660)        # 늘이는 띠의 위·아래 (그림 좌표)
const STASH_PLATE_Y := 790.0                 # 아래 이름판 가운데 높이
const STASH_PLATE_X := [342.0, 729.0]        # 왼쪽(칸 수) · 오른쪽(창고 정리) 이름판 가운데
const STASH_VIEW_ROWS := 6                   # 한 번에 보이는 줄 (그 아래는 안쪽 칸만 스크롤)
var _stash_sc: ScrollContainer = null
var _stash_scroll := 0

func _stash_win_size() -> Vector2:
	var view := mini(Game._dims("stash").y, STASH_VIEW_ROWS)
	return Vector2(STASH_TEX_SIZE.x, STASH_TEX_SIZE.y + view * CELL * 2.0 - STASH_IN.size.y) * 0.5

func _show_stash_b() -> void:
	var in_home: bool = main.zone != null and main.zone.zone_id == "village"
	var eq: Dictionary = Game.p["equip"]
	var pc := Control.new()
	pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.set_meta("free_layout", true)
	var sw := _stash_frame(Game._dims("stash"), STASH_VIEW_ROWS)
	var bw := _inv_bagwin(eq, in_home)
	# 처음 자리: 궤짝 왼쪽 · 가방 오른쪽을 나란히 놓고 가운데. PC에서 끌어 옮겼으면 그 자리 (가방 자리는 가방 창(I)과 같이 기억)
	var gap := 22.0
	var x0 := (size.x - (sw.size.x + gap + BAG_U_SIZE.x)) * 0.5
	var sp := Vector2(x0, (size.y - sw.size.y) * 0.5).round()
	var bp := Vector2(x0 + sw.size.x + gap, (size.y - BAG_U_SIZE.y) * 0.5 - (0.0 if pc_mode else 30.0)).round()
	if pc_mode:
		if inv_pos.has("stash"):
			sp = _win_clamp(inv_pos["stash"], "stash")
		if inv_pos.has("bag"):
			bp = _win_clamp(inv_pos["bag"], "bag")
	sw.position = sp
	bw.position = bp
	if inv_top == "stash":
		pc.add_child(bw)
		pc.add_child(sw)
	else:
		pc.add_child(sw)
		pc.add_child(bw)
	# 터치 화면: 단추 줄을 가방 밑이 아니라 화면 아래 가운데로 (창고에서는 단추가 많아 가방 밑에 두면 화면 밖으로 나간다)
	var foot: Control = null
	if not pc_mode and bw.get_child_count() > 0 and bw.get_child(bw.get_child_count() - 1) is PanelContainer:
		foot = bw.get_child(bw.get_child_count() - 1)
		bw.remove_child(foot)
		foot.custom_minimum_size = Vector2.ZERO
		pc.add_child(foot)
	_open_modal(pc, "inventory")
	if not pc_mode:
		var shade := ColorRect.new()
		shade.color = Color(0.03, 0.025, 0.07, 0.62)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(shade)
		move_child(shade, pc.get_index())
		pc.tree_exited.connect(shade.queue_free)
		if foot != null:
			(func() -> void:
				if is_instance_valid(foot):
					foot.reset_size()
					foot.position = Vector2((size.x - foot.size.x) * 0.5, size.y - foot.size.y - 6.0).round()).call_deferred()

func _stash_frame(dims: Vector2i, view_rows: int) -> Control:
	var rows := dims.y
	var view := mini(rows, view_rows)
	var extra := view * CELL * 2.0 - STASH_IN.size.y      # 그림 좌표로 더 늘일 높이
	var box := Control.new()
	box.custom_minimum_size = Vector2(STASH_TEX_SIZE.x, STASH_TEX_SIZE.y + extra) * 0.5
	box.size = box.custom_minimum_size
	var np := NinePatchRect.new()
	np.texture = Art.tex(STASH_TEX)
	np.patch_margin_top = int(STASH_BAND.x)
	np.patch_margin_bottom = int(STASH_TEX_SIZE.y - STASH_BAND.y)
	np.size = Vector2(STASH_TEX_SIZE.x, STASH_TEX_SIZE.y + extra)
	np.scale = Vector2(0.5, 0.5)
	np.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(np)
	var sc := ScrollContainer.new()
	sc.position = STASH_IN.position * 0.5
	sc.size = Vector2(dims.x * CELL + 6.0, view * CELL)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if view < rows else ScrollContainer.SCROLL_MODE_DISABLED
	var vs := sc.get_v_scroll_bar()
	vs.custom_minimum_size = Vector2(5, 0)
	vs.custom_step = CELL   # 휠 한 칸 = 한 줄
	vs.add_theme_stylebox_override("scroll", _box(Color(0.12, 0.11, 0.1, 0.6), 3, Color(0, 0, 0, 0), 0))
	for gk: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		vs.add_theme_stylebox_override(gk, _box(Color(0.62, 0.56, 0.47) if gk == "grabber" else Color(0.82, 0.76, 0.64), 3, Color(0, 0, 0, 0), 0))
	box.add_child(sc)
	sc.add_child(_grid_canvas("stash"))
	_stash_sc = sc
	var plate_y: float = (STASH_PLATE_Y + extra) * 0.5
	# 왼쪽 이름판: 칸 수
	var used: int = Game.cells_used("stash")
	var cnt := Label.new()
	cnt.text = "%d / %d칸" % [used, Game.cells_total("stash")]
	cnt.add_theme_font_override("font", font_b)
	cnt.add_theme_font_size_override("font_size", 15)
	cnt.add_theme_color_override("font_color", Color(1.0, 0.62, 0.42) if used >= Game.cells_total("stash") else Color(0.95, 0.9, 0.78))
	cnt.add_theme_color_override("font_shadow_color", Color(0.05, 0.04, 0.03, 0.85))
	cnt.add_theme_constant_override("shadow_offset_x", 0)
	cnt.add_theme_constant_override("shadow_offset_y", 1)
	cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cnt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cnt.size = Vector2(132, 30)
	cnt.position = Vector2(float(STASH_PLATE_X[0]) * 0.5 - 66.0, plate_y - 15.0)
	cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(cnt)
	# 오른쪽 이름판: 「창고 정리」 (이름판 자체가 단추)
	var tb := Button.new()
	tb.text = "창고 정리"
	tb.flat = true
	tb.focus_mode = Control.FOCUS_NONE
	tb.add_theme_font_override("font", font_b)
	tb.add_theme_font_size_override("font_size", 15)
	tb.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
	tb.add_theme_color_override("font_hover_color", Color(1.0, 0.86, 0.5))
	tb.add_theme_color_override("font_pressed_color", Color(0.8, 0.74, 0.62))
	for sk: String in ["normal", "pressed", "focus"]:
		tb.add_theme_stylebox_override(sk, StyleBoxEmpty.new())
	tb.add_theme_stylebox_override("hover", _box(Color(1, 0.95, 0.82, 0.14), 4, Color(0, 0, 0, 0), 0))
	tb.size = Vector2(132, 30)
	tb.position = Vector2(float(STASH_PLATE_X[1]) * 0.5 - 66.0, plate_y - 15.0)
	tb.pressed.connect(_tidy_stash)
	box.add_child(tb)
	if view < rows:
		# 아래에 가려진 줄 안내 「▼ ○줄 더」
		var more := Label.new()
		more.add_theme_font_override("font", font_b)
		more.add_theme_font_size_override("font_size", 13)
		more.add_theme_color_override("font_color", Color(0.92, 0.89, 0.82))
		more.add_theme_stylebox_override("normal", _box(Color(0.08, 0.075, 0.07, 0.92), 11, Color(0.45, 0.42, 0.37), 0))
		more.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(more)
		var upd := func(v: float) -> void:
			_stash_scroll = int(v)
			var left := rows - view - int(roundf(v / CELL))
			more.visible = left > 0
			more.text = "   ▼ %d줄 더   " % left
			more.reset_size()
			more.position = Vector2(sc.position.x + (dims.x * CELL - more.size.x) * 0.5, sc.position.y + view * CELL - more.size.y - 4.0)
		# 다시 그려도 보던 줄 그대로: 기억한 자리를 먼저 읽고(아래 upd 가 0으로 덮기 전에), 칸판이 자리 잡은 다음 되돌린다
		var keep := clampi(_stash_scroll, 0, int((rows - view) * CELL))
		vs.value_changed.connect(upd)
		upd.call(float(keep))
		(func() -> void:
			if is_instance_valid(sc):
				sc.scroll_vertical = keep
				upd.call(float(keep))).call_deferred()
		# 휠 한 칸 = 정확히 한 줄 (기본 휠은 보이는 높이의 1/8씩이라 줄에 안 맞는다)
		sc.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
				var bi := (ev as InputEventMouseButton).button_index
				if bi == MOUSE_BUTTON_WHEEL_DOWN or bi == MOUSE_BUTTON_WHEEL_UP:
					sc.scroll_vertical = clampi(int(roundf(sc.scroll_vertical / CELL)) + (1 if bi == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, rows - view) * int(CELL)
					sc.accept_event())
	else:
		_stash_scroll = 0
	# 뚜껑을 잡고 끌면 창이 움직인다 (PC만)
	_win_grip(box, "stash", Rect2(0, 0, box.size.x, STASH_IN.position.y * 0.5 - 6.0))
	# (12-02 19:59 팀장님: 「창고도 x 버튼 나오게」) 뚜껑 오른쪽 위에 둥근 닫기 단추 — 누르면 창고(와 같이 뜬 가방·판매대)를 닫는다
	var sxb := _x_btn(close_modal, 40)
	sxb.position = Vector2(box.size.x - 38.0, 22)
	box.add_child(sxb)
	return box

## 물건을 끌고 창고 위·아래 끝에 가면 저절로 넘어간다 (가방과 같은 규칙)
func _stash_drag_scroll(delta: float) -> void:
	if not is_instance_valid(_stash_sc) or not _stash_sc.is_visible_in_tree() or not get_viewport().gui_is_dragging():
		return
	var m := _stash_sc.get_local_mouse_position()
	if m.x < -10.0 or m.x > _stash_sc.size.x + 10.0:
		return
	if m.y < 26.0 and m.y > -40.0:
		_stash_sc.scroll_vertical -= int(420.0 * delta)
	elif m.y > _stash_sc.size.y - 26.0 and m.y < _stash_sc.size.y + 40.0:
		_stash_sc.scroll_vertical += int(420.0 * delta)

func _tidy_stash() -> void:
	Game.tidy("stash")
	main.sfx.play("place", -2.0)
	add_log("창고를 정리했습니다. (같은 재료는 묶고, 큰 것부터 채움)", Color(0.8, 0.9, 1.0))
	_show_inv()

func _sell_valuables() -> void:
	var g := Game.sell_valuables()
	if g > 0:
		main.sfx.play("sell")
		add_log("귀중품을 모두 팔아 %d 골드를 받았습니다." % g, Color(1.0, 0.85, 0.4))
	_show_inv()

func _sell_junk() -> void:
	var g := Game.sell_valuables(true)
	if g > 0:
		main.sfx.play("sell")
		add_log("잡동사니를 모두 팔아 %d 골드를 받았습니다." % g, Color(1.0, 0.85, 0.4))
	_show_inv()

func _select_item(uid: int, src := "bag") -> void:
	sel_uid = uid
	sel_src = src
	_show_inv()

func _inv_act(what: String) -> void:
	match what:
		"to_stash": Game.to_stash(sel_uid)
		"from_stash": Game.from_stash(sel_uid)
		"sell_stash": Game.sell_stash(sel_uid)
		"discard": Game.discard(sel_uid)
		"take_loot": Game.take_loot(sel_uid)
		"leave_loot": Game.leave_loot(sel_uid)
		"unequip": Game.unequip(sel_uid)
		"unrune": Game.unrune(sel_uid, "stash" if inv_mode == "stash" else "bag")
		"to_sell": Game.to_sell(sel_uid, sel_src)
		"from_sell": Game.from_sell(sel_uid)
	sel_uid = -1
	_show_inv()

func _find_any(uid: int, src: String) -> Dictionary:
	for o: Dictionary in Game._list(src):
		if int(o["uid"]) == uid:
			return o
	return {}

func _equip_sel() -> void:
	Game.equip(sel_uid, sel_src if sel_src in ["bag", "stash", "loot"] else "bag")
	sel_uid = -1
	_show_inv()

func _sell_sel() -> void:
	Game.sell(sel_uid)
	sel_uid = -1
	_show_inv()

var _c_name: LineEdit
var _c_gender := 0
var _c_hero := -1
var _c_preview: ModelActor
var _c_hair := 0

var _c_pose := 0

# ───────── 메뉴 · 설정 · 타이틀 ─────────
func _ask_give_up() -> void:
	show_dialog("포기하고 탈출", "정말 포기할까요?\n\n들고 간 장비·가방 속 물건·물약·이번 판 영혼을 모두 잃고\n보상 없이 은신처로 돌아갑니다. (창고는 그대로, 메인 경험치는 깎이지 않음)", [["포기하고 돌아가기", Callable(main, "give_up")], ["계속 탐험", Callable()]])

func show_menu() -> void:
	if main.player == null or main.player.dead:
		return
	var pv := _panel("메뉴", 380, true)
	var vb: VBoxContainer = pv[1]
	var go_on := _btn("계속하기", close_modal)
	HudSkin.brass_style(self, go_on, 19, 18, 9, 8)   # 창마다 가장 중요한 단추 하나만 놋쇠
	vb.add_child(go_on)
	vb.add_child(_btn("가방 · 장비%s" % ("   I" if pc_mode else ""), show_inventory))
	vb.add_child(_btn("능력 (포인트 %d)" % Game.skill_points(), show_skills))
	vb.add_child(_btn("직업 기술 설명%s" % ("   K" if pc_mode else ""), show_job_skills))
	vb.add_child(_btn("전체 화면 끄기   Alt+Enter" if fs_is() else "전체 화면   Alt+Enter", func() -> void:
		fs_set(not fs_is())
		show_menu.call_deferred()))
	vb.add_child(_btn("설정", show_settings.bind(show_menu)))
	var dbb := _btn("디버그 패널 열기  (F2)" if Game.debug_on else "디버그 모드", open_debug_panel if Game.debug_on else show_debug_pw)
	dbb.add_theme_color_override("font_color", Color(1.0, 0.7, 0.45) if Game.debug_on else HudSkin.PAN_DIM)
	vb.add_child(dbb)
	if Game.in_raid():
		var gb := _btn("포기하고 탈출", _ask_give_up)
		gb.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))
		vb.add_child(gb)
	vb.add_child(_btn("타이틀 화면으로", _to_title))
	var info := Label.new()
	info.text = "진행 상황은 자동으로 저장됩니다."
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", HudSkin.PAN_DIM)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(info)
	_open_modal(pv[0], "menu")

# ───────── 직업 기술 설명 (K) ─────────
func show_job_skills() -> void:
	if main.player == null:
		return
	if modal_kind == "jobskills":
		close_modal()
		return
	if modal != null:
		return
	var p: Player = main.player
	var hero := String(Game.p.get("hero", "knight"))
	var pv := _panel("직업 기술  ·  %s" % String(ModelActor.HERO_NAMES.get(hero, "영웅")), 1000, true)
	var vb: VBoxContainer = pv[1]
	vb.add_theme_constant_override("separation", 8)
	var sub := Label.new()
	sub.text = "칼과 방패의 검사 기술 (지금은 모든 영웅이 같은 기술을 씁니다)"
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", HudSkin.PAN_DIM)
	vb.add_child(sub)
	var haste := Game.cd_mult()
	var rows: Array = [
		["", "A · 클릭", "기본 공격", "", "3번 이어 치는 연속 베기. 세 번째는 크게 내려쳐 1.7배 피해를 주고 잠깐 기절시킨다.\n맞힐 때마다 검기 구슬이 조금씩 찬다."],
	]
	var keys := ["Q", "W", "E", "R"]
	var long: Array = [
		"앞쪽을 크게 베어 2배 피해. 맞은 적은 잠깐 기절한다.",
		"앞으로 돌진하며 부딪친 적을 기절시킨다. 돌진하는 동안은 맞지 않는다.",
		"제자리에서 한 바퀴 베어 주변 모든 적에게 1.5배 피해.",
		"6초 동안 공격력 +30%. 외치는 순간 주변 적을 밀쳐 낸다.",
	]
	if p.is_mage():   # 마법사 전용 기술 (황혼의 룬 술사)
		rows[0] = ["", "A · 클릭", "기본 공격", "", "손끝에서 작은 룬 조각을 쏜다. 사거리 7.5 · 1.0 / 1.0 / 1.4배.\n맞힐 때마다 황혼의 룬이 조금씩 찬다."]
		long = [
			"룬 파편 3개를 차례로 쏜다. 하나에 0.8배 · 사거리 10.\n낙인 있는 적을 맞히면 낙인이 터지며(1.2배) 주변 낙인으로 튄다.",
			"룬 구체를 던져 0.8배 + 낙인 6초. 3.2 안의 적에게 낙인이 번진다.\n이미 낙인이 있었으면 5.5까지 번지고 번질 때 0.4배.",
			"마우스 쪽으로 항상 7m 순간이동(벽이 있으면 벽 앞까지).\n지나간 길이 찢어지며 길 위의 적에게 균열 피해 1.2배.",
			"땅에 마법진(반지름 4.2)이 열리고 1초 뒤 빛기둥.\n3.5배 · 기절 0.8초. 안의 낙인은 전부 터진다(+1.2배).",
		]
	var sks := p.skill_list()
	for i in 4:
		rows.append([("icons/mage_skill_%d" if p.is_mage() else "icons/skill_%d") % i, keys[i], String(sks[i]["name"]), "재사용 %.1f초" % (float(sks[i]["cd"]) * haste), long[i]])

	if p.is_mage():
		rows.append(["icons/mage_skill_awaken", "D", "황혼의 룬 · 룬 해방", "룬 %d / 3" % int(p.orbs), "기술을 맞히면 룬 조각이 차서 몸 둘레를 돈다(최대 3개).\n룬 1개: 다음 기술 하나가 1.5배로 강해진다(룬 파편 5개·관통, 범위 넓어짐).\n룬 3개: 「황혼의 룬 해방」 10초 — 공격력 +30%, 모든 기술 강화, 평타가 세 갈래로."])
	else:
		rows.append(["icons/skill_awaken", "D", "검기 구슬 · 검신 각성", "구슬 %d / 3" % int(p.orbs), "구슬 1개: 다음 기술 하나가 1.5배로 강해진다.\n구슬 3개: 「검신 각성」 10초 — 공격력 +30%, 모든 공격이 검기를 날리고, 끝날 때 크게 폭발한다."])
	rows.append(["icons/skill_potion", "1 · 2", "치유 물약", "하급 %d · 중급 %d" % [Game.potions("lo"), Game.potions("hi")], "10초 동안 최대 생명의 하급 %.1f%% · 중급 %.1f%%를 나눠 회복한다 (맞아도 안 끊김). 대기 60초 공용.\n2(또는 단추 옆 딱지)로 하급·중급을 바꾼다. 물약은 은신처 연금술사가 재료로 만든다." % [15.0 * Game.potion_heal_mult(), 25.0 * Game.potion_heal_mult()]])
	var grid := GridContainer.new()   # 두 줄로 놓아 한 화면에 다 들어오게
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	for r: Array in rows:
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_theme_stylebox_override("panel", _box(Color(0.04, 0.05, 0.07, 0.42), 7, Color(HudSkin.BRASS_LINE, 0.28), 10))   # 돌에 얕게 판 칸
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		pc.add_child(hb)
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(44, 44)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.texture = Art.tex(String(r[0])) if String(r[0]) != "" else null
		hb.add_child(ic)
		var kl := Label.new()
		kl.text = String(r[1])
		kl.custom_minimum_size = Vector2(64, 0)
		kl.add_theme_font_override("font", font_b)
		kl.add_theme_font_size_override("font_size", 15)
		kl.add_theme_color_override("font_color", C_PRICE)
		kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(kl)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 1)
		hb.add_child(tv)
		var nl := Label.new()
		nl.text = String(r[2]) + ("      " + String(r[3]) if String(r[3]) != "" else "")
		nl.add_theme_font_override("font", font_b)
		nl.add_theme_font_size_override("font_size", 16)
		tv.add_child(nl)
		var dl := Label.new()
		dl.text = String(r[4])
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(330, 0)
		dl.add_theme_font_size_override("font_size", 13)
		dl.add_theme_constant_override("line_spacing", 2)
		dl.add_theme_color_override("font_color", Color(0.78, 0.77, 0.76))
		tv.add_child(dl)
		grid.add_child(pc)
	var cl := _btn("닫기%s" % ("   K" if pc_mode else ""), close_modal)
	cl.custom_minimum_size = Vector2(0, 42)
	vb.add_child(cl)
	_open_modal(pv[0], "jobskills")

func _to_title() -> void:
	Game.save()
	main.auto_hunt = false
	show_title()

func _toggle_row(parent: Control, label: String, key: String) -> void:
	var hb := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(l)
	var on := bool(Game.settings.get(key, false))
	var b := _btn("켜짐" if on else "꺼짐", _toggle_setting.bind(key), 110)
	b.custom_minimum_size = Vector2(110, 40)
	HudSkin.toggle_style(self, b, on)   # 켜짐 = 놋쇠 판, 꺼짐 = 돌에 판 홈
	hb.add_child(b)
	parent.add_child(hb)

func _toggle_setting(key: String) -> void:
	Game.settings[key] = not bool(Game.settings.get(key, false))
	Game.save_settings()
	if key == "guide":
		show_guide = bool(Game.settings["guide"])
	if key == "hq":
		main.apply_quality()
	show_settings(_settings_back)

func show_settings(back := Callable()) -> void:
	_settings_back = back
	var pv := _panel("설정", 460, true)
	var vb: VBoxContainer = pv[1]
	_bgm_row(vb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	var l := Label.new()
	l.text = "효과음 크기"
	l.custom_minimum_size = Vector2(120, 0)
	hb.add_child(l)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = float(Game.settings.get("sfx", 0.8))
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.custom_minimum_size = Vector2(200, 28)
	var pct := Label.new()
	pct.text = "%d%%" % int(sl.value * 100.0)
	pct.custom_minimum_size = Vector2(56, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sl.value_changed.connect(_sfx_changed.bind(pct))
	sl.drag_ended.connect(_sfx_done)
	hb.add_child(sl)
	hb.add_child(pct)
	vb.add_child(hb)
	_toggle_row(vb, "화면 흔들림", "shake")
	_toggle_row(vb, "타격 멈춤 (때릴 때 아주 잠깐 느려짐)", "hitstop")
	_toggle_row(vb, "머리 위 생명바", "mini_hp")
	if bool(Game.settings.get("mini_hp", true)):
		var ahb := HBoxContainer.new()
		ahb.add_theme_constant_override("separation", 14)
		var al := Label.new()
		al.text = "생명바 진하기"
		al.custom_minimum_size = Vector2(120, 0)
		ahb.add_child(al)
		var asl := HSlider.new()
		asl.min_value = 0.1
		asl.max_value = 1.0
		asl.step = 0.05
		asl.value = float(Game.settings.get("mini_hp_alpha", 0.85))
		asl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		asl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		asl.custom_minimum_size = Vector2(200, 28)
		var apct := Label.new()
		apct.text = "%d%%" % int(roundf(asl.value * 100.0))
		apct.custom_minimum_size = Vector2(56, 0)
		apct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		asl.value_changed.connect(_mini_hp_alpha_changed.bind(apct))
		asl.drag_ended.connect(func(_c: bool) -> void: Game.save_settings())
		ahb.add_child(asl)
		ahb.add_child(apct)
		vb.add_child(ahb)
	_toggle_row(vb, "고화질 (느리면 끄기)", "hq")
	_toggle_row(vb, "초당 화면 수 표시", "fps")
	if pc_mode:
		_toggle_row(vb, "조작 안내 표시", "guide")
		_toggle_row(vb, "일반 시전 (범위 보고 클릭)", "normal_cast")
	if not (OS.has_feature("web") or OS.has_feature("mobile")):
		_toggle_row(vb, "전체 화면", "fullscreen")
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 4)
	vb.add_child(sp)
	vb.add_child(_btn("닫기", _settings_close))
	_open_modal(pv[0], "settings")

func _sfx_changed(v: float, pct: Label) -> void:
	Game.settings["sfx"] = v
	pct.text = "%d%%" % int(v * 100.0)

func _mini_hp_alpha_changed(v: float, pct: Label) -> void:
	Game.settings["mini_hp_alpha"] = v
	pct.text = "%d%%" % int(roundf(v * 100.0))
	queue_redraw()

func _sfx_done(_changed: bool) -> void:
	Game.save_settings()
	main.sfx.play("coin")

## 설정의 「배경 음악 크기」 줄 (효과음 줄과 같은 모양)
func _bgm_row(vb: VBoxContainer) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	var l := Label.new()
	l.text = "배경 음악 크기"
	l.custom_minimum_size = Vector2(120, 0)
	hb.add_child(l)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = float(Game.settings.get("bgm", 0.6))
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.custom_minimum_size = Vector2(200, 28)
	var pct := Label.new()
	pct.text = "%d%%" % int(roundf(sl.value * 100.0))
	pct.custom_minimum_size = Vector2(56, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sl.value_changed.connect(func(v: float) -> void:
		Game.settings["bgm"] = v
		pct.text = "%d%%" % int(roundf(v * 100.0)))
	sl.drag_ended.connect(func(_c: bool) -> void: Game.save_settings())
	hb.add_child(sl)
	hb.add_child(pct)
	vb.add_child(hb)

func _settings_close() -> void:
	Game.save_settings()
	if _settings_back.is_valid():
		_settings_back.call()
	else:
		close_modal()

func show_title() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bgt := Art.tex("ui/bg_create")
	if bgt == null:
		bgt = Art.tex("ui/bg_title")
	if bgt:
		root.add_child(_cover_img(bgt))
	var shade := TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.03, 0.05, 0.86))
	grad.set_color(1, Color(0.02, 0.03, 0.05, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0.5)
	gt.fill_to = Vector2(0.62, 0.5)
	shade.texture = gt
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.position.x = 84
	col.add_theme_constant_override("separation", 12)
	root.add_child(col)
	var small := Label.new()
	small.text = "황혼의 요새를 털고, 살아서 돌아오라"
	small.add_theme_font_size_override("font_size", 17)
	small.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	col.add_child(small)
	var logo := Label.new()
	logo.text = "RAIDERS OF DUSKHOLD"
	logo.add_theme_font_override("font", font_b)
	logo.add_theme_font_size_override("font_size", 76)
	logo.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	logo.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	logo.add_theme_constant_override("outline_size", 10)
	col.add_child(logo)
	var kr := Label.new()
	kr.text = "레이더스 오브 더스크홀드"
	kr.add_theme_font_size_override("font_size", 28)
	kr.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95))
	col.add_child(kr)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 34)
	col.add_child(gap)
	if Game.has_character:
		var cont := _btn("이어하기   레벨 %d" % Game.level(), func() -> void:
			close_modal(), 340)   # (12-04 팀장님) 자동 전체 화면 없음 — 전체 화면은 「전체 화면」 단추·Alt+Enter로만
		cont.add_theme_font_override("font", font_b)
		cont.add_theme_font_size_override("font_size", 22)
		cont.custom_minimum_size = Vector2(340, 60)
		_pill(cont, true, 30)
		col.add_child(cont)
	var newb := _btn("새로 시작", func() -> void:
		_title_new(), 340)
	newb.custom_minimum_size = Vector2(340, 52)
	_pill(newb, not Game.has_character, 26)
	col.add_child(newb)
	var fsb := _btn("전체 화면 끄기" if fs_is() else "전체 화면", func() -> void:
		fs_set(not fs_is())
		show_title.call_deferred(), 340)
	fsb.custom_minimum_size = Vector2(340, 52)
	_pill(fsb, false, 26)
	col.add_child(fsb)
	var setb := _btn("설정", show_settings.bind(show_title), 340)
	setb.custom_minimum_size = Vector2(340, 52)
	_pill(setb, false, 26)
	col.add_child(setb)
	if not (OS.has_feature("web") or OS.has_feature("mobile")):
		var quitb := _btn("게임 종료", _quit_game, 340)
		quitb.custom_minimum_size = Vector2(340, 52)
		_pill(quitb, false, 26)
		col.add_child(quitb)
	var ver := Label.new()
	ver.text = "시험판 0.3"
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.position -= Vector2(24, 16)
	ver.add_theme_font_size_override("font_size", 14)
	ver.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	root.add_child(ver)
	# 단추는 글씨 폭만큼만 (긴 제목 따라 늘어나지 않게)
	for c in col.get_children():
		if c is Button:
			(c as Button).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			(c as Button).custom_minimum_size.x = maxf((c as Button).custom_minimum_size.x, 380.0)
	_open_modal(root, "title")

# ───────── 전체 화면 (12-02 팀장님: 웹에서도 주소창·북마크 없이 게임만) ─────────
## 웹에서는 단추를 누르는 순간에만 전체 화면이 허락된다. (12-04 팀장님) 「이어하기」「새로 시작」은 더 이상 자동으로 켜지 않음 — 「전체 화면」 단추·Alt+Enter로만
func fs_is() -> bool:
	var m := DisplayServer.window_get_mode()
	return m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

func fs_set(on: bool) -> void:
	if OS.has_feature("editor") or DisplayServer.get_name() == "headless":
		return
	if on and not fs_is():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not on and fs_is():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _title_new() -> void:
	if Game.has_character:
		show_dialog("새로 시작", "지금 기록(레벨 %d · 창고 · 골드)은 지워지고 처음부터 다시 시작합니다.\n계속할까요?" % Game.level(), [
			["새로 시작한다", _new_game],
			["취소", show_title],
		])
	else:
		_new_game()

func _new_game() -> void:
	close_modal()
	Game.new_character("모험가", "knight", 0)
	_c_hero = -1
	main.start_game()
	add_log("은신처에 도착했습니다. 북쪽 미궁 문 · 황야 문에서 영웅을 골라 출격하세요.", C_BLUE)

func _quit_game() -> void:
	Game.save()
	get_tree().quit()

func _section(parent: Control, title: String) -> void:
	var l := Label.new()
	l.text = title
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font_b)
	l.add_theme_font_size_override("font_size", 19)
	parent.add_child(l)
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.28)
	line.custom_minimum_size = Vector2(0, 1)
	parent.add_child(line)

func _side_panel(w: float) -> Array:
	var pc := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.06, 0.09, 0.62)
	st.set_corner_radius_all(10)
	st.set_content_margin_all(20)
	pc.add_theme_stylebox_override("panel", st)
	pc.custom_minimum_size = Vector2(w, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	pc.add_child(vb)
	return [pc, vb]

func _pill(b: Button, selected: bool, radius := 24) -> void:
	for stn: String in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(radius)
		sb.bg_color = Color(0.2, 0.42, 0.62, 0.95) if selected else Color(0.1, 0.12, 0.16, 0.9)
		if stn == "hover" and not selected:
			sb.bg_color = Color(0.16, 0.2, 0.27, 0.95)
		if stn == "disabled":
			sb.bg_color = Color(0.08, 0.09, 0.12, 0.7)
		sb.border_color = Color(0.75, 0.9, 1.0) if selected else Color(1, 1, 1, 0.22)
		sb.set_border_width_all(1)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		b.add_theme_stylebox_override(stn, sb)

var _pick_map := "dungeon"

## 출격 전 영웅 고르기 (롤의 픽 화면 느낌): 아래 줄에서 고르고, 가운데 크게 보고, 「출격」
func show_pick(map_id := "dungeon") -> void:
	_pick_map = map_id
	if _c_hero < 0:
		_c_hero = maxi(0, ModelActor.HEROES.find(String(Game.p.get("hero", "knight"))))
	var info: Dictionary = main.RAID_INFO[map_id]
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bgt := Art.tex("ui/bg_dungeon")
	if bgt:
		var im := _cover_img(bgt)
		im.modulate = Color(0.5, 0.52, 0.6)
		root.add_child(im)
	var solid := ColorRect.new()
	solid.color = Color(0.05, 0.06, 0.09, 0.72 if bgt else 1.0)
	solid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(solid)
	var title := Label.new()
	title.text = "영웅을 고르세요"
	title.position = Vector2(48, 30)
	title.add_theme_font_override("font", font_b)
	title.add_theme_font_size_override("font_size", 34)
	root.add_child(title)
	var sub2 := Label.new()
	sub2.text = "출격  ·  %s" % String(info["name"])
	sub2.position = Vector2(50, 76)
	sub2.add_theme_font_size_override("font_size", 16)
	sub2.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	root.add_child(sub2)

	var hero: String = ModelActor.HEROES[_c_hero % ModelActor.HEROES.size()]
	# 가운데: 고른 영웅 크게
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	root.add_child(stage)
	var glow := Panel.new()
	var gs0 := StyleBoxFlat.new()
	gs0.bg_color = Color(0.45, 0.75, 1.0, 0.12)
	gs0.set_corner_radius_all(60)
	glow.add_theme_stylebox_override("panel", gs0)
	glow.size = Vector2(250, 56)
	glow.position = Vector2(-125, 58)
	stage.add_child(glow)
	if ModelActor.available(hero):
		_c_preview = ModelActor.new()
		_c_preview.rotation.y = PI * 0.25
		stage.add_child(_c_preview)
		_c_preview.setup_model(hero)
		_c_preview.vp.size = Vector2i(120, 120)
		_c_preview.quad.visible = false
		_c_preview.shadow.visible = false
		var ch := TextureRect.new()
		ch.texture = _c_preview.vp.get_texture()
		ch.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ch.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ch.size = Vector2(480, 480)
		ch.position = Vector2(-240, -350)
		ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(ch)
	var pose_b := _btn("동작 보기", _next_pose, 120)
	pose_b.custom_minimum_size = Vector2(120, 38)
	pose_b.add_theme_font_size_override("font_size", 15)
	_pill(pose_b, false, 19)
	pose_b.position = Vector2(-126, 124)
	stage.add_child(pose_b)
	var turn_b := _btn("돌려 보기", _turn_preview, 120)
	turn_b.custom_minimum_size = Vector2(120, 38)
	turn_b.add_theme_font_size_override("font_size", 15)
	_pill(turn_b, false, 19)
	turn_b.position = Vector2(6, 124)
	stage.add_child(turn_b)

	# 왼쪽: 영웅 소개 (크게)
	var desc := {
		"knight": ["기사", "방패의 수호자", "칼과 방패의 기본기.\n막고 버티며 싸우는 정석형."],
		"barbarian": ["바바리안", "피에 굶주린 도끼", "도끼를 휘두르는 힘의 전사.\n맞으면서 더 세게 친다."],
		"rogue": ["도적", "그림자 칼잡이", "두 자루 단검의 날쌘 사냥꾼.\n치고 빠지기가 특기."],
		"mage": ["마법사", "별을 읽는 자", "지팡이와 마법의 학자.\n멀리서 몰아치는 힘."],
	}
	var d: Array = desc.get(hero, ["영웅", "", ""])
	var lcol := VBoxContainer.new()
	lcol.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	lcol.grow_vertical = Control.GROW_DIRECTION_BOTH
	lcol.position = Vector2(64, -40)
	lcol.add_theme_constant_override("separation", 4)
	root.add_child(lcol)
	var e1 := Label.new()
	e1.text = String(d[1])
	e1.add_theme_font_size_override("font_size", 17)
	e1.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
	lcol.add_child(e1)
	var e2 := Label.new()
	e2.text = String(d[0])
	e2.add_theme_font_override("font", font_b)
	e2.add_theme_font_size_override("font_size", 64)
	lcol.add_child(e2)
	var e3 := Label.new()
	e3.text = String(d[2])
	e3.add_theme_font_size_override("font_size", 17)
	e3.add_theme_constant_override("line_spacing", 5)
	e3.add_theme_color_override("font_color", Color(0.82, 0.85, 0.92))
	lcol.add_child(e3)
	var e4 := Label.new()
	e4.text = "\n고유 기술은 준비 중 (지금은 모두 같은 기술)"
	e4.add_theme_font_size_override("font_size", 13)
	e4.add_theme_color_override("font_color", C_DIM)
	lcol.add_child(e4)

	# 오른쪽: 이번 출격 정보
	var rp := _side_panel(300)
	var rpc: PanelContainer = rp[0]
	var rvb: VBoxContainer = rp[1]
	rpc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	rpc.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	rpc.grow_vertical = Control.GROW_DIRECTION_BOTH
	rpc.position += Vector2(-56, -40)
	root.add_child(rpc)
	_section(rvb, String(info["name"]))
	var eq: Dictionary = Game.p["equip"]
	var il := Label.new()
	il.text = "%s\n\n들고 가는 것\n장비 %d개 · 가방 %d/%d칸 (금화 %d) · 물약 %s\n\n쓰러지면 들고 간 것은 모두 잃습니다." % [info["desc"], eq.size(), Game.cells_used("bag"), Game.cells_total("bag"), Game.count_in("bag", ItemDB.GOLD_BASE), "하급 %d · 중급 %d" % [Game.potions("lo"), Game.potions("hi")]]
	il.add_theme_font_size_override("font_size", 15)
	il.add_theme_constant_override("line_spacing", 4)
	il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	il.custom_minimum_size = Vector2(260, 0)
	rvb.add_child(il)
	# 출격 보상 배율
	_section(rvb, "보상 배율")
	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 6)
	rvb.add_child(rrow)
	var ri: int = Game.risk_i()
	for i in Game.RISKS.size():
		var rk: Dictionary = Game.RISKS[i]
		var kk := float(rk["k"])
		var rbn := _btn("×%s" % (str(int(kk)) if is_equal_approx(kk, roundf(kk)) else str(kk)), _set_risk.bind(i), 0)
		rbn.custom_minimum_size = Vector2(62, 38)
		rbn.add_theme_font_size_override("font_size", 15)
		_pill(rbn, i == ri, 8)
		rrow.add_child(rbn)
	var rl := Label.new()
	var rsel: Dictionary = Game.RISKS[ri]
	var rk2 := float(rsel["k"])
	rl.text = "%s  ·  %s" % [String(rsel["name"]), String(rsel["desc"])] + ("\n골드 · 경험치 %d%%  ·  귀중품 · 희귀 장비 더 잘 나옴" % int(roundf((1.0 + 0.5 * (rk2 - 1.0)) * 100.0)) if rk2 > 1.0 else "\n배율을 올리면 몬스터가 세지는 대신\n좋은 물건·귀중품이 더 잘 나옵니다.")
	rl.add_theme_font_size_override("font_size", 14)
	rl.add_theme_constant_override("line_spacing", 3)
	rl.add_theme_color_override("font_color", Color(1.0, 0.75, 0.45) if rk2 > 1.0 else Color(0.8, 0.84, 0.92))
	rvb.add_child(rl)
	# (12-02 23:41 팀장님) 시작 층: 5층 무덤지기를 쓰러뜨린 적이 있으면 6층부터 바로 들어갈 수 있다
	if _pick_map == "dungeon" and not Game.F1_REWORK:   # (12-04) 황야는 층이 없다 · 1층 다시 만드는 동안은 1층만
		_section(rvb, "시작 층")
		var frow := HBoxContainer.new()
		frow.add_theme_constant_override("separation", 6)
		rvb.add_child(frow)
		var s6 := Game.gate_cleared() and bool(Game.p.get("start6", false))
		for fi in 2:
			var fb := _btn("1층부터" if fi == 0 else "6층부터", _set_start6.bind(fi == 1), 0)
			fb.custom_minimum_size = Vector2(98, 38)
			fb.add_theme_font_size_override("font_size", 15)
			_pill(fb, (fi == 1) == s6, 8)
			if fi == 1 and not Game.gate_cleared():
				fb.disabled = true
				fb.tooltip_text = "5층 무덤지기를 쓰러뜨리면 열립니다"
			frow.add_child(fb)
		var fl := Label.new()
		fl.text = "5층 무덤지기를 쓰러뜨려 봉인을 풀면\n6층부터 바로 시작할 수 있습니다." if not Game.gate_cleared() else ("6층부터 · 몬스터가 훨씬 강합니다 (×%s)" % str(Game.depth_k(6)) if s6 else "1층부터 차근차근 내려갑니다.")
		fl.add_theme_font_size_override("font_size", 14)
		fl.add_theme_color_override("font_color", Color(1.0, 0.75, 0.45) if s6 else Color(0.8, 0.84, 0.92))
		rvb.add_child(fl)
	var warn := Label.new()
	warn.text = "쓰러지면 들고 간 것과\n이번 경험치를 잃습니다."
	warn.add_theme_font_size_override("font_size", 14)
	warn.add_theme_color_override("font_color", Color(1.0, 0.65, 0.55))
	rvb.add_child(warn)

	# 아래: 영웅 줄 + 출격
	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.position.y -= 30
	bottom.add_theme_constant_override("separation", 14)
	root.add_child(bottom)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	bottom.add_child(row)
	for i in ModelActor.HEROES.size():
		var hn: String = ModelActor.HEROES[i]
		var hb2 := _btn(String(ModelActor.HERO_NAMES[hn]), _set_hero.bind(i), 136)
		hb2.custom_minimum_size = Vector2(136, 50)
		_pill(hb2, i == _c_hero, 10)
		row.add_child(hb2)
	var go := _btn("출  격", _pick_go, 320)
	go.custom_minimum_size = Vector2(320, 60)
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.add_theme_font_override("font", font_b)
	go.add_theme_font_size_override("font_size", 26)
	for stn: String in ["normal", "hover", "pressed"]:
		var gs := StyleBoxFlat.new()
		gs.bg_color = Color(0.25, 0.55, 0.68) if stn == "normal" else Color(0.3, 0.63, 0.77)
		gs.set_corner_radius_all(30)
		gs.set_border_width_all(1)
		gs.border_color = Color(0.8, 0.95, 1.0, 0.9)
		go.add_theme_stylebox_override(stn, gs)
	bottom.add_child(go)
	var backb := _btn("돌아가기", close_modal, 120)
	backb.custom_minimum_size = Vector2(120, 42)
	backb.add_theme_font_size_override("font_size", 16)
	_pill(backb, false, 21)
	backb.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	backb.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	backb.position += Vector2(-30, 30)
	root.add_child(backb)
	_open_modal(root, "create")

func _set_start6(on: bool) -> void:
	Game.p["start6"] = on and Game.gate_cleared()
	Game.save()
	show_pick(_pick_map)

func _set_risk(i: int) -> void:
	Game.p["risk_i"] = i
	Game.save()
	show_pick(_pick_map)

func _next_pose() -> void:
	if _c_preview == null or not is_instance_valid(_c_preview):
		return
	_c_pose += 1
	match _c_pose % 3:
		0: _c_preview.play_attack(0.3)
		1: _c_preview.play_spin()
		_: _c_preview.hit_react(1.0)

func _turn_preview() -> void:
	if _c_preview and is_instance_valid(_c_preview):
		_c_preview.rotation.y += PI * 0.25

func _set_hero(i: int) -> void:
	_c_hero = i
	show_pick(_pick_map)

func _pick_go() -> void:
	Game.p["hero"] = String(ModelActor.HEROES[_c_hero % ModelActor.HEROES.size()])
	close_modal()
	main.start_raid(_pick_map)

# ───────── 소울 랜턴 강화 (영혼 제련사 모르칸) ─────────
## (12-02 개편) 검은 창 없이 그림이 곧 틀이다.
## 왼쪽 랜턴과 그 위에 뜬 다섯 영혼(LanternView) + 오른쪽 가죽 장부(ui/soul_ledger) + 아래 나무 받침(ui/soul_bench · 모르칸의 제련).
## 규칙·수치는 그대로이고 화면만 바뀐다. L 키 보기 전용은 받침 없이 같은 그림.
var _lv_sel := "gloves"
var _lv_view: LanternView
const MORKAN_LINES := ["또 왔군. 영혼은 가져왔나? …골드는?", "랜턴은 거짓말을 하지 않지. 내 저울도 마찬가지고.", "깊이 내려갈수록 영혼은 짙어지고, 내 보수도 짙어지지.", "값을 깎을 생각은 마라. 영혼을 다루는 손은 귀하다.", "귀중품은 상인에게 팔아 오게. 그 돈이 결국 내 주머니로 오니까."]

var _lv_only := false
var _lv_ins := false   # 장부: 각인 고르기
var _lv_tab := false   # 장부: 단계표
const LV_ALTAR := 540.0                    # 왼쪽 랜턴·영혼 그림 폭
const LV_LEDGER := Vector2(366, 548)       # 가죽 장부
const LV_GAP := 10.0
const LV_BENCH_H := 104.0                  # 아래 나무 받침
const LV_NEED := [["souls", "영혼", "icons/soul_raw"], ["mid", "중형 영혼", "icons/soul_mid"], ["big", "대형 영혼", "icons/soul_big"], ["orb", "영혼 구슬", "icons/soul_orb"]]
const C_LV_OK := Color(0.68, 0.86, 0.56)
const C_LV_BAD := Color(1.0, 0.58, 0.46)
const C_LV_GOLD := Color(0.96, 0.8, 0.42)
var lv_pos := Vector2.INF     # PC에서 끌어 옮긴 자리 (게임을 끌 때까지 기억)
var _lv_soul_next := false    # 다음에 그릴 때 장부에 「혼 되살리기」 목록을 보여 준다 (한 번만)
var _lv_grab := Vector2.INF

func _lv_win_size() -> Vector2:
	return Vector2(LV_ALTAR + LV_GAP + LV_LEDGER.x, LV_LEDGER.y + (0.0 if _lv_only else 6.0 + LV_BENCH_H))

func _lv_win_pos() -> Vector2:
	var ws := _lv_win_size()
	if pc_mode and lv_pos.is_finite():
		return Vector2(clampf(lv_pos.x, 60.0 - ws.x, size.x - 60.0), clampf(lv_pos.y, -8.0, size.y - 60.0)).round()
	return ((size - ws) * 0.5).round()

## view_only: L 키로 어디서나 보기만 (영혼 넣기·제련은 은신처 모르칸에게서만)
func show_lantern(flash_id := "", view_only := false) -> void:
	_lv_only = view_only
	_lv_grab = Vector2.INF
	var soul_page := _lv_soul_next and not view_only
	_lv_soul_next = false
	var is_core := _lv_sel == "core"
	var id := _lv_sel
	var lt: Dictionary = {} if is_core else Game.LANTERN[id]
	var lv := Game.core_lv() if is_core else Game.lantern(id)
	var mx := Game.CORE_MAX if is_core else Game.LANTERN_MAX
	var nd: Dictionary = Game.core_need() if is_core else Game.lantern_need(id)
	var enough := Game.has_need(nd)
	var nm := "랜턴 본체" if is_core else String(lt["name"])
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_meta("free_layout", true)
	var ws := _lv_win_size()
	var win := Control.new()
	win.custom_minimum_size = ws
	win.size = ws
	win.position = _lv_win_pos()
	root.add_child(win)
	# ── 왼쪽: 랜턴(본체)과 그 위에 뜬 다섯 부위 영혼 ──
	var view := LanternView.new()
	view.font = font
	view.font_b = font_b
	view.selected = "" if soul_page else _lv_sel
	view.process_mode = Node.PROCESS_MODE_ALWAYS
	view.position = Vector2.ZERO
	view.size = Vector2(LV_ALTAR, LV_LEDGER.y)
	view.picked.connect(func(pid: String) -> void:
		_lv_sel = pid
		_lv_ins = false
		main.sfx.play("ui_click")
		show_lantern("", _lv_only))
	win.add_child(view)
	_lv_view = view
	if flash_id != "":
		view.play_imprint(flash_id)
	# ── 오른쪽: 가죽 장부 (고른 것 자세히 · 재료 · 넣기) ──
	var led := Control.new()
	led.position = Vector2(LV_ALTAR + LV_GAP, 0)
	led.size = LV_LEDGER
	win.add_child(led)
	led.add_child(_tex_rect("ui/soul_ledger", LV_LEDGER))
	# (12-02 19:55 팀장님: 「저기 이름표는 쓰지 말자, 다른 걸로」) 기울어진 가죽 이름표 삭제
	# → 장부 첫 줄: 왼쪽에 창 이름(금박 글자), 오른쪽에 가진 영혼 재료
	var sv := VBoxContainer.new()
	sv.position = Vector2(22, 68)
	sv.size = Vector2(LV_LEDGER.x - 44.0, 432)
	sv.add_theme_constant_override("separation", 7)
	led.add_child(sv)
	sv.add_child(_lv_head("소울 랜턴" if view_only else "영혼 제련소"))
	if soul_page:
		_lv_soul_page(sv)
	else:
		_lv_part_page(sv, id, is_core, lv, mx, nd, enough, nm, lt)
	# 창 윗부분(장부 쇠 막대)을 잡고 끌면 창이 움직인다 (PC만)
	if pc_mode:
		for gr2: Rect2 in [Rect2(LV_ALTAR + LV_GAP, 0, LV_LEDGER.x - 36.0, 60)]:
			var g := Control.new()
			g.position = gr2.position
			g.size = gr2.size
			g.mouse_default_cursor_shape = Control.CURSOR_MOVE
			g.gui_input.connect(_lv_grip_input.bind(win))
			win.add_child(g)
	var xb := _x_btn(close_modal, 40)
	xb.position = Vector2(ws.x - 30.0, 12)
	win.add_child(xb)
	# ── 아래: 나무 받침 = 모르칸의 제련 (중형·대형 영혼 만들기 · 혼 되살리기) + 한마디 ──
	if not _lv_only:
		var mk := ""
		if soul_page:
			mk = "붙잡아 온 혼이 없군. 랜턴이 약해서야." if Game.soul_items().is_empty() else "되살릴 혼을 고르게. 골드만 있으면 실패는 없네."
		elif not is_core and Game.lantern(id) >= 5 and Game.ins_pending(id):
			mk = "각인을 새길 때가 됐군. 「각인」을 눌러 하나만 골라."
		elif Game.souls() < 30 and lv < 3:
			mk = "영혼이 모자라군. 더 깊이 다녀오게."
		elif lv < mx and not enough and (int(nd.get("mid", 0)) > 0 or int(nd.get("big", 0)) > 0):
			mk = "여기서부턴 생영혼으론 안 돼. 재료를 가져오면 내가 제련해 주지. …물론 수수료는 받는다."
		elif lv < mx and Game.orbs() < int(nd.get("orb", 0)):
			mk = "영혼 구슬이 있어야 해. 무덤지기나 희귀 상자에나 잠들어 있는 귀한 것이지."
		else:
			mk = String(MORKAN_LINES[randi() % MORKAN_LINES.size()])
		var bench := _lv_bench(ws.x, mk)
		bench.position = Vector2(0, LV_LEDGER.y + 6.0)
		win.add_child(bench)
	_open_modal(root, "lantern_view" if _lv_only else "lantern")
	if not pc_mode:
		# 터치 화면: 뒤 화면을 어둡게 (창은 고정)
		var shade := ColorRect.new()
		shade.color = Color(0.03, 0.025, 0.07, 0.62)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(shade)
		move_child(shade, root.get_index())
		root.tree_exited.connect(shade.queue_free)

## 장부 한 쪽: 고른 것(랜턴 본체 또는 부위 영혼) 자세히 / 각인 고르기 / 단계표
func _lv_part_page(sv: VBoxContainer, id: String, is_core: bool, lv: int, mx: int, nd: Dictionary, enough: bool, nm: String, lt: Dictionary) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	sv.add_child(head)
	var hic := _lv_icon("ui/inv_lantern" if is_core else ("ui/soul_wisp_" + id), 46)
	if not is_core and lv <= 0:
		hic.modulate = Color(0.5, 0.48, 0.56, 0.5)
	head.add_child(hic)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hv)
	hv.add_child(_lv_lab(nm, 19, Color(0.99, 0.91, 0.75), true, false))
	hv.add_child(_lv_lab("기름 · 빛 · 죽음을 버티는 힘" if is_core else String(lt["on"]), 11, C_LEATHER_DIM, false, false))
	var h2 := _lv_lab(("%d → %d" % [lv, lv + 1]) if lv < mx else "최대", 17, C_LEATHER_TXT if lv < mx else C_LV_GOLD, true, false)
	h2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(h2)
	sv.add_child(_lv_line())
	if _lv_ins and not is_core:
		# 각인 고르기 (5·10단계 둘 중 하나)
		for tier: int in [5, 10]:
			var opts: Array = Game.INSCRIBE[id][tier]
			var cur := Game.inscribed(id, tier)
			var ihead := "◆ %d단계 각인" % tier
			if lv < tier:
				ihead += "  ·  %d단계에 열림" % tier
			elif cur < 0:
				ihead += "  ·  하나를 고르세요 (무료)"
			else:
				ihead += "  ·  바꾸기 %d골드" % Game.INSCRIBE_SWAP_GOLD
			sv.add_child(_lv_lab(ihead, 12, C_LV_GOLD if lv >= tier else C_LEATHER_DIM, true, false))
			for i in opts.size():
				var o: Array = opts[i]
				var picked := cur == i and lv >= tier
				var ob := _lv_leather_btn("%s   %s" % [String(o[1]), String(o[2])], _inscribe.bind(id, tier, i), 46.0, picked)
				ob.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				ob.alignment = HORIZONTAL_ALIGNMENT_LEFT
				ob.add_theme_font_size_override("font_size", 12)
				ob.disabled = _lv_only or lv < tier or picked or Game.in_raid() or Game.gold() < Game.ins_cost(id, tier)
				sv.add_child(ob)
		var isp := Control.new()
		isp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sv.add_child(isp)
		var iback := _lv_leather_btn("← 돌아가기", func() -> void:
			_lv_ins = false
			show_lantern("", _lv_only), 34.0)
		sv.add_child(iback)
	elif _lv_tab:
		# 단계표 (1~10단계 확률 · 재료 · 효과)
		var gr := GridContainer.new()
		gr.columns = 4
		gr.add_theme_constant_override("h_separation", 8)
		gr.add_theme_constant_override("v_separation", 3)
		sv.add_child(gr)
		for hd: String in ["단계", "확률", "재료", "효과 (합계)"]:
			gr.add_child(_lv_lab(hd, 11, C_LEATHER_DIM, true, false))
		for n in range(1, mx + 1):
			var rc := Color(1.0, 0.93, 0.74) if n == lv else (C_LEATHER_TXT if n > lv else Color(0.6, 0.5, 0.39))
			var mark := Game.CORE_UNLOCK.has(n) if is_core else (n == 5 or n == 10)
			gr.add_child(_lv_lab(str(n), 12, rc, n == lv, false))
			gr.add_child(_lv_lab("100%" if is_core else "%d%%" % int(Game.LANTERN_CHANCE[n - 1]), 12, rc, n == lv, false))
			gr.add_child(_lv_lab(_need_text(Game.CORE_NEED[n] if is_core else Game.LANTERN_NEED[n]), 12, rc, n == lv, false))
			gr.add_child(_lv_lab((Game.core_text(n) if is_core else Game.lantern_text(id, n)) + (" ◆" if mark else ""), 12, rc, n == lv, false))
		sv.add_child(_lv_lab("◆ 새 힘이 열리는 단계 (3 · 6 · 10)" if is_core else "◆ 각인을 하나 고르는 단계 (5 · 10)", 11, C_LV_GOLD))
		if not is_core:
			sv.add_child(_lv_lab("6단계부터는 실패할 수 있습니다. 실패하면 단계는 그대로이고, 영혼 구슬은 돌려받으며, 다음 확률이 5%p 오릅니다.", 11, C_LEATHER_DIM))
		if _lv_only:
			sv.add_child(_lv_lab("중형 영혼 = 영혼 100 + 혼령의 재 3 + 50골드\n대형 영혼 = 중형 3 + 정예의 핵 2 + 200골드", 11, C_LEATHER_DIM))
		var tsp := Control.new()
		tsp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sv.add_child(tsp)
		var tback := _lv_leather_btn("← 돌아가기", func() -> void:
			_lv_tab = false
			show_lantern("", _lv_only), 34.0)
		sv.add_child(tback)
	else:
		var now_v := Game.core_text(lv) if is_core else Game.lantern_text(id, lv)
		var nxt_v := Game.core_text(lv + 1) if is_core else Game.lantern_text(id, lv + 1)
		var pct_on := not is_core and lv + 1 >= Game.LANTERN_PCT_FROM
		var eg := GridContainer.new()
		eg.columns = 2
		eg.add_theme_constant_override("h_separation", 12)
		eg.add_theme_constant_override("v_separation", 5)
		sv.add_child(eg)
		var erows: Array = [["지금", now_v, C_LEATHER_TXT if lv < mx else C_LV_OK, lv]]
		if lv < mx:
			erows.append(["다음", nxt_v, C_LV_OK, lv + 1])
		for er: Array in erows:
			var ek := _lv_lab(String(er[0]), 12, C_LEATHER_DIM, false, false)
			ek.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			eg.add_child(ek)
			var ev := VBoxContainer.new()
			ev.add_theme_constant_override("separation", -1)
			eg.add_child(ev)
			ev.add_child(_lv_lab(String(er[1]), 15, er[2], true, false))
			if pct_on and int(er[3]) >= Game.LANTERN_PCT_FROM:
				# 지금 낀 장비로 얻는 실제 수치
				ev.add_child(_lv_lab("낀 %s  %s" % [String(lt["stat"]), _soul_effect_text(id, int(er[3]))], 11, C_LEATHER_DIM, false, false))
		if is_core:
			for ul: int in [3, 6, 10]:
				var u: Array = Game.CORE_UNLOCK[ul]
				sv.add_child(_lv_lab("%s %d단계  %s\n%s" % ["◆" if lv >= ul else "◇", ul, String(u[0]), String(u[1])], 11, C_LV_GOLD if lv >= ul else C_LEATHER_DIM))
		elif not pct_on:
			sv.add_child(_lv_lab("1~3단계는 %s만, 4단계부터 낀 %s 능력 %%도 오릅니다." % [String(lt["flat_label"]), String(lt["stat"])], 12, C_LEATHER_DIM))
		var tools := HBoxContainer.new()
		tools.add_theme_constant_override("separation", 8)
		sv.add_child(tools)
		if not is_core:
			var ib := _lv_leather_btn("각인%s" % ("  ●" if Game.ins_pending(id) else ""), func() -> void:
				_lv_ins = true
				_lv_tab = false
				show_lantern("", _lv_only), 32.0)
			ib.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ib.add_theme_color_override("font_color", C_LV_GOLD)
			tools.add_child(ib)
		var tb := _lv_leather_btn("단계표", func() -> void:
			_lv_tab = true
			show_lantern("", _lv_only), 32.0)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tools.add_child(tb)
		var sp := Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sv.add_child(sp)
		if lv >= mx:
			sv.add_child(_lv_lab("끝까지 키웠습니다. 더 넣을 수 없습니다.", 13, C_LV_GOLD, false, false))
		else:
			sv.add_child(_lv_lab("필요한 재료", 11, C_LEATHER_DIM, false, false))
			var chips := HBoxContainer.new()
			chips.add_theme_constant_override("separation", 14)
			sv.add_child(chips)
			var have := {"souls": Game.souls(), "mid": Game.soul_mid(), "big": Game.soul_big(), "orb": Game.orbs()}
			for nk: Array in LV_NEED:
				var need_n := int(nd.get(String(nk[0]), 0))
				if need_n > 0:
					chips.add_child(_lv_need_chip(String(nk[2]), String(nk[1]), need_n, int(have[String(nk[0])])))
			if is_core:
				sv.add_child(_lv_lab("실패 없음", 12, C_LV_OK, false, false))
			else:
				var ch := Game.lantern_chance(id)
				var fl := Game.lantern_fails(id)
				var crow := HBoxContainer.new()
				crow.add_theme_constant_override("separation", 6)
				sv.add_child(crow)
				crow.add_child(_lv_lab("성공 확률", 12, C_LEATHER_DIM, false, false))
				crow.add_child(_lv_lab("%d%%" % ch, 15, C_LV_OK if ch >= 100 else C_LV_GOLD, true, false))
				if fl > 0 and ch < 100:
					crow.add_child(_lv_lab("(실패 보정 +%d%%)" % (Game.LANTERN_PITY * fl), 11, C_LEATHER_DIM, false, false))
				if ch < 100:
					sv.add_child(_lv_lab("실패해도 단계는 그대로 · 영혼 구슬은 돌려받음", 11, C_LEATHER_DIM, false, false))
		if _lv_only:
			sv.add_child(_lv_lab("영혼 넣기와 제련은 은신처의 영혼 제련사 모르칸에게서만 할 수 있습니다.  (L · Esc: 닫기)", 11, C_LEATHER_DIM))
		elif lv < mx:
			var go := _lv_brass_btn("랜턴 키우기" if is_core else "영혼 넣기", _core_up if is_core else _lantern_up.bind(id))
			go.disabled = not enough or Game.in_raid()
			sv.add_child(go)

## 장부 한 쪽: 혼 되살리기 (낀 자리에 남은 혼을 원래 물건으로)
func _lv_soul_page(sv: VBoxContainer) -> void:
	var souls := Game.soul_items()
	var head := HBoxContainer.new()
	sv.add_child(head)
	var h1 := _lv_lab("혼 되살리기", 19, Color(0.99, 0.91, 0.75), true, false)
	h1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(h1)
	var h2 := _lv_lab("혼 %d개" % souls.size(), 14, ItemDB.SOUL_COLOR.lightened(0.3) if not souls.is_empty() else C_LEATHER_DIM, true, false)
	h2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(h2)
	sv.add_child(_lv_lab("죽을 때 랜턴에 붙잡힌 혼은 낀 자리에 남지만 능력이 꺼져 있습니다. 되살리면 원래 물건과 수치가 그대로 돌아옵니다.", 11, C_LEATHER_DIM))
	sv.add_child(_lv_lab("일반 30 · 고급 80 · 희귀 200골드  ·  100% 성공", 11, C_LV_GOLD, false, false))
	sv.add_child(_lv_line())
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sv.add_child(sc)
	var lst := VBoxContainer.new()
	lst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lst.add_theme_constant_override("separation", 5)
	sc.add_child(lst)
	if souls.is_empty():
		lst.add_child(_lv_lab("가진 혼이 없습니다.\n교관에게서 메인 능력 「떠나지 않는 혼」을 올리면, 죽을 때 낀 장비·룬이 확률로 혼이 되어 그 자리에 남습니다.", 12, C_LEATHER_DIM))
	var gold := Game.gold()
	for s2: Dictionary in souls:
		var si: Dictionary = s2["item"]
		var cost := ItemDB.soul_cost(si)
		var orig: Dictionary = ItemDB.soul_of(si)
		var rb := _lv_leather_btn("", _sb_bind.bind(int(si["uid"])), 50.0)
		rb.disabled = gold < cost
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rb.add_child(h)
		var ic := _lv_icon("icons/" + ItemDB.icon(si), 38)
		ic.material = Art.soul_mat(si)
		h.add_child(ic)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(tv)
		var a := _lv_lab("%s  ·  %s" % [String(orig.get("name", si["name"])), String(SRC_NAMES[String(s2["src"])])], 13, ItemDB.color(orig).lightened(0.15), true, false)
		a.clip_text = true
		tv.add_child(a)
		var d := _lv_lab(_soul_stats(orig), 11, C_LEATHER_DIM, false, false)
		d.clip_text = true
		tv.add_child(d)
		var cl := _lv_lab("%d골드" % cost, 12, Color(1.0, 0.85, 0.42) if gold >= cost else C_LV_BAD, true, false)
		cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(cl)
		lst.add_child(rb)
	var back := _lv_leather_btn("← 돌아가기", func() -> void: show_lantern(), 34.0)
	sv.add_child(back)

func _lv_grip_input(ev: InputEvent, win: Control) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_lv_grab = (win.position - (ev as InputEventMouseButton).global_position) if (ev as InputEventMouseButton).pressed else Vector2.INF
	elif ev is InputEventMouseMotion and _lv_grab.is_finite():
		lv_pos = (ev as InputEventMouseMotion).global_position + _lv_grab
		win.position = _lv_win_pos()
		lv_pos = win.position

## 아래 나무 받침: 쇠 이름판 단추 셋(중형 영혼 제련 · 대형 영혼 제련 · 혼 되살리기) + 재료 + 골드 + 모르칸 한마디
func _lv_bench(w: float, mk_text: String) -> Control:
	var b := Control.new()
	b.size = Vector2(w, LV_BENCH_H)
	var np := NinePatchRect.new()
	np.texture = Art.tex("ui/soul_bench")
	np.patch_margin_left = 150
	np.patch_margin_right = 150
	np.patch_margin_top = 34
	np.patch_margin_bottom = 34
	np.size = Vector2(w, LV_BENCH_H) * 2.0   # 그림이 2배 크기라 반으로 줄여 놓는다
	np.scale = Vector2(0.5, 0.5)
	np.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(np)
	var x0 := 68.0
	var col_w := 262.0
	var gold := Game.gold()
	for i in 2:
		var kind: String = ["mid", "big"][i]
		var c: Dictionary = Game.CRAFT[kind]
		var pb := _lv_plate_btn("%s 제련" % String(c["name"]), _craft.bind(kind))
		pb.position = Vector2(x0 + col_w * float(i), 11)
		pb.disabled = not Game.can_craft(kind)
		b.add_child(pb)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		row.position = Vector2(x0 + col_w * float(i) + 4.0, 51)
		b.add_child(row)
		if int(c.get("souls", 0)) > 0:
			row.add_child(_lv_mini("icons/soul_raw", str(int(c["souls"])), Game.souls() >= int(c["souls"]), "영혼"))
		if int(c.get("mid", 0)) > 0:
			row.add_child(_lv_mini("icons/soul_mid", str(int(c["mid"])), Game.soul_mid() >= int(c["mid"]), "중형 영혼"))
		var mat := String(c["mat"])
		var mat_have: int = Game.count_base(mat)
		row.add_child(_lv_mini("icons/" + String(ItemDB.ICONS.get(mat, mat)), "%d/%d" % [mat_have, int(c["mat_n"])], mat_have >= int(c["mat_n"]), String(ItemDB.MATERIALS[mat]["name"])))
		row.add_child(_lv_mini("", "%d골드" % int(c["gold"]), gold >= int(c["gold"]), "모르칸의 수수료"))
	var x3 := x0 + col_w * 2.0
	b.add_child(_lv_at(_lv_plate_btn("혼 되살리기", show_soul_bind), Vector2(x3, 11)))
	var srow := HBoxContainer.new()
	srow.position = Vector2(x3 + 4.0, 51)
	b.add_child(srow)
	var n_soul := Game.soul_items().size()
	srow.add_child(_lv_lab("가진 혼 %d개" % n_soul, 12, ItemDB.SOUL_COLOR.lightened(0.3) if n_soul > 0 else Color(0.66, 0.58, 0.5), false, false))
	var gl := _lv_lab("금화 %s" % _comma(gold), 14, Color(1.0, 0.85, 0.42), true, false)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gl.position = Vector2(w - 68.0 - 130.0, 11)
	gl.size = Vector2(130, 37)
	b.add_child(gl)
	var ml := _lv_lab("모르칸 —  " + mk_text, 12, Color(0.84, 0.74, 0.6), false, false)
	ml.position = Vector2(x0 + 4.0, 76)
	ml.size = Vector2(w - (x0 + 4.0) * 2.0, 18)
	ml.clip_text = true
	ml.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_child(ml)
	return b

func _lv_at(c: Control, p: Vector2) -> Control:
	c.position = p
	return c

func _lv_icon(key: String, px: float) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = Art.tex(key)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(px, px)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic

## 장부 첫 줄: 왼쪽에 창 이름(가죽에 찍은 금박 글자), 오른쪽에 가진 영혼 재료
func _lv_head(title: String) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 0)
	var t := _lv_lab(title, 16, C_LV_GOLD, false, false)
	var fv := FontVariation.new()
	fv.base_font = font_b
	fv.spacing_glyph = 1
	t.add_theme_font_override("font", fv)
	t.add_theme_color_override("font_shadow_color", Color(0.06, 0.035, 0.02, 0.9))
	t.add_theme_constant_override("shadow_offset_x", 0)
	t.add_theme_constant_override("shadow_offset_y", 1)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(t)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(sp)
	hb.add_child(_lv_wallet())
	return hb

## 가진 것: 영혼 · 중형 · 대형 · 구슬 (그림 + 수) — 수 길이만큼만 자리를 쓴다
func _lv_wallet() -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var have := {"souls": Game.souls(), "mid": Game.soul_mid(), "big": Game.soul_big(), "orb": Game.orbs()}
	for nk: Array in LV_NEED:
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 3)
		one.tooltip_text = "가진 %s" % String(nk[1])
		one.mouse_filter = Control.MOUSE_FILTER_PASS
		one.add_child(_lv_icon(String(nk[2]), 22))
		one.add_child(_lv_lab(_comma(int(have[String(nk[0])])), 13, C_LEATHER_TXT, true, false))
		hb.add_child(one)
	return hb

## 필요한 재료 하나: 그림 + 이름·개수 + 가진 것 (모자라면 붉게)
func _lv_need_chip(icon_key: String, mat_name: String, need_n: int, have_n: int) -> Control:
	var ok := have_n >= need_n
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb.add_child(_lv_icon(icon_key, 30))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	hb.add_child(vb)
	vb.add_child(_lv_lab("%s %s" % [mat_name, _comma(need_n)], 13, C_LEATHER_TXT if ok else C_LV_BAD, true, false))
	vb.add_child(_lv_lab(("가진 것 %s" % _comma(have_n)) if ok else ("%s개 모자람" % _comma(need_n - have_n)), 11, C_LEATHER_DIM if ok else C_LV_BAD, false, false))
	return hb

## 받침 위 작은 재료 표시 (그림 + 수)
func _lv_mini(icon_key: String, text: String, ok: bool, tip := "") -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	hb.tooltip_text = tip
	if icon_key != "":
		hb.add_child(_lv_icon(icon_key, 18))
	hb.add_child(_lv_lab(text, 12, Color(0.9, 0.82, 0.7) if ok else C_LV_BAD, false, false))
	return hb

## 가죽에 눌러 찍은 단추 (장부 안). on = 고른 것(금색 테두리)
func _lv_leather_btn(text: String, fn: Callable, h := 32.0, on := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", 13)
	for stn: String in ["normal", "hover", "pressed", "disabled"]:
		var bg := Color(0.13, 0.08, 0.055, 0.78)
		if on:
			bg = Color(0.27, 0.18, 0.07, 0.92)
		elif stn == "hover":
			bg = Color(0.21, 0.13, 0.085, 0.92)
		elif stn == "pressed":
			bg = Color(0.09, 0.055, 0.04, 0.92)
		var edge := C_LV_GOLD if on else Color(0.52, 0.38, 0.24, 0.45 if stn == "disabled" else 0.9)
		b.add_theme_stylebox_override(stn, _box(bg, 6, edge, 8))
	b.add_theme_color_override("font_color", C_LEATHER_TXT)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.93, 0.76))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.93, 0.76))
	b.add_theme_color_override("font_disabled_color", Color(1.0, 0.92, 0.7) if on else Color(0.5, 0.42, 0.33))
	b.pressed.connect(fn)
	return b

## 그림 한 장을 통째로 쓰는 단추 (놋쇠 판 · 쇠 이름판). 누를 수 없으면 어둡게
func _lv_tex_btn(key: String, text: String, fn: Callable, fsize: int, col: Color, col_off: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font_b)
	b.add_theme_font_size_override("font_size", fsize)
	var mods := {"normal": Color(1, 1, 1), "hover": Color(1.13, 1.1, 1.05), "pressed": Color(0.84, 0.82, 0.78), "disabled": Color(0.52, 0.49, 0.46, 0.92)}
	for stn: String in mods:
		var sb := StyleBoxTexture.new()
		sb.texture = Art.tex(key)
		sb.modulate_color = mods[stn]
		b.add_theme_stylebox_override(stn, sb)
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_hover_color", col)
	b.add_theme_color_override("font_pressed_color", col)
	b.add_theme_color_override("font_disabled_color", col_off)
	b.pressed.connect(fn)
	return b

## 큰 놋쇠 판 단추 (영혼 넣기 · 랜턴 키우기)
func _lv_brass_btn(text: String, fn: Callable) -> Button:
	var b := _lv_tex_btn("ui/soul_brass", text, fn, 17, C_BRASS_TXT, Color(0.17, 0.13, 0.1, 0.8))
	b.custom_minimum_size = Vector2(0, 44)
	return b

## 쇠 이름판 단추 (받침 위)
func _lv_plate_btn(text: String, fn: Callable) -> Button:
	var b := _lv_tex_btn("ui/soul_plate", text, fn, 13, Color(0.94, 0.89, 0.8), Color(0.62, 0.58, 0.54))
	b.custom_minimum_size = Vector2(162, 37)
	b.size = Vector2(162, 37)
	return b

func _lv_lab(text: String, fsize: int, c: Color, bold := false, wrap := true) -> Label:
	var l := Label.new()
	l.text = _keep_words(text) if wrap else text   # 줄이 바뀌어도 낱말 가운데서 끊기지 않게
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", c)
	if bold:
		l.add_theme_font_override("font", font_b)
	return l

func _lv_line() -> ColorRect:
	var ln := ColorRect.new()
	ln.color = Color(0.09, 0.055, 0.035, 0.7)   # 가죽에 눌린 줄
	ln.custom_minimum_size = Vector2(0, 1)
	return ln

## 재료 글: 「대형 2 · 구슬 1」
func _need_text(nd: Dictionary) -> String:
	var ps: Array[String] = []
	for nk: Array in [["souls", "영혼"], ["mid", "중형"], ["big", "대형"], ["orb", "구슬"]]:
		if int(nd.get(String(nk[0]), 0)) > 0:
			ps.append("%s %d" % [String(nk[1]), int(nd[String(nk[0])])])
	return " · ".join(ps)

func _core_up() -> void:
	if Game.core_up():
		main.sfx.play("lantern_up")
		main.add_shake(0.14)
		var n := Game.core_lv()
		var msg := "랜턴 본체 %d단계 — %s" % [n, Game.core_text(n)]
		if Game.CORE_UNLOCK.has(n):
			msg += "  ·  해금: " + String(Game.CORE_UNLOCK[n][0])
		Game.message.emit(msg, Color(0.82, 0.68, 1.0))
		show_lantern("core")

func _inscribe(part: String, tier: int, idx: int) -> void:
	var cost := Game.ins_cost(part, tier)
	if Game.inscribe(part, tier, idx):
		main.sfx.play("inscribe")
		Game.message.emit("각인 「%s」을(를) 새겼습니다.%s" % [String(Game.INSCRIBE[part][tier][idx][1]), (" (%d골드)" % cost) if cost > 0 else ""], Color(0.95, 0.78, 0.4))
		show_lantern(part)

## 부위 영혼 n단계일 때 지금 낀 장비로 얻는 능력 (글)
func _soul_effect_text(id: String, n: int) -> String:
	var k := 1.0 + 0.01 * Game.lantern_value_at(id, n)
	var it: Variant = (Game.p.get("equip", {}) as Dictionary).get(id, {})
	if typeof(it) != TYPE_DICTIONARY or (it as Dictionary).is_empty():
		return "(%s 없음)" % String(Game.LANTERN[id]["stat"])
	var d: Dictionary = it
	if id == "ring":
		var gd: Dictionary = ItemDB.RINGS.get(String(d.get("base", "")), {})
		if gd.is_empty():
			return "-"
		return "%s %s" % [String(gd["label"]), String(gd["fmt"]) % (float(d.get(String(gd["stat"]), 0.0)) * k)]
	var gp: Array[String] = []
	for gk: String in ItemDB.gear_stats(d):
		var gi: Dictionary = ItemDB.GEAR_STAT_INFO[gk]
		var gv := float(d[gk]) * k
		gp.append("%s %s" % [String(gi["label"]), (String(gi["fmt"]) % int(roundf(gv))) if gk == "hp" else (String(gi["fmt"]) % gv)])
	return " · ".join(gp) if not gp.is_empty() else "-"

# ───────── 혼 되살리기 (12-02 15:30, 이슈 #18): 낀 자리에 남은 혼을 원래 물건으로 되돌린다 ─────────
var _sb_soul := -1
const SRC_NAMES := {"equip": "착용 중", "rune": "룬 판", "bag": "가방", "stash": "창고"}

func _soul_row(it: Dictionary, title: String, sub: String, on: bool, fn: Callable, soul_look: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 64)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var edge := Color(1.0, 0.92, 0.7) if on else (ItemDB.SOUL_COLOR.darkened(0.3) if soul_look else Color(0.3, 0.29, 0.27))
	var sb := _box(Color(0.13, 0.15, 0.19) if on else C_SLOT, 6, edge, 8)
	for stn: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(stn, sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := TextureRect.new()
	ic.texture = Art.tex("icons/" + ItemDB.icon(it))
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(46, 46)
	ic.material = Art.soul_mat(it)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 1)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(tv)
	var a := Label.new()
	a.text = title
	a.add_theme_font_override("font", font_b)
	a.add_theme_font_size_override("font_size", 15)
	a.add_theme_color_override("font_color", ItemDB.color(it))
	tv.add_child(a)
	var d := Label.new()
	d.text = sub
	d.add_theme_font_size_override("font_size", 12)
	d.add_theme_color_override("font_color", C_DIM)
	d.clip_text = true
	tv.add_child(d)
	b.pressed.connect(fn)
	return b

## 수치만 한 줄로 (크기·안내 글은 뺀다)
func _soul_stats(it: Dictionary) -> String:
	var out: Array[String] = []
	for part: String in ItemDB.stat_text(it).split("  ", false):
		if not part.begins_with("크기") and not part.begins_with("같은 룬") and not part.begins_with("초심자"):
			out.append(part.get_slice(":", 0) if it.has("sp") and part == String(ItemDB.RING_SPECIALS.get(String(it["sp"]), "")) else part)
	return " · ".join(out)

func show_soul_bind() -> void:
	# (12-02 개편) 따로 뜨던 검은 창 대신, 소울 랜턴 창의 가죽 장부에 목록을 보여 준다
	_lv_soul_next = true
	show_lantern()

func _sb_bind(soul_uid: int) -> void:
	var nm := ""
	var cost := 0
	for s: Dictionary in Game.soul_items():
		var si: Dictionary = s["item"]
		if int(si["uid"]) == soul_uid:
			nm = String(ItemDB.soul_of(si).get("name", ""))
			cost = ItemDB.soul_cost(si)
	if Game.soul_restore(soul_uid):
		main.sfx.play("soul_bind")
		Game.message.emit("%s이(가) 되살아났습니다. (%d골드)" % [nm, cost], ItemDB.SOUL_COLOR.lightened(0.2))
		if main.player:
			main.player.rebuild_visual()
	show_soul_bind()

func _craft(kind: String) -> void:
	if Game.craft(kind):
		main.sfx.play("craft")
		Game.message.emit("모르칸이 %s을(를) 제련했습니다. (수수료 %d골드)" % [String(Game.CRAFT[kind]["name"]), int(Game.CRAFT[kind]["gold"])], Color(0.86, 0.72, 0.4))
	show_lantern()

func _lantern_up(id: String) -> void:
	if Game.lantern_up(id):
		main.sfx.play("lantern_up")
		main.add_shake(0.12)
		Game.message.emit("%s %d단계를 넣었습니다." % [String(Game.LANTERN[id]["name"]), Game.lantern(id)], Color(0.82, 0.68, 1.0))
		show_lantern(id)
	elif Game.lantern_result == "fail":
		main.sfx.play("fail")
		Game.message.emit("실패 — 영혼이 흩어졌습니다. 단계는 그대로, 다음 성공 확률 %d%%" % Game.lantern_chance(id), Color(1.0, 0.55, 0.45))
		show_lantern()

func _comma(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


# ═════════ 디버그 모드 (12-02) ═════════
# 메뉴 → 「디버그 모드」 → 비밀번호 6자리 → 디버그 창. 이번 실행에서만 켜지고 저장되지 않는다.
var _pw := ""
var _pw_dots: Array = []
var _pw_msg: Label = null
var _dbg_tag: Label = null
var dbg_panel: DebugPanel = null

## 디버그 패널 열기 (메뉴·비밀번호 통과 뒤). 떠 있는 창은 닫는다
func open_debug_panel() -> void:
	if not Game.debug_on:
		show_debug_pw()
		return
	close_modal()
	dbg_panel.open_panel()

func show_debug_pw() -> void:
	_pw = ""
	var pv := _panel("디버그 모드", 360)
	var vb: VBoxContainer = pv[1]
	var info := Label.new()
	info.text = "비밀번호 6자리를 누르세요.  (키보드 숫자도 됩니다)"
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", C_DIM)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(info)
	var dots := HBoxContainer.new()
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", 10)
	vb.add_child(dots)
	_pw_dots.clear()
	for i in 6:
		var d := Panel.new()
		d.custom_minimum_size = Vector2(34, 42)
		dots.add_child(d)
		_pw_dots.append(d)
	_pw_msg = Label.new()
	_pw_msg.add_theme_font_size_override("font_size", 13)
	_pw_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pw_msg.custom_minimum_size = Vector2(0, 20)
	vb.add_child(_pw_msg)
	var pad := GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 8)
	pad.add_theme_constant_override("v_separation", 8)
	vb.add_child(pad)
	for k: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "del", "0", "back"]:
		var t: String = {"del": "지움", "back": "메뉴로"}.get(k, k)
		var b := _btn(t, _pw_key.bind(k), 104)
		b.custom_minimum_size = Vector2(104, 54)
		b.add_theme_font_size_override("font_size", 22 if k.is_valid_int() else 16)
		pad.add_child(b)
	_pw_draw()
	_open_modal(pv[0], "debug_pw")

func _pw_key(k: String) -> void:
	match k:
		"back":
			show_menu()
			return
		"del":
			_pw = _pw.substr(0, maxi(0, _pw.length() - 1))
		_:
			if _pw.length() < 6:
				_pw += k
	if is_instance_valid(_pw_msg):
		_pw_msg.text = ""
	_pw_draw()
	if _pw.length() == 6:
		if Game.debug_try(_pw):
			main.sfx.play("ui_click")
			open_debug_panel()
		else:
			_pw = ""
			_pw_draw()
			if is_instance_valid(_pw_msg):
				_pw_msg.text = "비밀번호가 틀렸습니다."
				_pw_msg.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))

func _pw_draw() -> void:
	for i in _pw_dots.size():
		var d: Panel = _pw_dots[i]
		if not is_instance_valid(d):
			continue
		var on := i < _pw.length()
		d.add_theme_stylebox_override("panel", _box(Color(0.85, 0.8, 0.7) if on else Color(0.14, 0.135, 0.13), 6, Color(0.45, 0.42, 0.37), 0))

## 화면 위 가운데 작은 「디버그」 표시 (켜져 있는 동안 잊지 않게)
func _debug_tag_update() -> void:
	if not Game.debug_on:
		if _dbg_tag != null:
			_dbg_tag.visible = false
		return
	if _dbg_tag == null:
		_dbg_tag = Label.new()
		_dbg_tag.add_theme_font_override("font", font_b)
		_dbg_tag.add_theme_font_size_override("font_size", 13)
		_dbg_tag.add_theme_color_override("font_color", Color(1.0, 0.85, 0.75))
		_dbg_tag.add_theme_stylebox_override("normal", _box(Color(0.55, 0.16, 0.12, 0.85), 10, Color(0, 0, 0, 0), 4))
		_dbg_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_dbg_tag)
	var t := "  디버그%s%s  " % ["  ·  무적" if Game.debug_god else "", "  ·  한 방" if Game.debug_onehit else ""]
	if _dbg_tag.text != t:
		_dbg_tag.text = t
		_dbg_tag.reset_size()
	_dbg_tag.visible = true
	_dbg_tag.position = Vector2((size.x - _dbg_tag.size.x) * 0.5, 6)

# ───────── 디버그 창 ─────────
func show_debug() -> void:
	if not Game.debug_on:
		show_debug_pw()
		return
	var raid := Game.in_raid()
	var pv := _panel("디버그 모드  ·  시험용", 940)
	var vb: VBoxContainer = pv[1]
	vb.add_theme_constant_override("separation", 10)
	# 지금 상태 한 줄
	var st := Label.new()
	st.text = "%s   ·   금화 %d   ·   영혼 %d   ·   메인 Lv %d   ·   가방 %d줄 (확장 %d/%d%s)" % [
		("미궁 %d층" % Game.depth()) if raid else "은신처", Game.gold(), Game.souls(), Game.level(),
		Game.bag_rows(), int(Game.p.get("bag_up", 0)), Game.BAG_UP_MAX, " · 짐꾼" if Game.perk("pack") > 0 else ""]
	st.add_theme_font_size_override("font_size", 14)
	st.add_theme_color_override("font_color", Color(0.85, 0.83, 0.78))
	st.add_theme_stylebox_override("normal", _box(Color(0.12, 0.115, 0.11), 8, Color(0, 0, 0, 0), 9))
	vb.add_child(st)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)
	var D := func(fn: Callable) -> Callable:
		return func() -> void:
			fn.call()
			show_debug()   # 눌러서 바뀐 값이 바로 보이게 다시 그림
	grid.add_child(_dbg_section("전투", "누르면 켜고 끕니다", [
		[("무적  켬" if Game.debug_god else "무적  끔"), D.call(func() -> void: Game.debug_god = not Game.debug_god), Game.debug_god],
		[("한 방 처치  켬" if Game.debug_onehit else "한 방 처치  끔"), D.call(func() -> void: Game.debug_onehit = not Game.debug_onehit), Game.debug_onehit],
		["체력 가득", D.call(func() -> void:
			Game.p["hp"] = Game.max_hp()
			Game.changed.emit())],
		["하급 물약 +5", D.call(Game.add_potions.bind("lo", 5))],
		["중급 물약 +5", D.call(Game.add_potions.bind("hi", 5))],
	]))
	grid.add_child(_dbg_section("자원", "", [
		["골드 +1,000", D.call(Game.add_gold.bind(1000))],
		["골드 +10,000", D.call(Game.add_gold.bind(10000))],
		["영혼 +100", D.call(Game.debug_souls.bind(100))],
		["영혼 +1,000", D.call(Game.debug_souls.bind(1000))],
		["영혼 구슬", D.call(Game.debug_give_kind.bind("orb"))],
		["혼령의 재 묶음", D.call(Game.debug_give_kind.bind("ash"))],
		["정예의 핵 묶음", D.call(Game.debug_give_kind.bind("core"))],
	]))
	grid.add_child(_dbg_section("물건 받기", "모든 장비·반지·룬·귀중품을 하나씩 고를 수 있습니다", [
		["물건 받기 창 열기  ▶", show_debug_items],
		["희귀 룬 3종 한 번에", D.call(func() -> void:
			var keep := Game.debug_rarity
			Game.debug_rarity = 2
			for rb: String in ItemDB.RUNE_ORDER:
				Game.debug_give_item("rune", rb)
			Game.debug_rarity = keep)],
		["희귀 장비 전부 한 번에", D.call(func() -> void:
			var keep := Game.debug_rarity
			Game.debug_rarity = 2
			for b: String in ItemDB.GEAR_SLOTS:
				Game.debug_give_item("gear", b)
			Game.debug_rarity = keep)],
	]))
	grid.add_child(_dbg_section("가방 칸", "가방은 받은 뒤 장비 칸에 끼우세요", [
		["허리 주머니", D.call(Game.debug_give_kind.bind("bag_pouch"))],
		["여행 가방", D.call(Game.debug_give_kind.bind("bag_satchel"))],
		["약탈자 배낭", D.call(Game.debug_give_kind.bind("bag_raider"))],
		["확장 −1줄", D.call(Game.debug_bag_up.bind(-1))],
		["확장 +1줄", D.call(Game.debug_bag_up.bind(1))],
		[("짐꾼 줄  켬" if Game.perk("pack") > 0 else "짐꾼 줄  끔") + ("" if raid else "  (미궁)"), D.call(Game.debug_porter), Game.perk("pack") > 0, not raid],
	]))
	grid.add_child(_dbg_section("성장", "", [
		["메인 레벨 +1", D.call(_dbg_main_lv.bind(1))],
		["메인 레벨 +5", D.call(_dbg_main_lv.bind(5))],
		["미궁 레벨 +1" + ("" if raid else "  (미궁)"), _dbg_run_lv, false, not raid],
	]))
	grid.add_child(_dbg_section("미궁", "" if raid else "미궁 안에서만 쓸 수 있습니다", [
		["기름 +5분", D.call(Game.add_oil.bind(300.0)), false, not raid],
		["지도 다 밝히기", D.call(_dbg_reveal), false, not raid],
		["몬스터 모두 처치", D.call(_dbg_kill_all), false, not raid],
		["다음 층으로", _dbg_descend, false, not raid],
	]))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	vb.add_child(foot)
	var off := _btn("디버그 끄기", func() -> void:
		Game.debug_off()
		show_menu(), 0)
	off.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
	off.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(off)
	var bk := _btn("메뉴로", show_menu, 0)
	bk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(bk)
	var cl := _btn("닫기", close_modal, 0)
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(cl)
	_open_modal(pv[0], "debug")

## 디버그: 물건 받기 창 — 게임에 있는 모든 물건을 종류별로 하나씩
func show_debug_items() -> void:
	if not Game.debug_on:
		show_debug_pw()
		return
	var pv := _panel("디버그  ·  물건 받기", 940)
	var vb: VBoxContainer = pv[1]
	vb.add_theme_constant_override("separation", 5)
	var R := func(fn: Callable) -> Callable:
		return func() -> void:
			fn.call()
			show_debug_items()
	var rn: Array = ItemDB.RARITY_NAMES
	var rr := []
	for i in 3:
		rr.append([rn[i], R.call(func() -> void: Game.debug_rarity = i), Game.debug_rarity == i])
	vb.add_child(_dbg_section("받을 등급", "아래 장비·반지·룬이 이 등급으로 나옵니다", rr))
	var gear := []
	for b: String in ItemDB.GEAR_SLOTS:
		gear.append([String(ItemDB.GEAR[b]["names"][Game.debug_rarity]), R.call(Game.debug_give_item.bind("gear", b))])
	for b: String in ItemDB.STARTER_ORDER:
		gear.append([String(ItemDB.STARTER[b]["name"]).replace("초심자의 ", "초심자 "), R.call(Game.debug_give_item.bind("starter", b))])
	vb.add_child(_dbg_section("방어구  (%s)" % rn[Game.debug_rarity], "초심자 장비는 등급과 상관없이 고정 수치", gear))
	var rings := []
	for b: String in ItemDB.RING_ORDER:
		rings.append([String(ItemDB.RINGS[b]["name"]), R.call(Game.debug_give_item.bind("ring", b))])
	vb.add_child(_dbg_section("반지  (%s)" % rn[Game.debug_rarity], "희귀면 특수 효과가 하나 붙습니다", rings))
	var runes := []
	for b: String in ItemDB.RUNE_ORDER:
		runes.append([String(ItemDB.RUNES[b]["name"]), R.call(Game.debug_give_item.bind("rune", b))])
	vb.add_child(_dbg_section("룬  (%s · %s · 능력 %d개)" % [rn[Game.debug_rarity], ["1×1", "1×2", "2×2"][Game.debug_rarity], Game.debug_rarity + 1], "", runes))
	var vals := []
	for b: String in ItemDB.VALUABLE_ORDER:
		vals.append([String(ItemDB.VALUABLES[b]["name"]), R.call(Game.debug_give_item.bind("valuable", b))])
	for b: String in ItemDB.JUNK:
		vals.append([String(ItemDB.JUNK[b]["name"]), R.call(Game.debug_give_item.bind("junk", b))])
	vb.add_child(_dbg_section("귀중품·잡동사니", "", vals))
	var etc := [
		["영혼 구슬", R.call(Game.debug_give_item.bind("orb", ""))],
		["혼령의 재 묶음", R.call(Game.debug_give_item.bind("mat", "spirit_ash"))],
		["정예의 핵 묶음", R.call(Game.debug_give_item.bind("mat", "elite_core"))],
	]
	for b: String in ItemDB.BAG_IDS:
		etc.append([String(ItemDB.BASES[b]["name"]), R.call(Game.debug_give_item.bind("bag", b))])
	vb.add_child(_dbg_section("재료·가방", "가방에 자리가 없으면 창고로 (은신처일 때)", etc))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	vb.add_child(foot)
	var bk := _btn("◀ 디버그 창으로", show_debug, 0)
	bk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(bk)
	var cl := _btn("닫기", close_modal, 0)
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(cl)
	_open_modal(pv[0], "debug")

## 묶음 상자: 제목 + 작은 단추들. 단추 = [글, 함수, 켜짐?, 못 씀?]
func _dbg_section(title: String, hint: String, btns: Array) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(Color(0.1, 0.097, 0.092), 10, Color(0.24, 0.23, 0.21), 12))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.custom_minimum_size = Vector2(450, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var t := Label.new()
	t.text = title
	t.add_theme_font_override("font", font_b)
	t.add_theme_font_size_override("font_size", 16)
	h.add_child(t)
	if hint != "":
		var hl := Label.new()
		hl.text = "   " + hint
		hl.add_theme_font_size_override("font_size", 12)
		hl.add_theme_color_override("font_color", C_DIM)
		hl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(hl)
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 6)
	fl.add_theme_constant_override("v_separation", 6)
	v.add_child(fl)
	for bd: Array in btns:
		var b := _btn(String(bd[0]), bd[1], 0)
		b.custom_minimum_size = Vector2(0, 36)
		b.add_theme_font_size_override("font_size", 14)
		if bd.size() > 2 and bool(bd[2]):
			# 켜진 토글: 은은한 주황 테두리
			for stn: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(stn, _box(Color(0.32, 0.2, 0.12), 4, Color(0.95, 0.6, 0.35), 10))
		if bd.size() > 3 and bool(bd[3]):
			b.disabled = true
		fl.add_child(b)
	return pc

func _dbg_main_lv(n: int) -> void:
	for i in n:
		Game.add_exp(maxf(0.01, Game.exp_need() - float(Game.p["exp"])))
	Game.save()

func _dbg_run_lv() -> void:
	if not Game.in_raid():
		return
	close_modal()   # 능력 고르기 창이 뜰 수 있게 먼저 닫는다
	Game.raid["rexp"] = Game.run_exp_need()
	Game.add_run_exp(0.0)

func _dbg_reveal() -> void:
	var z: Zone = main.zone
	if z == null:
		return
	for i in z.seen.size():
		if z.seen[i] == 0:
			z._see(i % z.gw, i / z.gw)
	z.seen_ver += 1
	Game.message.emit("[디버그] 지도를 모두 밝혔습니다.", Color(0.6, 0.95, 0.7))

func _dbg_kill_all() -> void:
	var z: Zone = main.zone
	if z == null:
		return
	var n := 0
	for m: Monster in z.monsters.duplicate():
		if is_instance_valid(m) and not m.dead:
			m.take_damage(m.hp + 1.0, false, Vector3.ZERO, 0.0, 0.0)
			n += 1
	Game.message.emit("[디버그] 몬스터 %d마리 처치" % n, Color(0.6, 0.95, 0.7))

func _dbg_descend() -> void:
	if not Game.in_raid():
		return
	close_modal()
	main.descend()


# ───────── 상점·상자 창 개편 (12-02 팀장님: 가방 창과 같은 갈색 가죽·놋쇠 톤) ─────────
const C_PRICE := Color(0.98, 0.8, 0.4)      # 값 (놋쇠빛)
const C_PRICE_NO := Color(0.92, 0.48, 0.38) # 골드가 모자란 값
## 상자 그림: 등급과 상관없이 나무 상자 하나 (12-02 18:35 팀장님: 하나로 통일 · 18:39 박음질·가죽·낡은 느낌 없이 나무와 쇠만). 등급은 아래 이름판 글씨로만 구분
## 그림은 2배 크기, 안쪽 창 폭 300 = 5칸 + 여백. size: 화면 크기 · in: 그림 속 어두운 안쪽 · plates: 아래 놋쇠 이름판 두 개
const LOOT_FRAME := {"tex": "ui/inv_loot", "size": Vector2(371.5, 409.0), "in": Rect2(35.5, 145.0, 300.0, 217.0), "plates": [Rect2(72, 372, 88, 23), Rect2(210, 372, 90, 23)]}

## 가죽 빛깔 단추 (상점·상자 공용)
func _leather_btn(text: String, fn: Callable, w := 0.0, h := 42.0, strong := false) -> Button:
	var b := _btn(text, fn, w)
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", 15)
	if strong:
		b.add_theme_font_override("font", font_b)
	for stn: String in ["normal", "hover", "pressed", "disabled"]:
		var bg := Color(0.22, 0.14, 0.09, 0.96)
		if stn == "hover" or stn == "pressed":
			bg = Color(0.32, 0.21, 0.13, 0.98)
		elif stn == "disabled":
			bg = Color(0.16, 0.11, 0.08, 0.8)
		b.add_theme_stylebox_override(stn, _box(bg, 8, Color(0.62, 0.45, 0.28) if stn != "disabled" else Color(0.35, 0.26, 0.18), 10))
	b.add_theme_color_override("font_color", C_PRICE if strong else C_LEATHER_TXT)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.75))
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.42, 0.32))
	return b

## 상점 물건 한 칸: 왼쪽 그림 자리 · 이름 · 한 줄 설명 · 값 (모두 가죽 위에 새긴 듯)
var _shop_compact := false   # 물건이 많은 상점(떠돌이 상인): 카드를 납작하게 · 설명 한 줄
func _shop_card(c: Dictionary) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 64 if _shop_compact else 80)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = String(c.get("tip", ""))
	var off: bool = c.get("off", false)
	b.disabled = off
	for stn: String in ["normal", "hover", "pressed", "disabled"]:
		var a := 0.42
		if stn == "hover":
			a = 0.62
		elif stn == "pressed":
			a = 0.72
		b.add_theme_stylebox_override(stn, _box(Color(0.05, 0.03, 0.02, a), 7, Color(0.55, 0.4, 0.25, 0.55) if stn == "hover" else Color(0, 0, 0, 0), 0))
	if c.has("fn"):
		b.pressed.connect(c["fn"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	# 그림 자리: 가죽이 눌린 어두운 칸, 등급 색 1px
	var slot := Panel.new()
	slot.custom_minimum_size = Vector2(50, 50) if _shop_compact else Vector2(56, 56)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge: Color = c.get("edge", Color(0, 0, 0, 0))
	slot.add_theme_stylebox_override("panel", _box(Color(0.04, 0.025, 0.02, 0.7), 6, edge, 0))
	row.add_child(slot)
	var tex: Texture2D = c.get("tex", null)
	if tex:
		var ic := TextureRect.new()
		ic.texture = tex
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(ic)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var n := Label.new()
	n.text = String(c["name"])
	n.add_theme_font_override("font", font_b)
	n.add_theme_font_size_override("font_size", 14)
	n.add_theme_color_override("font_color", c.get("col", C_LEATHER_TXT))
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.custom_minimum_size = Vector2(10, 0)
	col.add_child(n)
	var sub := Label.new()
	sub.text = String(c.get("sub", ""))
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_constant_override("line_spacing", -2)
	sub.add_theme_color_override("font_color", C_LEATHER_DIM)
	if not _shop_compact:
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.max_lines_visible = 2
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub.custom_minimum_size = Vector2(10, 0)
	col.add_child(sub)
	var pr := HBoxContainer.new()
	pr.add_theme_constant_override("separation", 6)
	pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(pr)
	var pl := Label.new()
	var price := int(c.get("price", 0))
	pl.text = "다 팔림" if off else "%d 골드" % price
	pl.add_theme_font_override("font", font_b)
	pl.add_theme_font_size_override("font_size", 13)
	pl.add_theme_color_override("font_color", C_LEATHER_DIM if off else (C_PRICE if Game.gold() >= price else C_PRICE_NO))
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr.add_child(pl)
	if String(c.get("left", "")) != "" and not off:
		var lf := Label.new()
		lf.text = String(c["left"])
		lf.add_theme_font_size_override("font_size", 11)
		lf.add_theme_color_override("font_color", C_LEATHER_DIM)
		pr.add_child(lf)
	if off:
		b.modulate = Color(1, 1, 1, 0.5)
	return b

## 상점 창: 왼쪽 상인 얼굴 · 펼친 가죽 두루마리(물건 2줄 진열 · 놋쇠 판 · 단추)
func _shop_view(title: String, who: String, greet: String, cards: Array, plate: Array, btns: Array, kind := "") -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.025, 0.07, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", -56)   # 상인이 두루마리 앞에 살짝 서 있게
	pc.add_child(root)
	var pt := Art.tex("portraits/" + String(PORTRAITS.get(who, "")))
	if pt:
		var img := TextureRect.new()
		img.texture = pt
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.custom_minimum_size = Vector2(220, 300)
		img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		img.size_flags_vertical = Control.SIZE_SHRINK_END
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.z_index = 1   # 상인이 두루마리 앞에 서 있게
		root.add_child(img)
	var roll := Control.new()
	roll.custom_minimum_size = INV_ROLL
	roll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	root.add_child(roll)
	roll.add_child(_tex_rect("ui/inv_roll", INV_ROLL))
	var n_cards := 0
	for c0: Dictionary in cards:
		if not c0.has("head"):
			n_cards += 1
	_shop_compact = n_cards > 6
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5 if _shop_compact else 8)
	lv.position = Vector2(132, 34)
	lv.size = Vector2(434, 582)
	roll.add_child(lv)
	var head := HBoxContainer.new()
	lv.add_child(head)
	var t1 := Label.new()
	t1.text = title
	t1.add_theme_font_override("font", font_b)
	t1.add_theme_font_size_override("font_size", 22)
	t1.add_theme_color_override("font_color", C_LEATHER_TXT)
	t1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t1)
	var xb := _x_btn(close_modal, 36)
	head.add_child(xb)
	var gl := Label.new()
	gl.text = _keep_words(greet)
	gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gl.add_theme_font_size_override("font_size", 13)
	gl.add_theme_constant_override("line_spacing", 1)
	gl.add_theme_color_override("font_color", C_LEATHER_DIM)
	lv.add_child(gl)
	var line := ColorRect.new()
	line.color = Color(0.62, 0.45, 0.28, 0.35)
	line.custom_minimum_size = Vector2(0, 1)
	lv.add_child(line)
	# 묶음 제목({"head": ...})마다 새 진열 줄
	var grid: GridContainer = null
	for c: Dictionary in cards:
		if c.has("head"):
			var hl := HBoxContainer.new()
			hl.add_theme_constant_override("separation", 8)
			lv.add_child(hl)
			var hh := Label.new()
			hh.text = String(c["head"])
			hh.add_theme_font_override("font", font_b)
			hh.add_theme_font_size_override("font_size", 13)
			hh.add_theme_color_override("font_color", C_LEATHER_TXT)
			hl.add_child(hh)
			if String(c.get("note", "")) != "":
				var hn := Label.new()
				hn.text = String(c["note"])
				hn.add_theme_font_size_override("font_size", 11)
				hn.add_theme_color_override("font_color", C_LEATHER_DIM)
				hn.size_flags_vertical = Control.SIZE_SHRINK_END
				hl.add_child(hn)
			grid = null
			continue
		if grid == null:
			grid = GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 6 if _shop_compact else 8)
			lv.add_child(grid)
		grid.add_child(_shop_card(c))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(fill)
	# 놋쇠 판: 골드·물약 등 (가방 창 능력치 판과 같은 그림)
	var pp := PanelContainer.new()
	var pst := StyleBoxTexture.new()
	pst.texture = Art.tex("ui/inv_plate")
	pst.texture_margin_left = 70
	pst.texture_margin_right = 70
	pst.content_margin_left = 26
	pst.content_margin_right = 26
	pst.content_margin_top = 9
	pst.content_margin_bottom = 9
	pp.add_theme_stylebox_override("panel", pst)
	lv.add_child(pp)
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 0)
	pp.add_child(stats)
	for si in plate.size():
		if si > 0:
			var dv := ColorRect.new()
			dv.color = Color(0.25, 0.16, 0.06, 0.45)
			dv.custom_minimum_size = Vector2(1, 0)
			stats.add_child(dv)
		var sv: Array = plate[si]
		var sc3 := VBoxContainer.new()
		sc3.add_theme_constant_override("separation", -2)
		sc3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats.add_child(sc3)
		var a1 := Label.new()
		a1.text = String(sv[0])
		a1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		a1.add_theme_font_size_override("font_size", 11)
		a1.add_theme_color_override("font_color", Color(0.36, 0.25, 0.1))
		sc3.add_child(a1)
		var a2 := Label.new()
		a2.text = String(sv[1])
		a2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		a2.add_theme_font_override("font", font_b)
		a2.add_theme_font_size_override("font_size", 18)
		a2.add_theme_color_override("font_color", C_BRASS_TXT)
		sc3.add_child(a2)
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 10)
	lv.add_child(br)
	for bi in btns.size():
		var bd: Array = btns[bi]
		var bb := _leather_btn(String(bd[0]), bd[1], 0.0, 44.0, bi == 0)
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.size_flags_stretch_ratio = 1.6 if bi == 0 else 1.0
		br.add_child(bb)
	_open_modal(pc, kind)
	add_child(shade)
	move_child(shade, pc.get_index())
	pc.tree_exited.connect(shade.queue_free)

## 상점 설명 줄: 「크기 ○×○」는 빼고 능력만 (크기는 올려 보면 나옴)
func _shop_stat(it: Dictionary) -> String:
	var t := ItemDB.stat_text(it)
	var k := t.find("크기 ")
	if k >= 0:
		t = t.substr(0, k)
	return t.strip_edges()

## 마을 잡화점
func _shop_b_village() -> void:
	var re := func() -> void: show_shop()
	var cards: Array = [{"head": "출격 준비"}]
	cards.append({"tex": Art.tex("icons/bag_pouch"), "name": "초심자의 허리 주머니", "sub": "가방 +2칸 · 되팔면 1골드", "price": Game.BAG_PRICE, "fn": _shop_bag.bind(re)})
	cards.append({"head": "초심자 장비", "note": "수치 고정 · 되팔면 1골드"})
	for sb: String in ItemDB.STARTER_ORDER:
		var st: Dictionary = ItemDB.STARTER[sb]
		var sit: Dictionary = ItemDB.make_starter(sb, 0)
		cards.append({"tex": Art.tex("icons/%s_0" % String(st["slot"])), "name": String(st["name"]).replace("초심자의 ", "초심자 "),
			"sub": _shop_stat(sit), "price": int(st["price"]), "fn": _shop_starter.bind(sb, re), "tip": "%s\n%s\n되팔면 1골드" % [String(st["name"]), ItemDB.stat_text(sit)]})
	_shop_view("잡화점", "잡화점", "어서 오세요! 물약은 연금술사에게 재료를 가져가 만드세요. 가져온 장비는 제가 사 드립니다.",
		cards, [["금화", _comma(Game.gold())], ["물약", "하급 %d · 중급 %d" % [Game.potions("lo"), Game.potions("hi")]], ["가방", "%d / %d칸" % [Game.cells_used("bag"), Game.cells_total("bag")]]],
		[["가방 열고 장비 팔기", _shop_sell_open], ["나가기", _shop_close]])

## 미궁 속 떠돌이 상인
func _shop_b_deep(sz: SpecialZone) -> void:
	var cards: Array = [{"head": "소모품"}]
	var item_head := false
	for i in sz.stock.size():
		var s: Dictionary = sz.stock[i]
		var left := int(s["left"])
		if String(s["id"]) == "item" and not item_head:
			item_head = true
			cards.append({"head": "장비", "note": "한 점씩만 · 올려 보면 자세히"})
		var c := {"name": String(s["name"]).split("  ")[0], "price": int(s["price"]), "fn": _deep_buy.bind(sz, i), "off": left <= 0}
		match String(s["id"]):
			"oil":
				c["tex"] = Art.tex("icons/lantern")
				c["sub"] = "랜턴 기름 +1분 30초"
			"reroll":
				c["tex"] = Art.tex("icons/book")
				c["sub"] = "능력 고를 때 다시 뽑기 +1번"
			"item":
				var it: Dictionary = s["item"]
				c["tex"] = Art.tex("icons/" + ItemDB.icon(it))
				c["name"] = String(it["name"])
				c["col"] = ItemDB.color(it)
				c["edge"] = ItemDB.color(it).darkened(0.1) if int(it.get("rarity", 0)) > 0 else Color(0, 0, 0, 0)
				c["sub"] = _shop_stat(it)
				c["tip"] = "%s\n%s" % [ItemDB.title(it), ItemDB.stat_text(it)]
		if left > 1:
			c["left"] = "%d개 남음" % left
		cards.append(c)
	_shop_view("떠돌이 상인", "상인", "이런 깊은 데서 손님을 다 보네. 값은 금화로 쳐 주네. 가방에 넣어 가게나.",
		cards, [["가방 금화", _comma(Game.gold())], ["물약", "하급 %d · 중급 %d" % [Game.potions("lo"), Game.potions("hi")]], ["가방", "%d / %d칸" % [Game.cells_used("bag"), Game.cells_total("bag")]]],
		[["가방 물건 팔기", _shop_sell_open], ["나가기", close_modal]], "deepshop")

## 상자를 열었을 때: 왼쪽 나무 상자 그림 속 칸 · 오른쪽 가방 창(_inv_bagwin). 창고 창과 같은 방식 (검은 창 없이, PC는 뚜껑 잡고 끌기)
func _show_loot_b() -> void:
	var in_home: bool = main.zone != null and main.zone.zone_id == "village"
	var eq: Dictionary = Game.p["equip"]
	var pc := Control.new()
	pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.set_meta("free_layout", true)
	var lw := _loot_frame()
	var bw := _inv_bagwin(eq, in_home)
	var gap := 22.0
	var x0 := (size.x - (lw.size.x + gap + BAG_U_SIZE.x)) * 0.5
	var lp := Vector2(x0, (size.y - BAG_U_SIZE.y) * 0.5 + 20.0).round()
	var bp := Vector2(x0 + lw.size.x + gap, (size.y - BAG_U_SIZE.y) * 0.5 - (0.0 if pc_mode else 30.0)).round()
	if pc_mode:
		if inv_pos.has("loot"):
			lp = _win_clamp(inv_pos["loot"], "loot")
		if inv_pos.has("bag"):
			bp = _win_clamp(inv_pos["bag"], "bag")
	lw.position = lp
	bw.position = bp
	if inv_top == "loot":
		pc.add_child(bw)
		pc.add_child(lw)
	else:
		pc.add_child(lw)
		pc.add_child(bw)
	# 터치 화면: 단추 줄은 화면 아래 가운데로 (창고 창과 같음)
	var foot: Control = null
	if not pc_mode and bw.get_child_count() > 0 and bw.get_child(bw.get_child_count() - 1) is PanelContainer:
		foot = bw.get_child(bw.get_child_count() - 1)
		bw.remove_child(foot)
		foot.custom_minimum_size = Vector2.ZERO
		pc.add_child(foot)
	_open_modal(pc, "inventory")
	if not pc_mode:
		var shade := ColorRect.new()
		shade.color = Color(0.03, 0.025, 0.07, 0.62)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(shade)
		move_child(shade, pc.get_index())
		pc.tree_exited.connect(shade.queue_free)
		if foot != null:
			(func() -> void:
				if is_instance_valid(foot):
					foot.reset_size()
					foot.position = Vector2((size.x - foot.size.x) * 0.5, size.y - foot.size.y - 6.0).round()).call_deferred()

func _loot_frame() -> Control:
	var lf: Dictionary = LOOT_FRAME
	var fsize: Vector2 = lf["size"]
	var fin: Rect2 = lf["in"]
	var box := Control.new()
	box.custom_minimum_size = fsize
	box.size = fsize
	box.add_child(_tex_rect(String(lf["tex"]), fsize))
	var dims: Vector2i = Game._dims("loot")
	var gc := _grid_canvas("loot")
	gc.position = (fin.position + (fin.size - Vector2(dims.x * CELL, dims.y * CELL)) * 0.5).round()
	box.add_child(gc)
	# 아래 놋쇠 판 두 개: 상자 이름 · 칸 수
	var used: int = Game.cells_used("loot")
	var ptxt := [String(Zone.CHEST_NAMES[clampi(loot_tier, 0, 2)]), "%d / %d칸" % [used, dims.x * dims.y]]
	for pi in 2:
		var r: Rect2 = (lf["plates"] as Array)[pi]
		var pl := Label.new()
		pl.text = String(ptxt[pi])
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pl.add_theme_font_override("font", font_b)
		pl.add_theme_font_size_override("font_size", 12)
		pl.add_theme_color_override("font_color", C_BRASS_TXT)   # 밝은 놋쇠 판에 새긴 짙은 갈색 글씨 (가방 창과 같음)
		pl.position = r.position
		pl.size = r.size
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(pl)
	if used == 0:
		var em := Label.new()
		em.text = "빈 상자"
		em.add_theme_font_size_override("font_size", 15)
		em.add_theme_color_override("font_color", C_LEATHER_DIM)
		em.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		em.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		em.position = fin.position
		em.size = fin.size
		em.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(em)
	# 「모두 담기」: 상자 바로 아래 가죽 단추
	var tb := _leather_btn("모두 담기  [F]" if pc_mode else "모두 담기", _take_all, 230.0, 44.0, true)
	tb.size = Vector2(230, 44)
	tb.position = Vector2((fsize.x - 230.0) * 0.5, fsize.y + 8.0).round()
	tb.disabled = used == 0
	box.add_child(tb)
	# 뚜껑을 잡고 끌면 창이 움직인다 (PC만)
	_win_grip(box, "loot", Rect2(0, 0, fsize.x, fin.position.y - 6.0))
	return box

# ───────── 상인에게 팔기 창 = 창고 궤짝 + 가방 + 나무 판매대 (12-02 19:06 팀장님 「가방 열고 장비 팔기 인터페이스도 만들어야지」) ─────────
## 검은 창·제목 줄 없이 그림 틀 셋. 마을: 창고 궤짝(5줄 보임) + 가방 + 아래 판매대 / 미궁 떠돌이 상인: 가방 + 판매대 (창고는 못 씀)
## 판매대 그림 ui/inv_sell (1889×396, 2배 크기 · 칸 108). 안쪽 빈 자리 (74, 118) 1740×222 = 16칸×2줄. 위 널빤지(높이 59)에 이름·안내·단추
const SELL_TEX := "ui/inv_sell"
const SELL_SIZE := Vector2(944.5, 198.0)
const SELL_IN := Rect2(37.0, 59.0, 870.0, 111.0)
const SELL_RAIL_H := 59.0
const SELL_STASH_ROWS := 5      # 팔기 창에서 창고는 5줄만 보인다 (아래 판매대 자리)
const C_WOOD_TXT := Color(0.97, 0.91, 0.78)   # 나무 위 글자 (창고 이름판 글자와 같은 밝은 빛)
const C_WOOD_DIM := Color(0.86, 0.76, 0.6)

func _show_sell_b() -> void:
	var in_home: bool = main.zone != null and main.zone.zone_id == "village"
	var eq: Dictionary = Game.p["equip"]
	var with_stash: bool = not Game.in_raid()
	var pc := Control.new()
	pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.set_meta("free_layout", true)
	var tw := _sell_frame()
	var bw := _inv_bagwin(eq, in_home)
	var sw: Control = _stash_frame(Game._dims("stash"), SELL_STASH_ROWS) if with_stash else null
	# 처음 자리: 위에 창고·가방 나란히(아래를 맞춤), 그 밑에 판매대. 화면 가운데
	var gap := 8.0
	var y0 := maxf(4.0, (size.y - (BAG_U_SIZE.y + gap + SELL_SIZE.y)) * 0.5)
	var cx := size.x * 0.5
	var tp := Vector2(cx - SELL_SIZE.x * 0.5, y0 + BAG_U_SIZE.y + gap).round()
	var bp := Vector2(cx - BAG_U_SIZE.x * 0.5, y0).round()
	var sp := Vector2.ZERO
	if with_stash:
		var roww := sw.size.x + 22.0 + BAG_U_SIZE.x
		sp = Vector2(cx - roww * 0.5, y0 + BAG_U_SIZE.y - sw.size.y).round()
		bp = Vector2(cx - roww * 0.5 + sw.size.x + 22.0, y0).round()
	if pc_mode:
		if inv_pos.has("sell"):
			tp = _win_clamp(inv_pos["sell"], "sell")
		if inv_pos.has("bag"):
			bp = _win_clamp(inv_pos["bag"], "bag")
		if with_stash and inv_pos.has("stash"):
			sp = _win_clamp(inv_pos["stash"], "stash")
	tw.position = tp
	bw.position = bp
	var wins := {"sell": tw, "bag": bw}
	pc.add_child(tw)
	if with_stash:
		sw.position = sp
		pc.add_child(sw)
		wins["stash"] = sw
	pc.add_child(bw)
	if wins.has(inv_top):
		pc.move_child(wins[inv_top], -1)   # 마지막에 잡은 창이 위
	# 터치 화면: 고른 물건의 단추 줄은 화면 위 가운데 (아래는 판매대 자리)
	var foot: Control = null
	if not pc_mode and bw.get_child_count() > 0 and bw.get_child(bw.get_child_count() - 1) is PanelContainer:
		foot = bw.get_child(bw.get_child_count() - 1)
		bw.remove_child(foot)
		foot.custom_minimum_size = Vector2.ZERO
		pc.add_child(foot)
	_open_modal(pc, "inventory")
	if not pc_mode:
		var shade := ColorRect.new()
		shade.color = Color(0.03, 0.025, 0.07, 0.62)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(shade)
		move_child(shade, pc.get_index())
		pc.tree_exited.connect(shade.queue_free)
		if foot != null:
			(func() -> void:
				if is_instance_valid(foot):
					foot.reset_size()
					foot.position = Vector2((size.x - foot.size.x) * 0.5, 6.0).round()).call_deferred()

## 놋쇠 단추: 창마다 가장 중요한 단추 하나에만
func _brass_btn(text: String, fn: Callable, h := 34.0) -> Button:
	var b := _btn(text, fn, 0)
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_override("font", font_b)
	b.add_theme_font_size_override("font_size", 14)
	for stn: String in ["normal", "hover", "pressed", "disabled"]:
		var bg := Color(0.8, 0.62, 0.28)
		if stn == "hover":
			bg = Color(0.9, 0.72, 0.36)
		elif stn == "pressed":
			bg = Color(0.7, 0.53, 0.22)
		elif stn == "disabled":
			bg = Color(0.4, 0.32, 0.2, 0.85)
		b.add_theme_stylebox_override(stn, _box(bg, 6, Color(0.4, 0.27, 0.09), 12))
	b.add_theme_color_override("font_color", C_BRASS_TXT)
	b.add_theme_color_override("font_hover_color", C_BRASS_TXT)
	b.add_theme_color_override("font_pressed_color", C_BRASS_TXT)
	b.add_theme_color_override("font_disabled_color", Color(0.22, 0.17, 0.1))
	return b

func _sell_frame() -> Control:
	var box := Control.new()
	box.custom_minimum_size = SELL_SIZE
	box.size = SELL_SIZE
	box.add_child(_tex_rect(SELL_TEX, SELL_SIZE))
	var dims: Vector2i = Game._dims("sell")
	var gc := _grid_canvas("sell")
	gc.position = (SELL_IN.position + (SELL_IN.size - Vector2(dims.x * CELL, dims.y * CELL)) * 0.5).round()
	box.add_child(gc)
	if Game.sell_items.is_empty():
		var em := Label.new()
		em.text = "팔 물건을 여기에 끌어다 놓으세요  ·  우클릭으로도 올라갑니다" if pc_mode else "팔 물건을 두 번 눌러 여기에 올리세요"
		em.add_theme_font_size_override("font_size", 15)
		em.add_theme_color_override("font_color", Color(0.6, 0.55, 0.47))
		em.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		em.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		em.position = SELL_IN.position
		em.size = SELL_IN.size
		em.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(em)
	# 위 널빤지를 잡고 끌면 창이 움직인다 (PC만). 단추는 그 위에 얹는다
	_win_grip(box, "sell", Rect2(0, 0, SELL_SIZE.x, SELL_RAIL_H - 2.0))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.position = Vector2(60, 12)
	hb.size = Vector2(SELL_SIZE.x - 120.0, 34)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(hb)
	var t1 := Label.new()
	t1.text = "판매대"
	t1.add_theme_font_override("font", font_b)
	t1.add_theme_font_size_override("font_size", 17)
	t1.add_theme_color_override("font_color", C_WOOD_TXT)
	t1.add_theme_color_override("font_shadow_color", Color(0.1, 0.05, 0.02, 0.8))
	t1.add_theme_constant_override("shadow_offset_x", 0)
	t1.add_theme_constant_override("shadow_offset_y", 1)
	t1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(t1)
	var t2 := Label.new()
	t2.text = "판 돈은 가방에 금화로 · 쓰러지면 잃습니다" if Game.in_raid() else "닫으면 가방으로 돌아갑니다"
	t2.add_theme_font_size_override("font_size", 12)
	t2.add_theme_color_override("font_color", C_WOOD_DIM)
	t2.add_theme_color_override("font_shadow_color", Color(0.1, 0.05, 0.02, 0.7))
	t2.add_theme_constant_override("shadow_offset_x", 0)
	t2.add_theme_constant_override("shadow_offset_y", 1)
	t2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t2.clip_text = true
	t2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(t2)
	var where := "가방의" if Game.in_raid() else "가방과 창고의"
	var vt := Game.valuables_total()
	var vbtn := _leather_btn("귀중품 일괄 판매  +%d" % vt, _sell_valuables, 0.0, 34.0)
	vbtn.add_theme_font_size_override("font_size", 13)
	vbtn.disabled = vt <= 0
	vbtn.tooltip_text = "%s 귀중품(금반지·보석·골드바)을 한 번에 팝니다." % where
	hb.add_child(vbtn)
	var jt := Game.valuables_total(true)
	var jbtn := _leather_btn("잡동사니 일괄 판매  +%d" % jt, _sell_junk, 0.0, 34.0)
	jbtn.add_theme_font_size_override("font_size", 13)
	jbtn.disabled = jt <= 0
	jbtn.tooltip_text = "%s 잡동사니(못·뼛조각·천·도자기)를 한 번에 팝니다." % where
	hb.add_child(jbtn)
	var tot: int = Game.sell_total()
	var sbtn := _brass_btn("모두 판매  +%d 골드" % tot, _sell_all)
	sbtn.disabled = tot <= 0
	sbtn.tooltip_text = "판매대에 올린 물건을 모두 팝니다."
	hb.add_child(sbtn)
	return box


# ───────── 일반 시전: 바닥 범위 표시 (12-03 팀장님) ─────────
## 마법사 = 보라 · 검사 = 놋쇠빛. 얇은 선 + 옅은 채움. 바닥 모양을 화면에 비춰 그린다
func _draw_cast(p: Player) -> void:
	var i: int = main.pending_cast
	if i < 0:
		return
	if modal != null or p.dead or not main.normal_cast_on():
		main.pending_cast = -1
		return
	var col := Color(0.8, 0.62, 1.0) if p.is_mage() else Color(0.96, 0.8, 0.46)
	var o := p.position
	var mg: Vector3 = main.mouse_ground()
	var to := mg - o
	to.y = 0
	var dir := to.normalized() if to.length() > 0.2 else p.facing
	if p.is_mage():
		match i:
			0: _cast_rect(o, dir, MageKit.Q_RANGE, 0.8, col)
			1:
				_cast_circle(o, MageKit.W_RANGE, Color(col, 0.35), false)
				_cast_circle(o + dir * minf(to.length(), MageKit.W_RANGE), MageKit.SPREAD_R, col, true)
			2:
				var maxd := MageKit.E_RANGE * (1.3 if p.empower else 1.0)
				var dest := o
				var d := 0.25
				while d <= maxd + 0.001:
					var q := o + dir * d
					if not main.zone.can_stand(q, Player.RADIUS) or not main.zone.line_clear(o, q, 0.05):
						break
					dest = q
					d += 0.25
				_cast_rect(o, dir, maxf(0.3, (dest - o).length()), MageKit.E_WIDTH, col)
				_cast_circle(dest, 0.7, col, true)
			3:
				_cast_circle(o, MageKit.R_RANGE, Color(col, 0.35), false)
				_cast_circle(o + dir * minf(to.length(), MageKit.R_RANGE), MageKit.R_RADIUS, col, true)
	else:
		match i:
			0: _cast_cone(o, dir, 3.0, 130.0, col)
			1: _cast_rect(o, dir, 4.4, 1.0, col)
	_txt(main.world_to_screen(o) + Vector2(0, 40), "클릭: 시전 · 오른쪽 클릭: 취소", 12, Color(col, 0.9), 1, false, 3)

func _cast_ground(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Vector3 in pts:
		out.append(main.world_to_screen(Vector3(q.x, 0.05, q.z)))
	return out

func _cast_fill(pts: PackedVector2Array, col: Color) -> void:
	if pts.size() >= 3:
		draw_colored_polygon(pts, Color(col, 0.13))
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, Color(col, 0.85), 1.0, true)

func _cast_circle(c: Vector3, r: float, col: Color, fill: bool) -> void:
	var pts: Array = []
	for k in 48:
		var a := TAU * float(k) / 48.0
		pts.append(c + Vector3(cos(a) * r, 0, sin(a) * r))
	var sp := _cast_ground(pts)
	if fill:
		_cast_fill(sp, col)
	else:
		var closed := sp.duplicate()
		closed.append(sp[0])
		draw_polyline(closed, Color(col, col.a), 1.0, true)

func _cast_rect(o: Vector3, dir: Vector3, length: float, width: float, col: Color) -> void:
	var side := Vector3(-dir.z, 0, dir.x) * width * 0.5
	var head := minf(1.0, length * 0.3)
	var body := length - head
	var pts: Array = [o + side, o + dir * body + side, o + dir * body + side * 1.7, o + dir * length, o + dir * body - side * 1.7, o + dir * body - side, o - side]
	_cast_fill(_cast_ground(pts), col)

func _cast_cone(o: Vector3, dir: Vector3, r: float, ang_deg: float, col: Color) -> void:
	var base := atan2(dir.z, dir.x)
	var half := deg_to_rad(ang_deg) * 0.5
	var pts: Array = [o]
	for k in 21:
		var a := base - half + (half * 2.0) * float(k) / 20.0
		pts.append(o + Vector3(cos(a) * r, 0, sin(a) * r))
	_cast_fill(_cast_ground(pts), col)

# ───────── 은신처 연금술사: 치유 물약 만들기 (12-04 이슈 #36) ─────────
## 창고·가방의 재료를 자동으로 센다. 수량을 고르고 「만들기」 → 재료가 빠지고 물약이 는다 (성공 100%, 기다림 없음)
var _alc_n := {"lo": 1, "hi": 1}

func show_alchemy() -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", -56)
	pc.add_child(root)
	var pt := Art.tex("portraits/" + String(PORTRAITS.get("연금술사", "")))
	if pt:
		var img := TextureRect.new()
		img.texture = pt
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.custom_minimum_size = Vector2(220, 300)
		img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		img.size_flags_vertical = Control.SIZE_SHRINK_END
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.z_index = 1
		root.add_child(img)
	var roll := Control.new()
	roll.custom_minimum_size = INV_ROLL
	roll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	root.add_child(roll)
	roll.add_child(_tex_rect("ui/inv_roll", INV_ROLL))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	lv.position = Vector2(132, 34)
	lv.size = Vector2(434, 582)
	roll.add_child(lv)
	var head := HBoxContainer.new()
	lv.add_child(head)
	var t1 := Label.new()
	t1.text = "연금술사의 작업대"
	t1.add_theme_font_override("font", font_b)
	t1.add_theme_font_size_override("font_size", 22)
	t1.add_theme_color_override("font_color", C_LEATHER_TXT)
	t1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t1)
	head.add_child(_x_btn(close_modal, 36))
	var gl := Label.new()
	gl.text = _keep_words("재료만 가져오면 물약은 내가 달여 주지. 창고와 가방에 든 재료는 내가 알아서 꺼내 쓰네. 미궁 안에서는 못 만드니 출격 전에 챙기게.")
	gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gl.add_theme_font_size_override("font_size", 13)
	gl.add_theme_color_override("font_color", C_LEATHER_DIM)
	lv.add_child(gl)
	var line := ColorRect.new()
	line.color = Color(0.62, 0.45, 0.28, 0.35)
	line.custom_minimum_size = Vector2(0, 1)
	lv.add_child(line)
	for kind: String in Game.POTION_ORDER:
		lv.add_child(_alc_row(kind))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(fill)
	# 놋쇠 판: 가진 물약 · 재료
	var pp := PanelContainer.new()
	var pst := StyleBoxTexture.new()
	pst.texture = Art.tex("ui/inv_plate")
	pst.texture_margin_left = 70
	pst.texture_margin_right = 70
	pst.content_margin_left = 22
	pst.content_margin_right = 22
	pst.content_margin_top = 9
	pst.content_margin_bottom = 9
	pp.add_theme_stylebox_override("panel", pst)
	lv.add_child(pp)
	var stats := HBoxContainer.new()
	pp.add_child(stats)
	var plate := [["하급 물약", str(Game.potions("lo"))], ["중급 물약", str(Game.potions("hi"))]]
	for b: String in ["blood_herb", "life_moss", "beast_essence"]:
		plate.append([String(ItemDB.MATERIALS[b]["name"]), str(Game.count_base(b))])
	for si in plate.size():
		if si > 0:
			var dv := ColorRect.new()
			dv.color = Color(0.25, 0.16, 0.06, 0.45)
			dv.custom_minimum_size = Vector2(1, 0)
			stats.add_child(dv)
		var sc3 := VBoxContainer.new()
		sc3.add_theme_constant_override("separation", -2)
		sc3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats.add_child(sc3)
		var a1 := Label.new()
		a1.text = String(plate[si][0])
		a1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		a1.add_theme_font_size_override("font_size", 10)
		a1.add_theme_color_override("font_color", Color(0.36, 0.25, 0.1))
		sc3.add_child(a1)
		var a2 := Label.new()
		a2.text = String(plate[si][1])
		a2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		a2.add_theme_font_override("font", font_b)
		a2.add_theme_font_size_override("font_size", 17)
		a2.add_theme_color_override("font_color", C_BRASS_TXT)
		sc3.add_child(a2)
	var br := HBoxContainer.new()
	lv.add_child(br)
	var bb := _leather_btn("나가기", close_modal, 0.0, 44.0)
	bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br.add_child(bb)
	_open_modal(pc, "alchemy")

## 물약 한 줄: 그림 · 이름·효과 · 재료(보유/필요, 모자라면 붉게) · 수량 − N + · 만들기
func _alc_row(kind: String) -> Control:
	var pd: Dictionary = Game.POTIONS[kind]
	var mx := Game.brew_max(kind)
	var n := clampi(int(_alc_n.get(kind, 1)), 1, maxi(1, mx))
	_alc_n[kind] = n
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _box(Color(0.05, 0.03, 0.02, 0.42), 7, Color(0, 0, 0, 0), 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var slot := Panel.new()
	slot.custom_minimum_size = Vector2(64, 64)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.add_theme_stylebox_override("panel", _box(Color(0.04, 0.025, 0.02, 0.7), 6, Color(0, 0, 0, 0), 0))
	row.add_child(slot)
	var ptex := Art.tex("icons/" + String(pd["icon"]))
	if ptex == null:
		ptex = Art.tex("icons/potion_red")
	var ic := TextureRect.new()
	ic.texture = ptex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	slot.add_child(ic)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var nm := Label.new()
	nm.text = String(pd["name"])
	nm.add_theme_font_override("font", font_b)
	nm.add_theme_font_size_override("font_size", 15)
	nm.add_theme_color_override("font_color", C_LEATHER_TXT)
	col.add_child(nm)
	var ef := Label.new()
	ef.text = "10초 동안 최대 생명 %s%% 회복 · 가진 것 %d개" % [str(snappedf(float(pd["pct"]) * Game.potion_heal_mult(), 0.1)), Game.potions(kind)]
	ef.add_theme_font_size_override("font_size", 11)
	ef.add_theme_color_override("font_color", C_LEATHER_DIM)
	col.add_child(ef)
	var mr := HBoxContainer.new()
	mr.add_theme_constant_override("separation", 8)
	col.add_child(mr)
	var rc: Dictionary = pd["recipe"]
	for b: String in rc:
		var need := int(rc[b]) * n
		var have := Game.count_base(b)
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		mr.add_child(cell)
		var mt := Art.tex("icons/" + b)
		if mt:
			var mi := TextureRect.new()
			mi.texture = mt
			mi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			mi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			mi.custom_minimum_size = Vector2(22, 22)
			mi.tooltip_text = String(ItemDB.MATERIALS[b]["name"])
			cell.add_child(mi)
		var ml := Label.new()
		ml.text = ("%d/%d" % [have, need]) if mt else ("%s %d/%d" % [String(ItemDB.MATERIALS[b]["name"]), have, need])
		ml.tooltip_text = String(ItemDB.MATERIALS[b]["name"])
		ml.mouse_filter = Control.MOUSE_FILTER_STOP
		ml.add_theme_font_override("font", font_b)
		ml.add_theme_font_size_override("font_size", 12)
		ml.add_theme_color_override("font_color", C_PRICE if have >= need else C_PRICE_NO)
		cell.add_child(ml)
	# 오른쪽: 수량 − N + · 만들기
	var rt := VBoxContainer.new()
	rt.add_theme_constant_override("separation", 6)
	rt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(rt)
	var qr := HBoxContainer.new()
	qr.add_theme_constant_override("separation", 4)
	rt.add_child(qr)
	var minus := _leather_btn("−", func() -> void:
		_alc_n[kind] = maxi(1, n - 1)
		show_alchemy(), 32.0, 30.0)
	minus.disabled = n <= 1
	qr.add_child(minus)
	var ql := Label.new()
	ql.text = str(n)
	ql.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ql.custom_minimum_size = Vector2(30, 0)
	ql.add_theme_font_override("font", font_b)
	ql.add_theme_font_size_override("font_size", 16)
	ql.add_theme_color_override("font_color", C_LEATHER_TXT)
	qr.add_child(ql)
	var plus := _leather_btn("+", func() -> void:
		_alc_n[kind] = mini(maxi(1, mx), n + 1)
		show_alchemy(), 32.0, 30.0)
	plus.disabled = n >= mx
	qr.add_child(plus)
	var mk := _leather_btn("만들기", _alc_brew.bind(kind, n), 104.0, 34.0, true)
	mk.disabled = mx < n or mx <= 0
	rt.add_child(mk)
	return box

func _alc_brew(kind: String, n: int) -> void:
	if Game.brew(kind, n):
		main.sfx.play("potion")
		add_log("%s %d개를 만들었습니다." % [String(Game.POTIONS[kind]["name"]), n], Color(0.55, 1.0, 0.6))
		_alc_n[kind] = 1
	else:
		add_log("재료가 모자랍니다.", Color(1, 0.6, 0.5))
	show_alchemy()
