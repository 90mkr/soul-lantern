class_name Drop
extends Node3D
## 바닥에 떨어진 전리품. 가까이 가면 자동으로 줍는다.

var kind := "gold"   # gold / potion / item
var amount := 0
var item: Dictionary = {}
var t := 0.0
var core: MeshInstance3D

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
	core = Art.box(size, c, 1.6)
	core.position.y = 0.35
	add_child(core)
	if k == "item":
		var beam := Art.box(Vector3(0.08, 2.4, 0.08), Color(c.r, c.g, c.b, 0.45), 2.0)
		beam.position.y = 1.4
		add_child(beam)
	t = randf() * 3.0

func _process(delta: float) -> void:
	t += delta
	core.position.y = 0.35 + sin(t * 3.0) * 0.08
	core.rotation.y = t * 1.5
