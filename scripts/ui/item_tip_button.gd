## 물건 칸 단추 — 마우스를 올리면 메이플식 비교창을 띄운다
## 왼쪽: 보고 있는 물건 / 오른쪽: 같은 부위에 낀 장비 (어두운 창)
## 숫자는 소울 랜턴 부위 영혼(%)까지 넣은 실제 적용 수치
class_name ItemTipButton
extends Button

var tip_it: Dictionary = {}
var tip_src := ""
var tip_hint := ""   # 조작 표기 (PC): 「R 회전 · 우클릭 장착 · P 판매」

const C_BG := Color(0.086, 0.082, 0.075, 0.97)
const C_BG_EQ := Color(0.066, 0.063, 0.058, 0.95)
const C_LINE := Color(0.23, 0.22, 0.19)
const C_LINE_ON := Color(0.49, 0.42, 0.24)
const C_TEXT := Color(0.9, 0.89, 0.85)
const C_DIM := Color(0.64, 0.62, 0.56)
const C_UP := Color(0.5, 0.85, 0.54)
const C_DN := Color(1.0, 0.54, 0.48)
const C_GOLD := Color(0.91, 0.78, 0.4)

func _make_custom_tooltip(_for_text: String) -> Object:
	if tip_it.is_empty():
		return null
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	var other := _worn_other()
	root.add_child(_panel(tip_it, true, other))
	if not other.is_empty():
		root.add_child(_panel(other, false, {}))
	# 기본 툴팁 틀은 지운다 (상자 안 상자가 되지 않게)
	root.tree_entered.connect(func() -> void:
		var win := root.get_parent()
		if win is PopupPanel:
			(win as PopupPanel).add_theme_stylebox_override("panel", StyleBoxEmpty.new()))
	return root

## 같은 부위에 낀 장비 (자기 자신·룬·귀중품·재료는 비교 안 함)
func _worn_other() -> Dictionary:
	if tip_src == "equip" or tip_src == "rune":
		return {}
	if ItemDB.is_rune(tip_it) or ItemDB.is_loot_only(tip_it):
		return {}
	var slot := String(tip_it.get("slot", ""))
	var eq: Dictionary = Game.p.get("equip", {})
	var w: Variant = eq.get(slot, {})
	if typeof(w) != TYPE_DICTIONARY or (w as Dictionary).is_empty():
		return {}
	if int((w as Dictionary).get("uid", -1)) == int(tip_it.get("uid", -2)):
		return {}
	return w

# ───────── 능력 목록: [[이름, 값, 단위, 높을수록 좋음]] (부위 영혼 포함) ─────────
func _stats(it: Dictionary) -> Array:
	var out: Array = []
	var slot := String(it.get("slot", ""))
	var m := Game.soul_mult(slot) if slot in ["armor", "helm", "gloves", "boots", "ring"] else 1.0
	if ItemDB.is_ring(it):
		var gd: Dictionary = ItemDB.RINGS.get(String(it.get("base", "")), {})
		if not gd.is_empty():
			var f := String(gd["fmt"])
			var unit := "%" if f.ends_with("%%") else ("m" if f.ends_with("m") else "")
			var lab := String(gd["label"])
			if String(gd["stat"]) == "cdr":
				lab = "기술 대기 감소"
			out.append([lab, float(it.get(String(gd["stat"]), 0.0)) * m, unit])
		return out
	if String(it.get("slot", "")) == "bag":
		out.append(["가방 칸", float(ItemDB.bag_cells(it)), "칸"])
		return out
	for k: Array in [["atk", "공격", ""], ["def", "방어", ""], ["hp", "생명", ""], ["aspd", "공격 속도", "%"], ["speed", "이동 속도", "%"]]:
		var v := float(it.get(k[0], 0.0))
		if v > 0.0:
			out.append([k[1], v * m, k[2]])
	return out

static func _num(v: float, unit: String) -> String:
	var s := ("%d" % int(roundf(v))) if absf(v - roundf(v)) < 0.05 else ("%.1f" % v)
	return s + unit

