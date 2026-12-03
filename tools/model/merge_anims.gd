## 같은 뼈로 리깅된 GLB 여러 개의 동작을 한 파일로 합친다 (이슈 #33).
## 쓰는 법: godot --headless --script tools/model/merge_anims.gd -- 출력.glb 첫파일.glb:이름 둘째.glb:이름 ...
## 첫 파일의 메시·뼈를 그대로 쓰고, 각 파일의 첫 동작을 「이름」으로 넣는다 (예: Idle · Running_A · Cast)
extends SceneTree

func _load(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		push_error("load failed " + path)
		return null
	return doc.generate_scene(st) as Node3D

func _first_anim(root: Node) -> Animation:
	var ap := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return null
	for lib_name in ap.get_animation_library_list():
		var lib := ap.get_animation_library(lib_name)
		for an in lib.get_animation_list():
			print("  found anim ", lib_name, "/", an, " len=", lib.get_animation(an).length)
			return lib.get_animation(an)
	return null

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var base: Node3D = null
	var lib := AnimationLibrary.new()
	for i in range(1, a.size()):
		var parts := String(a[i]).split(":")
		var sc := _load(parts[0])
		var an := _first_anim(sc)
		if an == null:
			push_error("no anim in " + parts[0])
			continue
		lib.add_animation(parts[1], an.duplicate(true))
		if base == null:
			base = sc
	root.add_child(base)
	var ap := base.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for ln in ap.get_animation_library_list():
		ap.remove_animation_library(ln)
	ap.add_animation_library("", lib)
	print("anims: ", lib.get_animation_list())
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_scene(base, st)
	var err := doc.write_to_filesystem(st, out)
	print("write ", out, " err=", err)
	quit()
