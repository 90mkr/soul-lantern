class_name DebugPanel
extends Control
## 디버그 패널 (12-02 팀장님): 화면 오른쪽에 계속 떠 있고 접었다 편다 (손잡이 · F2). 게임은 멈추지 않는다.
## 디버그가 켜져 있는 동안만 보인다. 묶음마다 접고 펼 수 있고 안쪽만 스크롤된다.

const W := 300.0
const TAB_W := 28.0
const TRAPS := [["spike", "가시"], ["flame", "화염"], ["dart", "화살"], ["poison", "독"], ["gas", "가스"], ["alarm", "경보"], ["barrel", "폭발 통"]]
const CHESTS := ["나무 상자", "좋은 상자", "희귀 상자"]

var hud: Control
var main: Node
var open := true
var folded := {"시험방": false, "전투": false, "자원": true, "물건 받기": true, "가방 칸": true, "성장": true, "미궁": false, "몬스터 소환": false, "함정·상자·지형": false}
var spawn_n := 1
var spawn_elite := false
var _tab: Button
var _box: PanelContainer
var _list: VBoxContainer
var _status: Label
var _scroll: ScrollContainer
var _dirty := true
var _st_t := 0.0
var _was_on := false
var _key := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # 다른 창이 떠서 게임이 멈춰 있어도 누를 수 있다
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 60
	visible = false
	_tab = Button.new()
	_tab.focus_mode = Control.FOCUS_NONE
	_tab.add_theme_font_size_override("font_size", 13)
	_tab.pressed.connect(toggle)
	for stn: String in ["normal", "hover", "pressed"]:
		_tab.add_theme_stylebox_override(stn, hud._box(Color(0.55, 0.16, 0.12, 0.92), 6, Color(0, 0, 0, 0), 2))
	add_child(_tab)
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", hud._box(Color(0.075, 0.072, 0.07, 0.94), 0, Color(0.3, 0.28, 0.25), 8))
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	_box.add_child(vb)
	var head := Label.new()
	head.text = "디버그   (F2 접기)"
	head.add_theme_font_override("font", hud.font_b)
	head.add_theme_font_size_override("font_size", 14)
	head.add_theme_color_override("font_color", Color(1.0, 0.8, 0.65))
	vb.add_child(head)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", Color(0.82, 0.8, 0.75))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_status)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vs := _scroll.get_v_scroll_bar()
	vs.custom_minimum_size = Vector2(5, 0)
	vb.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	Game.changed.connect(func() -> void: _dirty = true)

func toggle() -> void:
	open = not open
	_dirty = true
	_layout()

func open_panel() -> void:
	open = true
	_dirty = true

func _input(event: InputEvent) -> void:
	if Game.debug_on and event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F2:
		toggle()
		get_viewport().set_input_as_handled()

func _layout() -> void:
	var top := 250.0 if size.y > 560.0 else 60.0   # 미니맵 아래부터
	var h := maxf(200.0, size.y - top - 70.0)
	_box.visible = open
	_box.position = Vector2(size.x - W, top)
	_box.size = Vector2(W, h)
	_tab.text = "▶" if open else "◀"
	_tab.size = Vector2(TAB_W, 64)
	_tab.position = Vector2(size.x - (W if open else 0.0) - TAB_W, top + 8.0)

func _process(delta: float) -> void:
	if not Game.debug_on:
		if _was_on:
			visible = false
			_was_on = false
		return
	if not _was_on:
		_was_on = true
		visible = true
		_dirty = true
	# 항상 맨 위에 (확인 상자만 그 위)
	var par := get_parent()
	var want := par.get_child_count() - 1
	if is_instance_valid(hud._discard_box):
		want -= 1
	if get_index() != want and get_index() != par.get_child_count() - 1:
		par.move_child(self, want)
	_layout()
	if not open:
		return
	_st_t -= delta
	# 장소·출격 여부가 바뀌면 단추를 다시 그린다
	var key := "%s|%s|%s|%s" % [Game.in_raid(), Game.debug_test, main.zone is TestZone if main.zone else false, main.zone.zone_id if main.zone else ""]
	if key != _key:
		_key = key
		_dirty = true
	if _dirty:
		_dirty = false
		_rebuild()
	if _st_t <= 0.0:
		_st_t = 0.3
		_status.text = _status_text()