# ───────── 창 하나 ─────────
func _panel(it: Dictionary, on: bool, other: Dictionary) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BG if on else C_BG_EQ
	sb.border_color = C_LINE_ON if on and not other.is_empty() else C_LINE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.set_content_margin_all(12)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(250, 0)
	pc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN   # 착용 중 창은 내용만큼만
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	pc.add_child(v)

	# 머리: 그림 + 이름(등급 색)·종류 + 꼬리표
	var hd := HBoxContainer.new()
	hd.add_theme_constant_override("separation", 10)
	hd.add_child(_icon_box(it))
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 0)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nv.add_child(_lab(String(it.get("name", "")), 17, ItemDB.color(it)))
	var kind := ItemDB.title(it).get_slice("]", 0).trim_prefix("[")
	var sub := kind
	if ItemDB.SLOT_NAMES.has(String(it.get("slot", ""))) and not ItemDB.is_loot_only(it):
		sub += " · " + String(ItemDB.SLOT_NAMES[String(it["slot"])])
	nv.add_child(_lab(sub, 12, C_DIM))
	hd.add_child(nv)
	if not other.is_empty() or not on or tip_src == "equip":
		var tg := _lab("보는 중" if (on and tip_src != "equip") else "착용 중", 12, C_DIM)
		tg.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		hd.add_child(tg)
	v.add_child(hd)

	# 전투력 변화 (보는 창에서 비교할 때만)
	if on and not other.is_empty():
		v.add_child(_gap(4))
		v.add_child(_power_box(it, other))

	v.add_child(_gap(4))
	var st := _stats(it)
	if ItemDB.is_loot_only(it):
		_loot_lines(v, it)
	elif ItemDB.is_rune(it):
		# 룬: 능력마다 한 줄 + 범위. 고점(상위 20%)에 가까우면 밝은 금색
		for rk: String in ItemDB.rune_opts(it):
			var inf: Dictionary = ItemDB.RUNE_STAT_INFO[rk]
			var rg: Array = ItemDB.RUNE_RANGES[rk][clampi(int(it.get("rarity", 0)), 0, 2)]
			var fmt := String(inf["fmt"])
			var val := (fmt % float(it.get(rk, 0.0))) + "  (" + (fmt % float(rg[0])).trim_prefix("+") + "~" + (fmt % float(rg[1])).trim_prefix("+") + ")"
			var hi := ItemDB.rune_roll_pct(it, rk) >= 0.8
			v.add_child(_row(String(inf["label"]), val, C_GOLD if hi else C_TEXT))
		var rsz := ItemDB.size(it)
		var rnote := "크기 %d×%d" % [rsz.x, rsz.y]
		if not String(it.get("base", "")) in ItemDB.RUNE_NO_HALF:
			rnote += " · 같은 룬 두 번째부터 절반"
		else:
			rnote += " · 여러 개 껴도 전부 적용"
		v.add_child(_para(rnote, C_DIM))
	elif ItemDB.is_gear(it):
		# 방어구 (12-02): 능력마다 한 줄 + 범위 (부위 영혼 포함 값). 고점(상위 20%)이면 금색
		var gm := Game.soul_mult(String(it.get("slot", "")))
		for gk: String in ItemDB.gear_stats(it):
			var gi: Dictionary = ItemDB.GEAR_STAT_INFO[gk]
			var unit := "%" if gk in ["aspd", "speed"] else ""
			var gval := _num(float(it[gk]) * gm, unit)
			var grg := ItemDB.gear_range(it, gk)
			if not ItemDB.is_starter(it) and not grg.is_empty():
				gval += "  (%s~%s)" % [_num(float(grg[0]), unit).trim_prefix("+"), _num(float(grg[1]), unit).trim_prefix("+")]
			var ghi := not ItemDB.is_starter(it) and ItemDB.gear_roll_pct(it, gk) >= 0.8
			v.add_child(_row(String(gi["label"]), gval, C_GOLD if ghi else C_TEXT))
		var gsz := ItemDB.size(it)
		var gnote := "크기 %d×%d" % [gsz.x, gsz.y]
		if ItemDB.is_starter(it):
			gnote += " · 초심자 장비 (고정 수치, 되팔면 1골드)"
		elif gm > 1.0:
			gnote += " · %s %s 포함" % [String(Game.LANTERN[String(it["slot"])]["name"]), String(Game.LANTERN[String(it["slot"])]["fmt"]) % Game.lantern_val(String(it["slot"]))]
		v.add_child(_para(gnote, C_DIM))
	elif st.is_empty():
		v.add_child(_para(ItemDB.stat_text(it), C_TEXT))
	else:
		for s: Array in st:
			v.add_child(_row(String(s[0]), _num(float(s[1]), String(s[2])), C_TEXT))
		if it.has("sp"):
			v.add_child(_para(String(ItemDB.RING_SPECIALS.get(String(it["sp"]), "")), C_GOLD))

	# 바꿔 끼면
	if on and not other.is_empty():
		v.add_child(_gap(4))
		v.add_child(_line())
		v.add_child(_lab("바꿔 끼면", 12, C_DIM))
		for d: Array in _diff(it, other):
			v.add_child(_row(String(d[0]), String(d[1]), d[2]))

	v.add_child(_gap(4))
	var ft := HBoxContainer.new()
	var n := ItemDB.count(it)
	var pr := _lab(("판매가 %d 골드 (개당 %d)" % [ItemDB.sell_price(it), int(roundf(float(ItemDB.sell_price(it)) / n))]) if n > 1 else ("판매가 %d 골드" % ItemDB.sell_price(it)), 12, C_DIM)
	pr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ft.add_child(pr)
	if on and tip_hint != "":
		pass
	elif on and tip_src != "equip":
		if other.is_empty() and not ItemDB.is_loot_only(it) and not ItemDB.is_rune(it):
			ft.add_child(_lab("빈 칸에 착용 · 우클릭", 12, C_DIM))
		elif not other.is_empty():
			ft.add_child(_lab("우클릭 · 착용", 12, C_DIM))
	v.add_child(ft)
	if on and tip_hint != "":
		v.add_child(_line())
		v.add_child(_para(tip_hint, C_GOLD))
	return pc

