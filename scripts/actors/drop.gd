class_name Drop
extends Node3D
## 바닥에 떨어진 전리품. 가까이 가면 자동으로 줍는다.

var kind := "gold"   # gold / potion / item
var amount := 0
var item: Dictionary = {}
var hold_scaled := false   # (12-04) 금화: 이미 배율을 곱한 수 (가방이 차서 남은 것)
var hold := false   # 내가 내려놓은 것: 한 번 멀어졌다 돌아와야 다시 줍는다
var t := 0.0
var core: MeshInstance3D
var icon_spr: Sprite3D

func setup(k: String, pos: Vector3, amt := 0, it := {}) -> void:
	kind = k
	amount = amt
	item = it
	position = pos
	var c := Color(1.0, 0.82, 0.3)
	var size := Vector3(0.22, 0.22, 0.22)
	if k == "potion":
		c = Color(0.9, 0.2, 0.25)
		size = Vector3(0.22, 0.3, 0.22)
	elif k == "item":
		c = ItemDB.color(it)
		size = Vector3(0.34, 0.34, 0.34)
	var icon_t: Texture2D = null
	if k == "item":
		icon_t = Art.tex("icons/" + ItemDB.icon(it))
	elif k == "potion":
		icon_t = Art.tex("icons/potion_red")
	elif k == "gold":
		icon_t = Art.tex("icons/gold_coin")
	if icon_t:
		var sp := Sprite3D.new()
		sp.texture = icon_t
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.shaded = false
		sp.pixel_size = 0.6 / float(icon_t.get_height())
		icon_spr = sp
		sp.position.y = 0.45
		add_child(sp)
	core = Art.box(size, c, 1.6)
	core.position.y = 0.35
	core.visible = icon_t == null
	add_child(core)
	if k == "item":
		var beam := Art.box(Vector3(0.08, 2.4, 0.08), Color(c.r, c.g, c.b, 0.45), 2.0)
		beam.position.y = 1.4
		add_child(beam)
	t = randf() * 3.0

func _process(delta: float) -> void:
	if not Perf.on:
		_proc_body(delta)
		return
	var _t0 := Time.get_ticks_usec()
	_proc_body(delta)
	Perf.add("drop", Time.get_ticks_usec() - _t0)

func _proc_body(delta: float) -> void:
	t += delta
	core.position.y = 0.35 + sin(t * 3.0) * 0.08
	core.rotation.y = t * 1.5
	if icon_spr:
		icon_spr.position.y = 0.5 + sin(t * 3.0) * 0.08