func _status_text() -> String:
	var z: Zone = main.zone
	var where := "—"
	if z:
		where = "시험방" if z is TestZone else (("미궁 %d층" % Game.depth()) if Game.in_raid() and z.zone_id == "dungeon" else z.title)
	var t := "%s%s  ·  골드 %d  ·  영혼 %d  ·  Lv %d" % [where, "  (시험 중 · 저장 안 함)" if Game.debug_test else "", int(Game.p["gold"]), Game.souls(), Game.level()]
	if Game.in_raid() and z:
		var oil := maxf(0.0, float(Game.raid.get("oil", 0.0)))
		t += "\n기름 %d:%02d%s  ·  몬스터 %d  ·  함정 %d" % [int(oil) / 60, int(oil) % 60, " (멈춤)" if Game.debug_oil_hold else "", z.monsters.size(), z.traps.size()]
	return t

## 누른 뒤 단추를 다시 그린다 (켜짐 표시가 바로 바뀌게)
func _r(fn: Callable) -> Callable:
	return func() -> void:
		fn.call()
		_dirty = true

func _rebuild() -> void:
	var keep := _scroll.scroll_vertical
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var raid := Game.in_raid()
	var in_test: bool = main.zone is TestZone
	var no := not raid
	# ── 시험방
	var tb: Array = []
	if in_test:
		tb.append(["시험방 나가기 (원래대로)", main.dbg_exit_test])
		tb.append(["방 비우고 다시 만들기", main.dbg_rebuild])
	else:
		tb.append(["시험방 들어가기", main.dbg_enter_test, false, raid and not Game.debug_test])
		if Game.debug_test:
			tb.append(["시험 끝내기 (원래대로)", main.dbg_exit_test])
	tb.append(["기름 멈춤  켬" if Game.debug_oil_hold else "기름 멈춤  끔", _r(func() -> void: Game.debug_oil_hold = not Game.debug_oil_hold), Game.debug_oil_hold, no])
	_section("시험방", "시험 중에는 저장되지 않고, 끝내면 들어오기 전 그대로" if Game.debug_test else "빈 방 30×30m · 저장 안 됨", tb)
	# ── 전투
	_section("전투", "", [
		["무적  켬" if Game.debug_god else "무적  끔", _r(func() -> void: Game.debug_god = not Game.debug_god), Game.debug_god],
		["한 방  켬" if Game.debug_onehit else "한 방  끔", _r(func() -> void: Game.debug_onehit = not Game.debug_onehit), Game.debug_onehit],
		["체력 가득", func() -> void:
			Game.p["hp"] = Game.max_hp()
			Game.changed.emit()],
		["하급 물약 +5", func() -> void: Game.add_potions("lo", 5)],
		["중급 물약 +5", func() -> void: Game.add_potions("hi", 5)],
		["바로 죽기", main.dbg_die, false, no],
		["혼 100%  켬" if Game.soul_sure else "혼 100%  끔", _r(func() -> void: Game.soul_sure = not Game.soul_sure), Game.soul_sure],
	])
	# ── 자원
	_section("자원", "", [
		["금화 +1,000", Game.add_gold.bind(1000)],
		["금화 +10,000", Game.add_gold.bind(10000)],
		["영혼 +100", Game.debug_souls.bind(100)],
		["영혼 +1,000", Game.debug_souls.bind(1000)],
		["영혼 구슬", Game.debug_give_item.bind("orb", "")],
		["혼령의 재", Game.debug_give_item.bind("mat", "spirit_ash")],
		["정예의 핵", Game.debug_give_item.bind("mat", "elite_core")],
		["혈빛 약초", Game.debug_give_item.bind("mat", "blood_herb")],
		["생명의 이끼", Game.debug_give_item.bind("mat", "life_moss")],
		["마물의 정수", Game.debug_give_item.bind("mat", "beast_essence")],
	])
	# ── 물건 받기
	var rn: Array = ItemDB.RARITY_NAMES
	var ib: Array = []
	for i in 3:
		ib.append([String(rn[i]), _r(func() -> void: Game.debug_rarity = i), Game.debug_rarity == i])
	for b: String in ItemDB.GEAR_SLOTS:
		ib.append([String(ItemDB.GEAR[b]["names"][Game.debug_rarity]), Game.debug_give_item.bind("gear", b)])
	for b: String in ItemDB.RING_ORDER:
		ib.append([String(ItemDB.RINGS[b]["name"]), Game.debug_give_item.bind("ring", b)])
	for b: String in ItemDB.RUNE_ORDER:
		ib.append([String(ItemDB.RUNES[b]["name"]), Game.debug_give_item.bind("rune", b)])
	ib.append(["장비 전부", func() -> void:
		for b: String in ItemDB.GEAR_SLOTS:
			Game.debug_give_item("gear", b)])
	ib.append(["룬 3종", func() -> void:
		for b: String in ItemDB.RUNE_ORDER:
			Game.debug_give_item("rune", b)])
	for b: String in ItemDB.STARTER_ORDER:
		ib.append([String(ItemDB.STARTER[b]["name"]).replace("초심자의 ", "초심자 "), Game.debug_give_item.bind("starter", b)])
	for b: String in ItemDB.VALUABLE_ORDER:
		ib.append([String(ItemDB.VALUABLES[b]["name"]), Game.debug_give_item.bind("valuable", b)])
	for b: String in ItemDB.JUNK:
		ib.append([String(ItemDB.JUNK[b]["name"]), Game.debug_give_item.bind("junk", b)])
	_section("물건 받기", "맨 위 등급으로 장비·반지·룬이 나옵니다", ib)
	# ── 가방 칸
	var bb: Array = []
	for b: String in ItemDB.BAG_IDS:
		bb.append([String(ItemDB.BASES[b]["name"]), Game.debug_give_item.bind("bag", b)])
	bb.append(["확장 −1줄", Game.debug_bag_up.bind(-1)])
	bb.append(["확장 +1줄", Game.debug_bag_up.bind(1)])
	bb.append(["짐꾼 줄  켬" if Game.perk("pack") > 0 else "짐꾼 줄  끔", _r(Game.debug_porter), Game.perk("pack") > 0, no])
	_section("가방 칸", "가방은 받은 뒤 장비 칸에 끼우세요", bb)
	# ── 성장
	_section("성장", "", [
		["메인 레벨 +1", hud._dbg_main_lv.bind(1)],
		["메인 레벨 +5", hud._dbg_main_lv.bind(5)],
		["미궁 레벨 +1", hud._dbg_run_lv, false, no],
	])
	# ── 미궁
	var mb: Array = [
		["기름 +5분", Game.add_oil.bind(300.0), false, no],
		["기름 5분", main.dbg_oil.bind(300.0), false, no],
		["2분 1초", main.dbg_oil.bind(121.0), false, no],
		["1분 1초", main.dbg_oil.bind(61.0), false, no],
		["31초", main.dbg_oil.bind(31.0), false, no],
		["층 −1", func() -> void: main.dbg_depth(Game.depth() - 1), false, no],
		["층 +1", func() -> void: main.dbg_depth(Game.depth() + 1), false, no],
		["지도 밝히기", hud._dbg_reveal, false, no],
		["다음 층으로", hud._dbg_descend, false, no or in_test],
		["이 층 다시 만들기", main.dbg_rebuild, false, no],
		["황혼 안개 여기", main.dbg_dusk_here, false, no],
	]
	var mods: Array = Game.raid.get("mods", []) if raid else []
	for id: String in Game.MOD_ORDER:
		mb.append([String(Game.MODS[id]["name"]), _r(main.dbg_mod.bind(id)), mods.has(id), no])
	_section("미궁", "함정 지대·정예 소굴·보물 풍년·고요·무덤지기는 「이 층 다시 만들기」 뒤 적용" if raid else "미궁 안에서만", mb)
	# ── 몬스터 소환
	var sb: Array = []
	for n: int in [1, 5, 10]:
		sb.append(["%d마리" % n, _r(func() -> void: spawn_n = n), spawn_n == n])
	sb.append(["정예  켬" if spawn_elite else "정예  끔", _r(func() -> void: spawn_elite = not spawn_elite), spawn_elite])
	for tid: String in Monster.TYPES:
		sb.append([String(Monster.TYPES[tid]["name"]), func() -> void: main.dbg_spawn(tid, spawn_n, spawn_elite), false, no])
	sb.append(["모두 처치", hud._dbg_kill_all, false, no])
	sb.append(["모두 지우기", func() -> void: main.dbg_clear("monsters"), false, no])
	_section("몬스터 소환", "내 앞 3m · 지금 층(%d층) 세기" % Game.depth() if raid else "미궁 안에서만", sb)
	# ── 함정·상자·지형
	var xb: Array = []
	for td: Array in TRAPS:
		xb.append([String(td[1]), main.dbg_trap.bind(String(td[0])), false, no])
	for i in 3:
		xb.append([String(CHESTS[i]), main.dbg_chest.bind(i), false, no])
	xb.append(["덤불 3×3", main.dbg_bush, false, no])
	xb.append(["함정 지우기", func() -> void: main.dbg_clear("traps"), false, no])
	xb.append(["바닥 물건 지우기", func() -> void: main.dbg_clear("drops")])
	_section("함정·상자·지형", "내 앞 2m · 물(오른쪽 위)·늪(왼쪽 아래)은 시험방에 미리 있음" if raid else "미궁 안에서만", xb)
	var off := Button.new()
	off.text = "디버그 끄기"
	off.focus_mode = Control.FOCUS_NONE
	off.custom_minimum_size = Vector2(0, 32)
	off.add_theme_font_size_override("font_size", 13)
	off.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
	off.pressed.connect(func() -> void:
		if Game.debug_test:
			main.dbg_exit_test()
		Game.debug_off())
	_list.add_child(off)
	(func() -> void:
		if is_instance_valid(_scroll):
			_scroll.scroll_vertical = keep).call_deferred()