## 전투력 변화 상자 (반지는 능력 종류가 다르면 숫자 대신 안내)
func _power_box(it: Dictionary, other: Dictionary) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.115, 0.1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	pc.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	pc.add_child(h)
	var a := _lab("전투력 변화", 12, C_DIM)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(a)
	if ItemDB.is_ring(it) and String(it.get("base", "")) != String(other.get("base", "")):
		h.add_child(_lab("능력 종류가 다름", 15, C_GOLD))
		return pc
	var slot := String(it.get("slot", ""))
	var m := Game.soul_mult(slot) if slot in ["armor", "helm", "ring"] else 1.0
	var dp := (ItemDB.power(it) - ItemDB.power(other)) * m
	if absf(dp) < 0.5:
		h.add_child(_lab("비슷함", 20, C_TEXT))
	else:
		h.add_child(_lab(("▲ +%d" if dp > 0.0 else "▼ −%d") % int(roundf(absf(dp))), 22, C_UP if dp > 0.0 else C_DN))
	return pc

## 바꿔 끼면 늘고 주는 것: [[이름, 글, 색]]
func _diff(it: Dictionary, other: Dictionary) -> Array:
	var a := _stats(it)
	var b := _stats(other)
	var out: Array = []
	var names: Array = []
	for s: Array in a + b:
		if not names.has(s[0]):
			names.append(s[0])
	for n: String in names:
		var va: Variant = null
		var vb: Variant = null
		var unit := ""
		for s: Array in a:
			if s[0] == n:
				va = float(s[1]); unit = String(s[2])
		for s: Array in b:
			if s[0] == n:
				vb = float(s[1]); unit = String(s[2])
		if va != null and vb == null:
			out.append([n, "▲ +%s 새로 생김" % _num(float(va), unit), C_UP])
		elif va == null and vb != null:
			out.append([n, "▼ −%s 사라짐" % _num(float(vb), unit), C_DN])
		else:
			var d := float(va) - float(vb)
			if absf(d) < 0.05:
				out.append([n, "그대로", C_DIM])
			elif d > 0.0:
				out.append([n, "▲ +%s" % _num(d, unit), C_UP])
			else:
				out.append([n, "▼ −%s" % _num(-d, unit), C_DN])
	# 반지 특수 효과
	var sa := String(it.get("sp", ""))
	var sbb := String(other.get("sp", ""))
	if sa != sbb:
		if sa != "":
			out.append([String(ItemDB.RING_SPECIALS.get(sa, "")).get_slice(":", 0), "▲ 새로 생김", C_UP])
		if sbb != "":
			out.append([String(ItemDB.RING_SPECIALS.get(sbb, "")).get_slice(":", 0), "▼ 사라짐", C_DN])
	return out

