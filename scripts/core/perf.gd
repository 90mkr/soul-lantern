class_name Perf
## 렉 측정용: 켜져 있을 때만 구간별 시간(마이크로초)을 모은다.
static var on := false
static var acc: Dictionary = {}
static var cnt: Dictionary = {}

static func add(k: String, us: int) -> void:
	acc[k] = int(acc.get(k, 0)) + us
	cnt[k] = int(cnt.get(k, 0)) + 1

static func reset() -> void:
	acc.clear()
	cnt.clear()