## 묶음: 제목(누르면 접힘) + 작은 단추들. 단추 = [글, 함수, 켜짐?, 못 씀?]
func _section(title: String, hint: String, btns: Array) -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", hud._box(Color(0.11, 0.105, 0.1), 6, Color(0.24, 0.23, 0.21), 7))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	pc.add_child(v)
	var fold := bool(folded.get(title, false))
	var hb := Button.new()
	hb.flat = true
	hb.focus_mode = Control.FOCUS_NONE
	hb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	hb.text = ("▶ " if fold else "▼ ") + title   # 작은 세모(▸▾)는 게임 글꼴에 없어 기기에 따라 깨짐
	hb.add_theme_font_override("font", hud.font_b)
	hb.add_theme_font_size_override("font_size", 14)
	hb.pressed.connect(func() -> void:
		folded[title] = not fold
		_dirty = true)
	v.add_child(hb)
	if fold:
		return
	if hint != "":
		var hl := Label.new()
		hl.text = hint
		hl.add_theme_font_size_override("font_size", 11)
		hl.add_theme_color_override("font_color", hud.C_DIM)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(hl)
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 4)
	fl.add_theme_constant_override("v_separation", 4)
	v.add_child(fl)
	for bd: Array in btns:
		var b := Button.new()
		b.text = String(bd[0])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 30)
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(bd[1])
		if bd.size() > 2 and bool(bd[2]):
			for stn: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(stn, hud._box(Color(0.32, 0.2, 0.12), 4, Color(0.95, 0.6, 0.35), 7))
		if bd.size() > 3 and bool(bd[3]):
			b.disabled = true
		fl.add_child(b)