## 재료·잡동사니·영혼 구슬·귀중품: 줄을 나눠 보여 준다 (판매가는 맨 아래 한 번만)
func _loot_lines(v: VBoxContainer, it: Dictionary) -> void:
	var base := String(it.get("base", ""))
	if ItemDB.is_soul(it):
		# 혼: 지금은 능력 꺼짐 + 되살리면 돌아올 수치
		v.add_child(_row("지금", "능력 꺼짐", ItemDB.SOUL_COLOR))
		v.add_child(_para("되살리면 돌아올 능력", C_DIM))
		for part: String in ItemDB.stat_text(ItemDB.soul_of(it)).split("  ", false):
			if not part.begins_with("크기") and not part.begins_with("같은 룬"):
				v.add_child(_para(part, C_TEXT))
		v.add_child(_para("은신처 모르칸의 「혼 되살리기」 · %d골드 · 100%% 성공" % ItemDB.soul_cost(it), C_DIM))
		return
	if ItemDB.is_orb(it):
		v.add_child(_row("쓰임", "소울 랜턴 7단계부터", C_TEXT))
		v.add_child(_para("가방·창고에 있으면 모르칸이 강화 때 씁니다.", C_DIM))
		return
	if ItemDB.MATERIALS.has(base) or ItemDB.is_junk(it):
		v.add_child(_row("가진 개수", "%d / %d" % [ItemDB.count(it), ItemDB.stack_max(it)], C_TEXT))
	if ItemDB.MATERIALS.has(base):
		var d := String(ItemDB.MATERIALS[base]["desc"])
		v.add_child(_row("쓰임", d.get_slice(" (", 0), C_TEXT))
		if d.contains(" ("):
			v.add_child(_para("필요: " + d.get_slice(" (", 1).trim_suffix(")"), C_DIM))
		return
	if ItemDB.is_junk(it):
		v.add_child(_para("상인에게 팔아 골드로 바꿉니다.", C_DIM))
		return
	if ItemDB.is_valuable(it):
		var vs := ItemDB.size(it)
		v.add_child(_row("크기", "%d×%d" % [vs.x, vs.y], C_TEXT))
		v.add_child(_para("상인에게 팔아 골드로 바꿉니다.", C_DIM))

## 물건 그림 (등급 색 테두리)
func _icon_box(it: Dictionary) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.135, 0.12)
	sb.border_color = ItemDB.color(it)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(4)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(52, 52)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tex := Art.tex("icons/" + ItemDB.icon(it))
	if tex:
		var ic := TextureRect.new()
		ic.texture = tex
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(44, 44)
		ic.material = Art.soul_mat(it)
		pc.add_child(ic)
	return pc

# ───────── 작은 부품 ─────────
const PARA_W := 226.0
static var _pfont: Font

## 긴 글: 띄어쓰기 단위로 직접 줄을 나눈다 (고도는 한글을 글자마다 끊어서 「강 / 화」처럼 잘림)
func _para(t: String, c: Color) -> Label:
	if _pfont == null:
		_pfont = load("res://fonts/Pretendard-Regular.otf")
	var lines: Array[String] = []
	var cur := ""
	for w: String in t.split(" ", false):
		var tryl := w if cur == "" else cur + " " + w
		if cur != "" and _pfont.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > PARA_W:
			lines.append(cur)
			cur = w
		else:
			cur = tryl
	if cur != "":
		lines.append(cur)
	return _lab("\n".join(lines), 13, c)

func _lab(t: String, fs: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", c)
	return l

func _row(name_t: String, val: String, c: Color) -> HBoxContainer:
	var h := HBoxContainer.new()
	var a := _lab(name_t, 14, C_DIM)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(_lab(val, 14, c))
	return h

func _gap(px: int) -> Control:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, px)
	return g

func _line() -> ColorRect:
	var r := ColorRect.new()
	r.color = C_LINE
	r.custom_minimum_size = Vector2(0, 1)
	return r
