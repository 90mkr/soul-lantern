class_name HudSkin
## 늘 보이는 화면의 가죽·놋쇠 꾸밈 (이슈 #28 화면 개편 1단계, 12-02 팀장님 「진행해」)
## 원칙: 그림 틀을 더하지 않고 상자를 뺀다 — 남색 상자·파란 선 대신 놋쇠 테, 가죽 쪽지, 호박색 불빛.
## 보라색은 영혼·랜턴에만 쓴다. 수치·규칙은 여기서 바꾸지 않는다 (그리기만).
## hud.gd 의 _draw 안에서 부른다 (h = Hud).

const BRASS := Color(0.80, 0.62, 0.30)       # 놋쇠
const BRASS_HI := Color(0.97, 0.84, 0.52)    # 놋쇠 밝은 곳
const BRASS_DK := Color(0.34, 0.23, 0.10)    # 놋쇠 어두운 곳
const BRASS_LINE := Color(0.62, 0.45, 0.28)  # 가죽 단추 테와 같은 색
const INK := Color(0.2, 0.13, 0.06)          # 놋쇠 위 글자 (꼬리표·놋쇠 판과 같음)
const TXT := Color(0.96, 0.91, 0.80)         # 화면 위 밝은 글자
const TXT_DIM := Color(0.80, 0.72, 0.60)     # 화면 위 흐린 글자
const SHADE := Color(0.08, 0.05, 0.035)      # 어두운 바탕 (막대 홈·단추 바닥)
const C_TIME := Color(0.5, 0.82, 1.0)        # 미궁 시간: 원래의 푸른빛 (12-02 19:44 팀장님)
const SOUL := Color(0.74, 0.58, 1.0)         # 영혼빛
const C_HP := Color(0.82, 0.24, 0.20)
const C_EXP := Color(0.86, 0.78, 0.60)       # 메인 경험치 (가죽 글자색)
const C_RUN := Color(1.0, 0.80, 0.35)        # 미궁 레벨 (금빛)

const FACE_R := 32.0     # 영웅 얼굴 원 반지름 (지름 64)
const RING_K := 0.84     # 놋쇠 테 그림에서 안쪽 구멍 반지름 / 바깥 반지름

static var _plate: StyleBoxFlat

## 막대: 놋쇠 선 1px + 어두운 홈 + 채움 (위는 밝게, 아래는 어둡게 해 볼록해 보이게)
static func bar(h: Hud, r: Rect2, k: float, c: Color) -> void:
	k = clampf(k, 0.0, 1.0)
	h.draw_rect(r.grow(1.0), Color(BRASS_LINE, 0.92))
	h.draw_rect(r, Color(SHADE, 0.94))
	if k <= 0.0:
		return
	var f := Rect2(r.position, Vector2(maxf(1.0, r.size.x * k), r.size.y))
	h.draw_rect(f, c)
	if r.size.y >= 8.0:
		h.draw_rect(Rect2(f.position, Vector2(f.size.x, maxf(1.0, floorf(r.size.y * 0.3)))), Color(1, 1, 1, 0.17))
		var dh := maxf(1.0, floorf(r.size.y * 0.25))
		h.draw_rect(Rect2(f.position + Vector2(0, r.size.y - dh), Vector2(f.size.x, dh)), Color(0, 0, 0, 0.2))

## 놋쇠 테 (그림). radius = 테 안쪽에 담기는 원의 반지름
static func ring(h: Hud, c: Vector2, radius: float, mod := Color(1, 1, 1)) -> void:
	var t: Texture2D = Art.tex("ui/hud_ring" if radius >= 40.0 else "ui/hud_ring_s")
	if t == null:
		h.draw_arc(c, radius, 0, TAU, 48, Color(BRASS.r, BRASS.g, BRASS.b, mod.a), 3.0, true)
		return
	var rr := radius / RING_K
	h.draw_texture_rect(t, Rect2(c - Vector2(rr, rr), Vector2(rr, rr) * 2.0), false, mod)

