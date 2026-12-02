extends Control
## Cable del panel de retos del Nivel 2.
## El cable se arrastra (source) y se suelta en el extremo/terminal del mismo cable (target).

signal conectado

var cable_id := 0

func _get_drag_data(_position: Vector2) -> Variant:
	return {"cable": cable_id}

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and int(data.get("cable", -1)) == cable_id

func _drop_data(_position: Vector2, data: Variant) -> void:
	if _can_drop_data(_position, data):
		conectado.emit()
