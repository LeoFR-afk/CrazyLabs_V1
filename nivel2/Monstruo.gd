extends CharacterBody2D
## Monstruo del laberinto (Nivel 2): persigue al jugador (alien) lentamente.
## Se pausa cuando el panel de cables esta abierto o cuando el laberinto se cierra.

@export var velocidad_persecucion := 70.0
@export var rango_persecucion := 400.0
@export var radio_captura := 30.0
@export var pausa_monstruo := false

var _objetivo: Node2D = null

func _physics_process(_delta: float) -> void:
	if pausa_monstruo:
		velocity = Vector2.ZERO
		return
	var objetivo := get_node_or_null("../../JugadorPrueba/CollisionShape2D") as Node2D
	if objetivo == null or not is_instance_valid(objetivo):
		velocity = Vector2.ZERO
		return
	_objetivo = objetivo
	var direccion := _objetivo.global_position - global_position
	var distancia := direccion.length()
	if distancia > rango_persecucion:
		velocity = Vector2.ZERO
		return
	velocity = direccion.normalized() * velocidad_persecucion
	move_and_slide()
	if distancia <= radio_captura:
		# Atrapado: regla provisional, reiniciar el nivel
		get_tree().reload_current_scene()