## 영웅 얼굴 원 + 놋쇠 테
static func medal(h: Hud, c: Vector2, radius: float, face: Texture2D) -> void:
	h.draw_circle(c + Vector2(0, 2), radius / RING_K, Color(0, 0, 0, 0.35))
	h.draw_circle(c, radius, Color(0.12, 0.08, 0.06))
	if face != null:
		h._icon_circle(c, radius, face)
	ring(h, c, radius)

## 레벨 놋쇠 딱지 (둥근 놋쇠 단추 모양에 숫자)
static func level_badge(h: Hud, c: Vector2, text: String) -> void:
	h.draw_circle(c + Vector2(0, 1.5), 12.5, Color(0, 0, 0, 0.45))
	h.draw_circle(c, 12.0, BRASS_DK)
	h.draw_circle(c, 10.6, BRASS)
	h.draw_arc(c, 8.8, PI * 1.12, PI * 1.88, 12, Color(BRASS_HI, 0.85), 1.5, true)
	h._txt(c + Vector2(0, 4.5 if text.length() < 3 else 4.0), text, 13 if text.length() < 3 else 10, INK, 1, true)

## 놋쇠 판 (오른쪽 위 단추의 단축키 딱지 등 작은 판)
static func plate() -> StyleBoxFlat:
	if _plate == null:
		_plate = StyleBoxFlat.new()
		_plate.bg_color = BRASS
		_plate.border_color = BRASS_DK
		_plate.set_border_width_all(1)
		_plate.set_corner_radius_all(4)
		_plate.anti_aliasing = true
	return _plate

static func _icon(h: Hud, key: String, pos: Vector2, px: float) -> void:
	var t: Texture2D = Art.tex(key)
	if t != null:
		h.draw_texture_rect(t, Rect2(pos, Vector2(px, px)), false)

## 왼쪽 위: 내 정보. 남색 상자 없이 얼굴 원 + 레벨 딱지 + 막대
static func draw_status(h: Hud, hpk: float) -> void:
	var hero := String(Game.p.get("hero", "knight"))
	var c := Vector2(20.0 + FACE_R, 20.0 + FACE_R)
	medal(h, c, FACE_R, Art.tex("portraits/hero_%s_s" % hero))
	level_badge(h, c + Vector2(25, 27), str(Game.level()))
	var x := 100.0
	var bw := 220.0
	h._txt(Vector2(x, 40), String(ModelActor.HERO_NAMES.get(hero, "영웅")), 18, TXT, 0, true, 4)
	h._txt(Vector2(x + bw, 40), "가방 %d/%d칸" % [Game.cells_used("bag"), Game.cells_total("bag")], 12, TXT_DIM, 2, false, 3)
	bar(h, Rect2(x, 48, bw, 16), hpk, C_HP)
	h._txt(Vector2(x + bw * 0.5, 60.5), "%d / %d" % [int(Game.p["hp"]), int(Game.max_hp())], 12, Color(1, 1, 1), 1, true, 3)
	bar(h, Rect2(x, 68, bw, 4), float(Game.p["exp"]) / Game.exp_need(), C_EXP)
	if Game.in_raid():
		# 미궁 레벨 (이번 출격에서만 유지)
		h._txt(Vector2(x, 92), "미궁 레벨 %d" % Game.run_level(), 14, Color(1.0, 0.88, 0.45), 0, true, 3)
		bar(h, Rect2(x + 92, 83, bw - 92, 5), float(Game.raid.get("rexp", 0.0)) / Game.run_exp_need(), C_RUN)
		# 영혼 (보랏빛 불꽃) · 잡은 수
		_icon(h, "ui/hud_ic_soul", Vector2(20, 104), 22)
		var st := str(Game.raid_souls())
		h._txt(Vector2(46, 122), st, 17, Color(0.86, 0.76, 1.0), 0, true, 4)
		var sw := h.font_b.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		h._txt(Vector2(46 + sw + 14, 121), "잡은 수 %d" % int(Game.raid.get("kills", 0)), 13, TXT_DIM, 0, false, 3)
	else:
		_icon(h, "ui/hud_ic_gold", Vector2(20, 104), 22)
		h._txt(Vector2(46, 122), h._comma(int(Game.p["gold"])), 17, Color(1.0, 0.85, 0.4), 0, true, 4)

