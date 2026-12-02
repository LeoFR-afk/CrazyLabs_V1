extends "res://nivel_base.gd"
## NIVEL 2 (viene del Nivel 1). La logica comun (musica, comic al salir, ventana de la pared, pausa)
## esta en res://nivel_base.gd; aqui esta lo propio del nivel:
##
## - Hay tres puertas en el pasillo; una (al azar, distinta a la de la partida anterior) lleva al
##   RETO DEL LABERINTO (RetoLaberinto.gd). Las otras estan bloqueadas.
## - Al terminar el reto aparece la SOMBRA que pasa de derecha a izquierda cada cierto tiempo:
##   hay que esconderse en los refugios (puertas oscuras) para que pase de largo.
## - Al final del pasillo se entra al hangar y se activa la nave: sale el comic y la pantalla final.
## - Sonidos: musica del nivel, pasos/salto (jugador), reto, sombra (temblor), puertas y nave.

const RetoLaberinto = preload("res://nivel2/RetoLaberinto.gd")
const INTERVALO_MONSTRUO := 15.0
const VELOCIDAD_MONSTRUO := 520.0
## Distancia (px) a la derecha del jugador a la que aparece la sombra (fuera de pantalla)
const SOMBRA_APARECE := 1000.0
## Distancia (px) a la izquierda del jugador a la que desaparece, ya pasada de largo
const SOMBRA_DESAPARECE := 560.0
const PUERTA_ANTERIOR := &"crazylabs_nivel2_puerta_anterior"

@onready var _camara: Camera2D = $JugadorPrueba/Camera2D
@onready var _cuerpo: CollisionShape2D = $JugadorPrueba/CollisionShape2D
@onready var _entrada: Area2D = $PuertaLaberinto
@onready var _bloqueada: Area2D = $PuertaBloqueada1
@onready var _tercera: Area2D = $PuertaBloqueada2
@onready var _nave: Area2D = $Puerta/ZonaNave

var _reto: Control
var _puerta_elegida: Area2D
var _refugios: Array[Area2D] = []
var _refugio_actual: Area2D
var _puerta_hangar: Area2D
var _barrera_pasillo: StaticBody2D
var _barrera_hangar: StaticBody2D
var _monstruo: Node2D           # la sombra que persigue (nodo contenedor de las manchas)
var _manchas: Array[Sprite2D] = []
var _manchas_pos: Array[Vector2] = []
var _manchas_escala: Array[Vector2] = []
var _t_sombra := 0.0
var _completado := false
var _en_hangar := false
var _espera := INTERVALO_MONSTRUO
var _tiempo_aviso := 0.0


func _ready() -> void:
	super._ready()
	_sortear_puerta()

	for x in [-3205.0, -5365.0, -7524.0, -10532.0]:
		_refugios.append(_crear_zona(x, 155.0))
	_puerta_hangar = _crear_zona(-10865.0, 150.0)
	_barrera_pasillo = _crear_barrera(-2190.0)
	_barrera_hangar = _crear_barrera(-11010.0)
	_crear_monstruo()


func _sortear_puerta() -> void:
	var puertas: Array[Area2D] = [_entrada, _bloqueada, _tercera]
	var opciones: Array[int] = [0, 1, 2]
	var anterior := int(get_tree().get_meta(PUERTA_ANTERIOR, -1))
	opciones.erase(anterior)

	var elegido: int = opciones.pick_random()
	_puerta_elegida = puertas[elegido]
	get_tree().set_meta(PUERTA_ANTERIOR, elegido)


func _decorar_puerta() -> void:
	pass


func pasar_puerta() -> void:
	pass


func _puede_interactuar() -> bool:
	return super._puede_interactuar() and not is_instance_valid(_reto)


func _process(delta: float) -> void:
	_aviso.hide()
	if not _puede_interactuar() or get_tree().paused:
		return

	_tiempo_aviso = maxf(0.0, _tiempo_aviso - delta)
	if _completado and not _en_hangar:
		_actualizar_persecucion(delta)

	var interaccion := _interaccion()
	if _tiempo_aviso > 0.0:
		_aviso.text = "Puerta bloqueada"
	elif not interaccion.is_empty():
		_aviso.text = "[E] " + interaccion
	elif _completado and not _en_hangar and _monstruo.visible:
		_aviso.text = "Busca una puerta oscura"
	else:
		return

	_aviso.show()


