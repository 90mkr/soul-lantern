class_name SaveService
extends RefCounted
## 저장 창구(인터페이스).
## 지금은 기기 안 파일(LocalSaveService)에 저장하고,
## 나중에 로그인·서버 저장으로 바꿀 때는 이 클래스를 상속한 서버용을 끼우면 된다.

func load_data() -> Dictionary:
	return {}

func save_data(_data: Dictionary) -> void:
	pass