## 위 가운데: 미궁 시간 (= 랜턴 기름). (12-02 19:44 팀장님 아이디어 → 19:54 가안 2로 결정)
## 원래의 푸른빛 + 혼 아이콘이 점점 떨어지는 식: 혼 하나 = 2분, 오른쪽부터 하나씩 작아지고 흐려지다 떨어진다.
## 마지막 하나(남은 2분 = 달라붙는 혼령)는 보랏빛. 남은 시간 글자는 오른쪽에.
const HON_STEP := 120.0   # 혼 하나가 버티는 시간(초) — TIME_STAGES 의 2분 기믹과 같은 값
## (12-02 23:17 팀장님) 남은 랜턴 시간은 화면에 보이지 않는다 — 2분 종소리·혼령·「랜턴이 꺼졌다」 알림으로만 안다
const SHOW_OIL := false
static func draw_oil(h: Hud) -> void:
	var cx := h.size.x * 0.5
	var oil := float(Game.raid.get("oil", 0.0))
	if oil <= 0.0:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.01)
		h._txt(Vector2(cx, 74), "랜턴이 꺼졌다 · 어서 탈출하라", 17, Color(1.0, 0.4, 0.35, 0.6 + 0.4 * pulse), 1, true, 4)
		return
	if not SHOW_OIL:
		return
	var om := maxf(1.0, float(Game.raid.get("oil_max", 1.0)))
	var low: bool = Game.time_stage() > 0
	var tms := float(Time.get_ticks_msec())
	var oc := C_TIME
	if low:
		oc = SOUL.lerp(Color(0.92, 0.82, 1.0), (0.5 + 0.5 * sin(tms * 0.006)) * 0.35)
	var n := clampi(int(ceil(maxf(om, oil) / HON_STEP)), 1, 12)
	var step := 27.0 if n <= 9 else 24.0   # 기름을 보충해 혼이 많아지면 촘촘히 (왼쪽 「능력 고르기」 판과 안 닿게)
	var hs := 26.0 if n <= 9 else 24.0
	var total := n * step
	var x0 := cx - total * 0.5 - 12.0
	var yc := 64.0
	var live := oil / HON_STEP   # 남은 혼 수 (소수 포함)
	var blue: Texture2D = Art.tex("ui/hud_ic_hon")
	var violet: Texture2D = Art.tex("ui/hud_ic_soul")
	for i in n:
		var c := Vector2(x0 + step * (float(i) + 0.5), yc)
		# 혼이 있던 자리: 작은 놋쇠 받침
		h.draw_circle(c + Vector2(0, 9), 3.2, Color(SHADE, 0.75))
		h.draw_arc(c + Vector2(0, 9), 3.2, 0, TAU, 12, Color(BRASS_LINE, 0.8), 1.0, true)
		var fill := clampf(live - float(i), 0.0, 1.0)
		if fill <= 0.0:
			continue
		var sc := 0.55 + 0.45 * fill
		var al := 0.45 + 0.55 * fill
		var drop := (1.0 - fill) * 5.0
		if i == 0:
			# 마지막 혼(남은 2분)은 끝까지 또렷하게: 덜 줄고 덜 흐려진다
			sc = 0.8 + 0.2 * fill
			al = 0.8 + 0.2 * fill
			drop = 0.0
		var left := fill * HON_STEP          # 이 혼이 꺼지기까지 남은 초
		if left < 2.0 and i > 0:
			# 꺼지기 직전 2초: 아래로 떨어지며 사라진다
			var ft := 1.0 - left / 2.0
			drop += 16.0 * ft * ft
			al *= 1.0 - ft
		var bob := sin(tms * 0.004 + float(i) * 0.9) * 1.2
		var t: Texture2D = violet if (low and i == 0) else blue
		if t != null:
			var sz := hs * sc
			h.draw_texture_rect(t, Rect2(c.x - sz * 0.5, c.y + 8.0 - sz + drop + bob, sz, sz), false, Color(1, 1, 1, al))
	h._txt(Vector2(x0 + total + 10.0, yc + 10.0), "%d:%02d" % [int(oil) / 60, int(oil) % 60], 16, oc, 0, true, 3)