func _input(event: InputEvent) -> void:
	if ventana_abierta:
		super._input(event)
		return
	if get_tree().paused or not _puede_interactuar():
		return
	if not (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E):
		return

	var accion := _interaccion()
	if accion.is_empty():
		return

	get_viewport().set_input_as_handled()
	match accion:
		"Entrar al laberinto": _abrir_laberinto()
		"Revisar puerta":
			_tiempo_aviso = 1.5
			Sfx.reproducir(&"error")
		"Esconderse": _esconderse()
		"Salir del refugio": _salir_refugio()
		"Entrar al hangar": _entrar_hangar()
		"Activar nave": _activar_nave()


func _interaccion() -> String:
	if is_instance_valid(_refugio_actual):
		return "Salir del refugio"
	if _en_hangar:
		return "Activar nave" if _nave.overlaps_body(jugador) else ""

	if not _completado:
		for puerta in [_entrada, _bloqueada, _tercera]:
			if puerta.overlaps_body(jugador):
				return "Entrar al laberinto" if puerta == _puerta_elegida else "Revisar puerta"
		return ""

	if _bloqueada.overlaps_body(jugador):
		return "Revisar puerta"
	if _puerta_hangar.overlaps_body(jugador):
		return "Entrar al hangar"
	if _refugio_cercano() != null:
		return "Esconderse"
	return ""


func _abrir_laberinto() -> void:
	_tiempo_aviso = 0.0
	var capa := CanvasLayer.new()
	capa.layer = 65
	add_child(capa)

	var reto := RetoLaberinto.new()
	reto.animaciones_alien = sprite.sprite_frames
	reto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reto.completado.connect(_terminar_laberinto.bind(capa))
	reto.atrapado.connect(_reiniciar)
	_reto = reto

	jugador.reparando = true
	jugador.velocity = Vector2.ZERO
	jugador.set_physics_process(false)
	capa.add_child(reto)


func _terminar_laberinto(capa: CanvasLayer) -> void:
	_reto.hide()
	capa.queue_free()
	_reto = null
	_completado = true
	jugador.reparando = false
	jugador.set_physics_process(true)
	_barrera_pasillo.queue_free()


func _crear_zona(x: float, ancho: float) -> Area2D:
	var zona := Area2D.new()
	add_child(zona)
	zona.position = Vector2(x, 40.0)

	var colision := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(ancho, 210.0)
	colision.shape = forma
	zona.add_child(colision)
	return zona


func _crear_barrera(x: float) -> StaticBody2D:
	var barrera := StaticBody2D.new()
	add_child(barrera)
	barrera.position = Vector2(x, -220.0)

	var colision := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(32.0, 800.0)
	colision.shape = forma
	barrera.add_child(colision)

	var indicador := Polygon2D.new()
	indicador.color = Color(0.95, 0.25, 0.30, 0.64)
	indicador.polygon = PackedVector2Array([-4, -290, 4, -290, 4, 365, -4, 365])
	barrera.add_child(indicador)
	return barrera


func _refugio_cercano() -> Area2D:
	for zona in _refugios:
		if zona.overlaps_body(jugador):
			return zona
	return null


func _esconderse() -> void:
	_refugio_actual = _refugio_cercano()
	if _refugio_actual == null:
		return

	jugador.velocity = Vector2.ZERO
	jugador.set_physics_process(false)
	sprite.hide()
	Sfx.detener(&"caminar")
	Sfx.reproducir(&"ventila")


func _salir_refugio() -> void:
	_refugio_actual = null
	Sfx.reproducir(&"ventila")
	jugador.set_physics_process(true)
	sprite.show()


