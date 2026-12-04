class_name Art
## 임시 그래픽 도우미. 상자·원기둥으로 캐릭터와 배경을 만든다.
## (진짜 그림/3D 모델이 준비되면 이 부분만 갈아 끼운다.)

static var _mats: Dictionary = {}

static func mat(c: Color, emit := 0.0, unshaded := false) -> StandardMaterial3D:
	var key := "%s|%.2f|%s" % [c.to_html(), emit, unshaded]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.metallic_specular = 0.0
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit > 0.0:
		m.albedo_color = Color(c.r * 0.15, c.g * 0.15, c.b * 0.15, c.a)
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = clampf(emit * 0.4, 0.3, 1.0)
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m

static func box(size: Vector3, c: Color, emit := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(c, emit)
	return mi

static func cyl(radius: float, height: float, c: Color, emit := 0.0, top_radius := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.height = height
	cm.radial_segments = 10
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat(c, emit)
	return mi

static func prism(size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = mat(c)
	return mi

## 바닥에 깔리는 부채꼴(공격 범위·예고 표시). +Z 방향을 향한다.
## (12-04 렉 줄이기) 효과용 공용 모양: 매번 새로 만들지 않고 하나를 같이 쓴다 (크기는 노드 scale로)
static var _unit_box: BoxMesh = null
static func unit_box() -> BoxMesh:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	return _unit_box

static var _unit_quad: QuadMesh = null
static func unit_quad() -> QuadMesh:
	if _unit_quad == null:
		_unit_quad = QuadMesh.new()
		_unit_quad.size = Vector2(1, 1)
	return _unit_quad

static var _fans: Dictionary = {}
## 반지름 1짜리 부채꼴 모양 (각도별로 하나만 만든다)
static func unit_fan(angle_deg: float) -> Mesh:
	var k := int(roundf(angle_deg))
	if not _fans.has(k):
		_fans[k] = fan(1.0, angle_deg, Color.WHITE).mesh
	return _fans[k]

static func fan(radius: float, angle_deg: float, c: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(4, int(angle_deg / 12.0))
	var half := deg_to_rad(angle_deg) * 0.5
	for i in steps:
		var a0 := -half + (2.0 * half) * float(i) / float(steps)
		var a1 := -half + (2.0 * half) * float(i + 1) / float(steps)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a1) * radius, 0, cos(a1) * radius))
		st.add_vertex(Vector3(sin(a0) * radius, 0, cos(a0) * radius))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## 칼이 지나간 자국(초승달 모양). +Z 방향을 향하고, 양 끝이 가늘어진다.
static func arc(outer: float, width: float, angle_deg: float, c: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(6, int(angle_deg / 9.0))
	var half := deg_to_rad(angle_deg) * 0.5
	for i in steps:
		var u0 := float(i) / float(steps)
		var u1 := float(i + 1) / float(steps)
		var a0 := -half + 2.0 * half * u0
		var a1 := -half + 2.0 * half * u1
		var i0 := outer - width * sin(PI * u0)
		var i1 := outer - width * sin(PI * u1)
		var o0 := Vector3(sin(a0) * outer, 0, cos(a0) * outer)
		var o1 := Vector3(sin(a1) * outer, 0, cos(a1) * outer)
		var n0 := Vector3(sin(a0) * i0, 0, cos(a0) * i0)
		var n1 := Vector3(sin(a1) * i1, 0, cos(a1) * i1)
		st.add_vertex(n0); st.add_vertex(o1); st.add_vertex(o0)
		st.add_vertex(n0); st.add_vertex(n1); st.add_vertex(o1)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = glow_mat(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func glow_mat(c: Color, billboard := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
	return m

## 맞는 순간 번쩍이는 빛(항상 화면을 향한다).
static var _radial: GradientTexture2D

static func flash_quad(c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = unit_quad()
	if _radial == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.75))
		_radial = GradientTexture2D.new()
		_radial.gradient = g
		_radial.fill = GradientTexture2D.FILL_RADIAL
		_radial.fill_from = Vector2(0.5, 0.5)
		_radial.fill_to = Vector2(1.0, 0.5)
		_radial.width = 64
		_radial.height = 64
	var m := glow_mat(c, true)
	m.albedo_texture = _radial
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static var _tex: Dictionary = {}

## res://assets/ 아래 그림을 불러온다. 없으면 null (그림이 없을 때는 상자 모형으로 대신 그린다).
static func tex(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = null
	for ext: String in [".png", ".jpg"]:
		var full := "res://assets/" + path + ext
		if ResourceLoader.exists(full):
			t = load(full)
			break
	_tex[path] = t
	return t

## 혼이 된 물건 그림용 재질 (푸른빛 + 비침 + 둘레 빛). 물건이 혼이 아니면 null
static var _soul_mat: ShaderMaterial
static func soul_mat(it: Dictionary) -> ShaderMaterial:
	if not ItemDB.is_soul(it):
		return null
	if ItemDB.icon(it).ends_with("_soul"):   # 혼 그림을 따로 그린 물건은 효과 없이 그 그림 그대로
		return null
	if _soul_mat == null:
		_soul_mat = ShaderMaterial.new()
		_soul_mat.shader = load("res://scripts/ui/soul_icon.gdshader")
	return _soul_mat

## 바닥·벽용 질감 재질. 세계 좌표 기준으로 반복해서 깐다.
static func tex_mat(name: String, tint: Color, tile_m := 2.0, vcol := false) -> StandardMaterial3D:
	var t := tex("tex/" + name)
	var m := StandardMaterial3D.new()
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.albedo_color = tint
	if t:
		m.albedo_texture = t
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / tile_m
	m.vertex_color_use_as_albedo = vcol
	return m

static func ball(radius: float, c: Color, squash := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0 * squash
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = mat(c)
	return mi

static var _hair_cache: Dictionary = {}

## 캐릭터 그림의 머리카락 색을 바꾼 그림을 돌려준다 (0번 = 원래 갈색 그대로).
## 머리 부분(그림 위쪽)의 어두운 갈색 픽셀만 골라 밝기를 유지한 채 새 색으로 칠한다.
static func hair_tex(path: String, hair_idx: int, color: Color) -> Texture2D:
	var base := tex(path)
	if base == null or hair_idx <= 0:
		return base
	var key := "%s|%d" % [path, hair_idx]
	if _hair_cache.has(key):
		return _hair_cache[key]
	var img := base.get_image()
	if img == null:
		return base
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	# 머리 시작 줄: 머리카락 색 픽셀이 처음으로 여러 개 나오는 줄 (치켜든 칼 같은 것은 건너뛴다)
	var top := h
	for y in h:
		var n := 0
		for x in w:
			var c0 := img.get_pixel(x, y)
			var l0 := c0.r * 0.3 + c0.g * 0.59 + c0.b * 0.11
			if c0.a > 0.5 and l0 < 0.4 and l0 > 0.05 and c0.r > c0.b * 1.2 and c0.r >= c0.g:
				n += 1
		if n >= maxi(4, w / 40):
			top = y
			break
	var limit := top + int(float(h) * 0.2)
	for y in range(top, mini(h, limit)):
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			var lum := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
			if lum < 0.4 and lum > 0.05 and c.r > c.b * 1.2 and c.r >= c.g:
				var k := lum / 0.22
				img.set_pixel(x, y, Color(clampf(color.r * k, 0, 1), clampf(color.g * k, 0, 1), clampf(color.b * k, 0, 1), c.a))
	var t := ImageTexture.create_from_image(img)
	_hair_cache[key] = t
	return t