## 조작 안내: 작은 석판 (폭 260 · 글자 13) — 글 창과 같은 황혼빛 석판
static func draw_guide(h: Hud, hh: float) -> void:
	if not h.show_guide:
		h._txt(Vector2(20, hh - 20), "F1  조작 안내", 13, TXT_DIM, 0, false, 3)
		return
	var rows: int = Hud.GUIDE.size()
	var step := 21.0
	var top := hh - 46.0 - rows * step
	var box := Rect2(14, top - 46, 260, rows * step + 78)   # 놋쇠 선(가장자리에서 14~18 안쪽)에 글자가 닿지 않게 여백을 둔다
	h.draw_style_box(panel_box(), box)
	h._txt(Vector2(40, top - 8), "조작 안내", 14, PAN_TITLE, 0, true)
	h._txt(Vector2(248, top - 8), "F1 숨기기", 11, PAN_DIM, 2)
	h.draw_rect(Rect2(40, top + 1, 208, 1), Color(BRASS_LINE, 0.45))
	for i in rows:
		var y := top + 20.0 + i * step
		h._txt(Vector2(40, y), String(Hud.GUIDE[i][0]), 13, PAN_DIM)
		h._txt(Vector2(116, y), String(Hud.GUIDE[i][1]), 13, PAN_TXT, 0, true)

## 오른쪽 위 단추 넷이 올라가는 작은 석판 (글 창 석판을 절반 크기로 줄인 그림 — 놋쇠 선이 7~9 안쪽)
static var _strip_sb: StyleBox
static func draw_top_strip(h: Hud, btns: Array) -> void:
	var r := Rect2()
	var xs: Array[float] = []
	for b: Button in btns:
		if b.visible:
			r = Rect2(b.position, b.size) if xs.is_empty() else r.merge(Rect2(b.position, b.size))
			xs.append(b.position.x)
	if xs.is_empty():
		return
	if _strip_sb == null:
		var t: Texture2D = Art.tex("ui/ui_slate_s")
		if t != null:
			var sb := StyleBoxTexture.new()
			sb.texture = t
			sb.set_texture_margin_all(15.0)
			_strip_sb = sb
		else:
			_strip_sb = panel_box()
	h.draw_style_box(_strip_sb, r.grow_individual(13, 10, 13, 10))
	xs.sort()
	for i in range(1, xs.size()):   # 단추 사이 가는 놋쇠 선
		h.draw_rect(Rect2(xs[i] - 4.0, r.position.y + 8.0, 1, r.size.y - 16.0), Color(BRASS_LINE, 0.4))

## 오른쪽 위 그림 단추 (44): 석판 위 그림 + (PC) 놋쇠 단축키 딱지
static func icon_button(h: Hud, b: Button, icon_key: String, key: String, tip: String) -> void:
	b.text = ""
	b.set_meta("icon_btn", true)
	b.tooltip_text = tip + ("  ·  " + key if key != "" and h.pc_mode else "")
	b.custom_minimum_size = Vector2(44, 44)
	b.size = Vector2(44, 44)
	# (12-02 20:52 팀장님) 오른쪽 위 단추도 글 창과 같은 황혼빛 석판 — 둥근 놋쇠 테를 떼고, 단추 넷을 작은 석판 한 장(draw_top_strip)에 올린다
	for stn: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		if stn == "hover":
			sb.bg_color = Color(BRASS, 0.16)
		elif stn == "pressed":
			sb.bg_color = Color(BRASS, 0.30)
		sb.set_corner_radius_all(7)
		sb.anti_aliasing = true
		if stn == "focus":
			sb.draw_center = false
		b.add_theme_stylebox_override(stn, sb)
	var ic := TextureRect.new()
	ic.texture = Art.tex(icon_key)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.position = Vector2(7, 7)
	ic.size = Vector2(30, 30)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	if key != "" and h.pc_mode:
		var kp := PanelContainer.new()
		var ks: StyleBoxFlat = plate().duplicate()
		ks.content_margin_left = 4
		ks.content_margin_right = 4
		ks.content_margin_top = 0
		ks.content_margin_bottom = 0
		kp.add_theme_stylebox_override("panel", ks)
		kp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kl := Label.new()
		kl.text = key
		kl.add_theme_font_override("font", h.font_b)
		kl.add_theme_font_size_override("font_size", 11)
		kl.add_theme_color_override("font_color", INK)
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kp.add_child(kl)
		b.add_child(kp)
		kp.reset_size()
		kp.position = Vector2(43.0 - kp.size.x, 30.0)   # 석판 놋쇠 선 안쪽에 딱지가 들어오게