## La sombra: varias manchas negras con borde difuso (degradado radial) que ondulan, como la sombra
## del Nivel 1. Va por encima del escenario y del personaje.
func _crear_monstruo() -> void:
	_monstruo = Node2D.new()
	_monstruo.name = "SombraMonstruo"
	_monstruo.z_index = 30
	add_child(_monstruo)

	var degradado := Gradient.new()
	degradado.offsets = PackedFloat32Array([0.0, 0.5, 0.8, 1.0])
	degradado.colors = PackedColorArray([
		Color(0, 0, 0, 0.97), Color(0, 0, 0, 0.85), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.0)])
	var textura := GradientTexture2D.new()
	textura.gradient = degradado
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	textura.width = 256
	textura.height = 256

	# posicion y escala de cada mancha (la textura mide 256 px)
	var datos := [
		[Vector2(0, 0), Vector2(3.4, 2.7)],
		[Vector2(-90, -25), Vector2(2.4, 2.2)],
		[Vector2(100, 30), Vector2(2.6, 2.0)],
	]
	for d in datos:
		var mancha := Sprite2D.new()
		mancha.texture = textura
		mancha.position = d[0]
		mancha.scale = d[1]
		_monstruo.add_child(mancha)
		_manchas.append(mancha)
		_manchas_pos.append(d[0])
		_manchas_escala.append(d[1])
	_monstruo.hide()


## Ondulacion de la sombra y aparicion gradual
func _animar_sombra(delta: float) -> void:
	_t_sombra += delta
	_monstruo.modulate.a = move_toward(_monstruo.modulate.a, 1.0, delta * 1.8)
	for i in _manchas.size():
		var fase: float = _t_sombra * (2.2 + i * 0.7) + i * 2.1
		var mancha: Sprite2D = _manchas[i]
		mancha.position = _manchas_pos[i] + Vector2(cos(fase * 0.8) * 34.0, sin(fase) * 28.0)
		mancha.scale = _manchas_escala[i] * (1.0 + sin(fase * 1.3) * 0.07)


func _actualizar_persecucion(delta: float) -> void:
	if not _monstruo.visible:
		_espera -= delta
		if _espera <= 0.0:
			_monstruo.global_position = Vector2(_cuerpo.global_position.x + SOMBRA_APARECE, 77.0)
			_monstruo.modulate.a = 0.0
			_monstruo.show()
			Sfx.reproducir(&"temblor") # la sombra se acerca
		return

	_animar_sombra(delta)
	_monstruo.position.x -= VELOCIDAD_MONSTRUO * delta
	var distancia := absf(_monstruo.global_position.x - _cuerpo.global_position.x)
	var intensidad := 9.0 * clampf(1.0 - distancia / 650.0, 0.0, 1.0)
	_camara.offset = Vector2(
		randf_range(-intensidad, intensidad),
		randf_range(-intensidad, intensidad)
	)

	if distancia < 54.0 and _refugio_actual == null:
		_reiniciar()
	elif _monstruo.global_position.x < _cuerpo.global_position.x - SOMBRA_DESAPARECE:
		_monstruo.hide()
		Sfx.detener(&"temblor", 0.3)
		_camara.offset = Vector2.ZERO
		_espera = INTERVALO_MONSTRUO


func _entrar_hangar() -> void:
	_en_hangar = true
	_barrera_hangar.queue_free()
	_monstruo.hide()
	Sfx.detener(&"temblor", 0.3)
	_camara.offset = Vector2.ZERO
	jugador.global_position += Vector2(-11320.0, 68.0) - _cuerpo.global_position
	jugador.velocity = Vector2.ZERO
	_camara.reset_smoothing()


func _activar_nave() -> void:
	saliendo = true
	jugador.reparando = true
	jugador.velocity = Vector2.ZERO
	Sfx.reproducir(&"reparar")

	var fundido := create_tween()
	fundido.tween_property(_fundido, "color:a", 1.0, duracion_salida)
	await fundido.finished
	# Igual que las puertas de los otros niveles: primero el comic y luego la escena siguiente
	if comic_al_salir != null:
		ComicScript.ir(get_tree(), comic_al_salir, escena_siguiente, comic_segundos_por_vineta)
	else:
		get_tree().change_scene_to_file(escena_siguiente)


## Te atrapan (la sombra o el laberinto): suena el error, se oscurece la pantalla y se reinicia el nivel
func _reiniciar() -> void:
	if saliendo:
		return
	saliendo = true
	Sfx.detener(&"temblor")
	Sfx.reproducir(&"error")
	jugador.reparando = true
	jugador.velocity = Vector2.ZERO
	jugador.set_physics_process(false)
	var fundido := create_tween()
	fundido.tween_property(_fundido, "color:a", 1.0, 1.0)
	await fundido.finished
	get_tree().reload_current_scene()
