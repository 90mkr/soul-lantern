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