## 가죽 단추 꾸밈 (말 걸기 단추 등 이미 있는 단추에 입힌다 — 상점 가죽 단추와 같은 색)
static func leather_style(h: Hud, b: Button, fsize: int) -> void:
	b.add_theme_font_override("font", h.font_b)
	b.add_theme_font_size_override("font_size", fsize)
	for stn: String in ["normal", "hover", "pressed", "disabled"]:
		var bg := Color(0.22, 0.14, 0.09, 0.96)
		if stn == "hover" or stn == "pressed":
			bg = Color(0.32, 0.21, 0.13, 0.98)
		b.add_theme_stylebox_override(stn, h._box(bg, 8, BRASS_LINE, 10))
	b.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.75))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.92, 0.75))

## 놋쇠 판 단추 꾸밈 (「능력 고르기」 이름판 · 창의 주 단추)
static func brass_style(h: Hud, b: Button, fsize: int, padx := 10, pad_top := 3, pad_bottom := 3) -> void:
	b.add_theme_font_override("font", h.font_b)
	b.add_theme_font_size_override("font_size", fsize)
	for stn: String in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = BRASS if stn == "normal" else BRASS_HI
		sb.border_color = BRASS_DK
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4 if padx <= 10 else 8)
		sb.content_margin_left = padx
		sb.content_margin_right = padx
		sb.content_margin_top = pad_top
		sb.content_margin_bottom = pad_bottom
		b.add_theme_stylebox_override(stn, sb)
	for cn: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(cn, INK)

# ───────── 글 창: 황혼빛 석판 (화면 개편 2단계) ─────────
## 지나온 길 (12-02 팀장님): 가죽 판 「너무너무 갈색」 → 양피지 「너무 구불구불」 → 황혼빛 회색지 「너무 별론데 … 너가 어울릴 것 같은 걸로」
## → 김부장 선택: 미궁의 돌과 같은 결의 어두운 석판. 가장자리 반듯, 안쪽에 가는 놋쇠 선, 아래쪽에만 옅은 노을빛(황혼).
## 재료 나눔: 가죽 = 장비·가방·상점 / 나무와 쇠 = 상자·창고·판매대 / 놋쇠 = 숫자·이름판·주 단추 / 석판 = 안내·대화·메뉴·설정
const PAN_TITLE := Color(0.97, 0.87, 0.66)    # 석판 위 제목 (놋쇠빛)
const PAN_TXT := Color(0.92, 0.89, 0.83)      # 석판 위 글 (따뜻한 흰색)
const PAN_DIM := Color(0.63, 0.62, 0.63)      # 석판 위 흐린 글
static var _ptheme: Theme
static var _panel_sb: StyleBox

## 늘어나는 석판 (가장자리 30은 그대로 두고 가운데만 늘어난다 — 놋쇠 선은 가장자리에서 14~18 안쪽)
static func panel_box() -> StyleBox:
	if _panel_sb == null:
		var t: Texture2D = Art.tex("ui/ui_slate")
		if t != null:
			var sb := StyleBoxTexture.new()
			sb.texture = t
			sb.set_texture_margin_all(30.0)
			_panel_sb = sb
		else:
			var fb := StyleBoxFlat.new()
			fb.bg_color = Color(0.17, 0.19, 0.23, 0.98)
			fb.border_color = BRASS_LINE
			fb.set_border_width_all(1)
			fb.set_corner_radius_all(6)
			_panel_sb = fb
	return _panel_sb

## 석판 창 안에서 쓰는 꾸밈 묶음: 창 바탕 = 석판, 단추 = 돌에 판 홈 + 놋쇠 선, 글자 = 따뜻한 흰색
static func panel_theme(_h: Hud) -> Theme:
	if _ptheme != null:
		return _ptheme
	var th := Theme.new()
	var pb: StyleBox = panel_box().duplicate()
	pb.content_margin_left = 40
	pb.content_margin_right = 40
	pb.content_margin_top = 32
	pb.content_margin_bottom = 38
	th.set_stylebox("panel", "PanelContainer", pb)
	for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.05, 0.07, 0.5)
		sb.border_color = Color(BRASS_LINE, 0.9)
		if st == "hover":
			sb.bg_color = Color(0.62, 0.45, 0.28, 0.24)
			sb.border_color = BRASS
		elif st == "pressed":
			sb.bg_color = Color(0.62, 0.45, 0.28, 0.38)
			sb.border_color = BRASS
		elif st == "disabled":
			sb.bg_color = Color(0.04, 0.05, 0.07, 0.3)
			sb.border_color = Color(BRASS_LINE, 0.35)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 9
		sb.content_margin_bottom = 9
		if st == "focus":
			sb.draw_center = false
			sb.border_color = Color(BRASS_HI, 0.8)
		th.set_stylebox(st, "Button", sb)
	th.set_color("font_color", "Button", PAN_TXT)
	th.set_color("font_hover_color", "Button", Color(1.0, 0.94, 0.80))
	th.set_color("font_pressed_color", "Button", Color(1.0, 0.94, 0.80))
	th.set_color("font_focus_color", "Button", Color(1.0, 0.94, 0.80))
	th.set_color("font_disabled_color", "Button", Color(PAN_DIM, 0.7))
	th.set_color("font_color", "Label", PAN_TXT)
	# 밀대(설정): 돌에 판 홈 + 놋쇠 채움 + 놋쇠 손잡이
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(0.03, 0.04, 0.05, 0.6)
	groove.border_color = Color(BRASS_LINE, 0.6)
	groove.set_border_width_all(1)
	groove.set_corner_radius_all(4)
	groove.content_margin_top = 4
	groove.content_margin_bottom = 4
	th.set_stylebox("slider", "HSlider", groove)
	for gn: String in ["grabber_area", "grabber_area_highlight"]:
		var ga := StyleBoxFlat.new()
		ga.bg_color = Color(0.70, 0.52, 0.24) if gn == "grabber_area" else BRASS
		ga.set_corner_radius_all(4)
		th.set_stylebox(gn, "HSlider", ga)
	var knob := _knob(BRASS)
	th.set_icon("grabber", "HSlider", knob)
	th.set_icon("grabber_highlight", "HSlider", _knob(BRASS_HI))
	th.set_icon("grabber_disabled", "HSlider", knob)
	_ptheme = th
	return th

## 밀대 손잡이: 놋쇠 동그라미 (지름 18)
static func _knob(c: Color) -> ImageTexture:
	var d := 36
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var ctr := Vector2(d * 0.5, d * 0.5)
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5, y + 0.5).distance_to(ctr)
			var a := clampf(d * 0.5 - dist, 0.0, 1.0)
			var col := BRASS_DK if dist > d * 0.5 - 3.0 else c
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	img.resize(18, 18, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)

## 석판 창을 열 때 한 번 훑는다: 단추 높이 50 → 46
static func fit_panel(n: Node) -> void:
	for c: Node in n.get_children():
		if c is Button and is_equal_approx((c as Button).custom_minimum_size.y, 50.0):
			(c as Button).custom_minimum_size.y = 46.0
		fit_panel(c)

## 설정의 켜짐/꺼짐 단추: 켜짐 = 놋쇠 판, 꺼짐 = 돌에 판 홈 + 흐린 선 (둥글기는 다른 단추와 같은 8)
static func toggle_style(h: Hud, b: Button, on: bool) -> void:
	for stn: String in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		if on:
			sb.bg_color = BRASS if stn == "normal" else BRASS_HI
			sb.border_color = BRASS_DK
		else:
			sb.bg_color = Color(0.04, 0.05, 0.07, 0.5) if stn == "normal" else Color(0.62, 0.45, 0.28, 0.24)
			sb.border_color = Color(BRASS_LINE, 0.5)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		b.add_theme_stylebox_override(stn, sb)
	if on:
		b.add_theme_font_override("font", h.font_b)
	for cn: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(cn, INK if on else PAN_DIM)
