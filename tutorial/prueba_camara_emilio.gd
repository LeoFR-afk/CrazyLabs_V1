extends Node2D
@onready var player = $AudioStreamPlayer
@onready var jugador = $JugadorPrueba
@onready var camara = $JugadorPrueba/Camera2D
@onready var escenario_abajo = $Suelo/Escenario
@onready var escenario_arriba = $Suelo/Escenario2
@onready var punto_arriba = $PuntoArriba
@onready var punto_abajo = $PuntoAbajo
@onready var sprite = $JugadorPrueba/AnimatedSprite2D

## Distancia maxima a la que el jugador puede interactuar con una zona
@export var distancia_interaccion: float = 250.0

## Ruta de la escena a cargar al salir por la puerta. Al terminar el tutorial se pasa al campo de pruebas.
## Si se deja vacia, solo se muestra el mensaje de "escapaste".
@export_file("*.tscn") var escena_siguiente: String = "res://campo_de_pruebas/CampoDePruebas.tscn"
## Distancia maxima para usar la puerta (es mas grande que la de otras zonas)
@export var distancia_puerta: float = 320.0

@export_group("Comic al salir")
## Mini comic (4 vinetas, 2x2) que se revela poco a poco al salir del tutorial, antes del Nivel 1.
## Si lo dejas vacio, se carga la escena siguiente directamente.
@export var comic_al_salir: Texture2D
## Segundos entre una vineta y la siguiente (clic / Espacio las adelanta)
@export var comic_segundos_por_vineta: float = 2.4

const ComicScript = preload("res://comics/comic_transicion.gd")

const TEX_LUZ_APAGADA: Texture2D = preload("res://tutorial/Sprites/Escenarios/Escenario1_Finel.png")
const TEX_LUZ_ENCENDIDA: Texture2D = preload("res://tutorial/Sprites/Escenarios/Luz_Escendida.png")

## Cuantas veces parpadea la luz al reparar
@export var parpadeos: int = 8
## Brillo del fondo con la luz encendida (1.0 = normal, menor = mas oscuro)
@export_range(0.0, 1.0) var brillo_luz: float = 0.45
## Fuerza del temblor de camara (en pixeles) mientras parpadea la luz
@export var fuerza_temblor: float = 5.0
## Brillo del fondo en los instantes "apagados" del parpadeo (mas bajo = parpadeo mas marcado)
@export_range(0.0, 1.0) var brillo_apagado: float = 0.2
## Segundos que se queda "sin luz" antes de que parpadee la ventana
@export var pausa_apagon: float = 0.7
## Transicion de parpadeo al subir y bajar: segundos en cerrarse (ir a negro)
@export var parpadeo_cierre: float = 0.3
## Segundos que se queda TOTALMENTE negro antes de cambiar de escenario
@export var parpadeo_pausa_negro: float = 1
## Segundos en abrirse (volver a ver el nuevo escenario)
@export var parpadeo_apertura: float = 0.3

@export_group("Control por manos")
## Si esta activo, al abrir el panel de codigo se abre solo la camara de manos (Python)
@export var usar_manos: bool = true
## Ruta completa del python.exe que tiene mediapipe y opencv instalados
@export var comando_python: String = "C:/Users/kalid/AppData/Local/Microsoft/WindowsApps/PythonSoftwareFoundation.Python.3.13_qbz5n2kfra8p0/python.exe"
## Script de Python que cuenta los dedos
@export_file("*.py") var script_manos: String = "res://VisionManos/contar_dedos.py"

@export_group("Ventana de la pared derecha")
@export var titulo_ventana: String = "Información"
## Arrastra aqui la imagen que quieres mostrar en la ventana emergente de la pared derecha
@export var imagen_ventana: Texture2D
## Texto opcional debajo de la imagen
@export_multiline var texto_ventana: String = ""
## Tamaño maximo con el que se muestra la imagen en la ventana
@export var tamano_imagen: Vector2 = Vector2(720, 405)

const VentanaImagenScript = preload("res://ventana_imagen.gd")
const PanelCodigoScript = preload("res://tutorial/panel_codigo.gd")
const MinijuegoScript = preload("res://tutorial/minijuego_tuberias.gd")
const MenuPausaScript = preload("res://menu/menu_pausa.gd")

var reparando := false
var luz_encendida := false
var puerta_abierta := false
var saliendo := false

var panel_codigo: PanelCodigoScript
var minijuego: MinijuegoScript
var ventana_pared: VentanaImagenScript
var _pared_ya_mostrada := false # no se reabre hasta que el jugador se aleje de la pared y vuelva
var luz_puerta: Node2D
var halo_puerta: Node2D
var _bordes_ventila: Array = []
var _tiempo := 0.0
var _temblando := false
var _ventana_parpadeando := false
var _en_transicion := false
var _negro_parpadeo: ColorRect
var _capa_ventana: Sprite2D
var _ventana_pendiente := false # el parpadeo de la ventana espera a que el jugador baje

## Zonas con las que se interactua SOLO con la tecla E: {id, forma, escenario, distancia, aviso}
var _zonas: Array = []
var _zona_actual: Dictionary = {}
var _aviso: Label

var _mensaje: Label
var _fundido: ColorRect
var _texto_final: Label
var _tween_mensaje: Tween

var _pid_manos: int = -1 # proceso de Python (camara de manos)


func _ready():
	# Borde brillante de las zonas de ventilacion (se enciende al acercarse)
	_crear_borde_brillante($Suelo/Area2D/CollisionShape2D, escenario_abajo)
	_crear_borde_brillante($Suelo/Area2D2/CollisionShape2D, escenario_arriba)
	_crear_borde_brillante($Suelo/Reparar/ClickReparar, escenario_arriba)
	_crear_borde_brillante($Suelo/Codigo/ZonaCodigo, escenario_abajo)
	_crear_panel_codigo()
	_crear_minijuego()
	_crear_ventana_pared()
	_crear_luz_puerta()
	_crear_interfaz()
	_registrar_zonas()
	mostrar_abajo()
	_crear_menu_pausa()
	player.play() # siempre al final, para que el ESC de un panel abierto no pause el juego


func _exit_tree() -> void:
	_detener_manos() # por si se cierra el juego o se cambia de escena con la camara abierta
	Sfx.detener_todo()


func esta_cerca(zona: Node2D, distancia: float = -1.0) -> bool:
	if distancia < 0.0:
		distancia = distancia_interaccion
	return jugador.global_position.distance_to(zona.global_position) <= distancia


func _process(delta: float) -> void:
	_tiempo += delta
	if _temblando:
		camara.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * fuerza_temblor
		player.stop()
	var pulso := 0.65 + 0.35 * sin(_tiempo * 6.0)

	# Ventilas: el borde brilla solo si estas cerca y esa zona esta en pantalla
	for b in _bordes_ventila:
		var cerca: bool = b.escenario.visible and not saliendo and not panel_codigo.abierto and not minijuego.abierto and esta_cerca(b.zona)
		b.nodo.visible = cerca
		if cerca:
			b.nodo.modulate.a = pulso

	# Zona con la que se puede interactuar ahora (la mas cercana) y aviso "[E]"
	_zona_actual = _buscar_zona_cercana()
	_aviso.visible = not _zona_actual.is_empty()
	if not _zona_actual.is_empty():
		_aviso.text = "[E]  " + str(_zona_actual["aviso"])

	# Puerta desbloqueada: el halo respira suavemente
	if puerta_abierta and halo_puerta != null:
		halo_puerta.modulate.a = 0.55 + 0.45 * sin(_tiempo * 3.0)

# =============================================================================
#  INTERACCION (solo tecla E)
# =============================================================================

func _registrar_zonas() -> void:
	_zonas = [
		{"id": &"subir", "forma": $Suelo/Area2D/CollisionShape2D, "escenario": escenario_abajo,
			"distancia": distancia_interaccion, "aviso": "Subir por la ventila"},
		{"id": &"bajar", "forma": $Suelo/Area2D2/CollisionShape2D, "escenario": escenario_arriba,
			"distancia": distancia_interaccion, "aviso": "Bajar por la ventila"},
		{"id": &"reparar", "forma": $Suelo/Reparar/ClickReparar, "escenario": escenario_arriba,
			"distancia": distancia_interaccion, "aviso": "Reparar el panel electrico"},
		{"id": &"codigo", "forma": $Suelo/Codigo/ZonaCodigo, "escenario": escenario_abajo,
			"distancia": distancia_interaccion, "aviso": "Usar el panel de codigo"},
		{"id": &"puerta", "forma": $Suelo/Puerta/ZonaPuerta, "escenario": escenario_abajo,
			"distancia": distancia_puerta, "aviso": "Salir por la puerta"},
	]


## Falso mientras hay una transicion, un panel abierto, una reparacion o se esta saliendo
func _puede_interactuar() -> bool:
	return not (_en_transicion or saliendo or reparando or jugador.reparando
			or panel_codigo.abierto or minijuego.abierto or ventana_pared.abierto)


func _buscar_zona_cercana() -> Dictionary:
	if not _puede_interactuar():
		return {}
	var mejor: Dictionary = {}
	var mejor_d: float = INF
	for z: Dictionary in _zonas:
		var escenario: Node2D = z["escenario"]
		var forma: Node2D = z["forma"]
		if not escenario.visible or not esta_cerca(forma, z["distancia"]):
			continue
		var d: float = jugador.global_position.distance_to(forma.global_position)
		if d < mejor_d:
			mejor_d = d
			mejor = z
	return mejor


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.physical_keycode != KEY_E:
		return
	if _zona_actual.is_empty() or not _puede_interactuar():
		return
	get_viewport().set_input_as_handled()
	_interactuar(_zona_actual["id"])


func _interactuar(id: StringName) -> void:
	match id:
		&"subir":
			ir_arriba()
		&"bajar":
			ir_abajo()
		&"reparar":
			abrir_minijuego()
		&"codigo":
			if puerta_abierta:
				_mostrar_mensaje("El panel ya esta desbloqueado")
			else:
				abrir_panel()
		&"puerta":
			if not puerta_abierta:
				Sfx.reproducir(&"error")
				_mostrar_mensaje("La puerta esta bloqueada. Necesitas el codigo del panel")
			else:
				salir()


func ir_arriba():
	if _en_transicion or reparando:
		return
	await _transicion_parpadeo(func():
		jugador.global_position = punto_arriba.global_position
		jugador.velocity = Vector2.ZERO
		mostrar_arriba()
		camara.reset_smoothing())


## Transicion tipo parpadeo: la pantalla se va a negro, y SOLO cuando ya esta totalmente negra
## (y tras una pausa) se ejecuta el cambio de escenario; despues se abre de nuevo.
func _transicion_parpadeo(cambio: Callable) -> void:
	_en_transicion = true
	jugador.reparando = true # congela al jugador mientras dura el parpadeo
	Sfx.reproducir(&"ventila") # entra a la ventila

	# 1) Cerrar: a negro completo
	var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(_negro_parpadeo, "color:a", 1.0, parpadeo_cierre)
	await t.finished

	# 2) Ya es negro total: espera y recien ahi cambia de escenario
	Sfx.reproducir(&"dentro_ventila") # ambiente dentro de la ventila mientras la pantalla esta negra
	await get_tree().create_timer(parpadeo_pausa_negro).timeout
	cambio.call()
	Sfx.detener(&"dentro_ventila", 0.3)
	await get_tree().create_timer(0.05).timeout # deja que el nuevo escenario se dibuje

	# 3) Abrir: de negro al nuevo escenario
	t = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(_negro_parpadeo, "color:a", 0.0, parpadeo_apertura)
	await t.finished

	jugador.reparando = false
	_en_transicion = false

func ir_abajo():
	if _en_transicion or reparando:
		return
	await _transicion_parpadeo(func():
		jugador.global_position = punto_abajo.global_position
		jugador.velocity = Vector2.ZERO
		mostrar_abajo()
		camara.reset_smoothing())

func mostrar_arriba():
	escenario_arriba.visible = true
	escenario_abajo.visible = false
	if luz_puerta != null:
		luz_puerta.visible = false
	camara.limit_top = -1236
	camara.limit_bottom = -514

func mostrar_abajo():
	escenario_abajo.visible = true
	escenario_arriba.visible = false
	if luz_puerta != null:
		luz_puerta.visible = puerta_abierta
	camara.limit_top = -514
	camara.limit_bottom = 208
	if _ventana_pendiente:
		_ventana_pendiente = false
		_parpadeo_ventana()

## Pone la luz de los fondos: encendida/apagada + nivel de brillo (1.0 = normal)
func _poner_luz(encendida: bool, brillo: float) -> void:
	var color := Color(brillo, brillo, brillo, 1.0)
	escenario_abajo.texture = TEX_LUZ_ENCENDIDA if encendida else TEX_LUZ_APAGADA
	escenario_abajo.modulate = color
	escenario_arriba.modulate = color


func reparar():
	if reparando or luz_encendida:
		return
	reparando = true
	jugador.reparando = true
	sprite.play("fix")
	Sfx.reproducir(&"reparar")
	await sprite.animation_finished

	# 1) La luz del cuarto parpadea (solo brillo, el fondo sigue siendo el ORIGINAL).
	_temblando = true # la camara tiembla mientras dura el parpadeo
	Sfx.reproducir(&"temblor")
	var i := 0
	while i < parpadeos:
		_poner_luz(false, 1.0)
		await get_tree().create_timer(randf_range(0.08, 0.25)).timeout
		_poner_luz(false, brillo_apagado)
		await get_tree().create_timer(randf_range(0.08, 0.3)).timeout
		i += 1

	_temblando = false
	Sfx.detener(&"temblor", 0.3)
	camara.offset = Vector2.ZERO

	# 2) Se va la luz: el cuarto se queda oscuro, todavia con el fondo original
	_poner_luz(false, brillo_luz)
	luz_encendida = true
	await get_tree().create_timer(pausa_apagon).timeout

	jugador.reparando = false
	reparando = false

	# 3) Parpadeo de la ventana: se intercambia el fondo original <-> el de la revelacion.
	# La ventana esta en el cuarto de ABAJO: si el jugador esta arriba, espera a que baje.
	if escenario_abajo.visible:
		_parpadeo_ventana()
	else:
		_ventana_pendiente = true


## Parpadeo SIN FIN y fluido de la ventana: sobre el fondo original se pone una capa con el fondo
## de la revelacion del codigo y su opacidad sube y baja suavemente (crossfade).
func _parpadeo_ventana() -> void:
	if _ventana_parpadeando:
		return
	_ventana_parpadeando = true

	# Capa encima del fondo (misma posicion y tamano); hereda el brillo del fondo
	_capa_ventana = Sprite2D.new()
	_capa_ventana.texture = TEX_LUZ_ENCENDIDA
	_capa_ventana.modulate.a = 0.0
	escenario_abajo.add_child(_capa_ventana)

	while is_inside_tree():
		var t := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(_capa_ventana, "modulate:a", 1.0, randf_range(0.35, 0.7))
		await t.finished
		t = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_property(_capa_ventana, "modulate:a", 0.0, randf_range(0.45, 0.9))
		await t.finished


# =============================================================================
#  BORDE BRILLANTE DE VENTILAS
# =============================================================================

func _crear_borde_brillante(forma: CollisionShape2D, escenario: Node2D) -> void:
	var rect := forma.shape as RectangleShape2D
	var m := rect.size / 2.0
	var puntos := PackedVector2Array([
		Vector2(-m.x, -m.y), Vector2(m.x, -m.y), Vector2(m.x, m.y), Vector2(-m.x, m.y)])

	var nodo := Node2D.new()
	nodo.visible = false
	nodo.z_index = 20
	forma.add_child(nodo)
	nodo.add_child(_crear_linea(puntos, 14.0, Color(0.2, 0.9, 1.0, 0.25))) # resplandor
	nodo.add_child(_crear_linea(puntos, 3.0, Color(0.7, 1.0, 1.0, 1.0)))   # borde

	_bordes_ventila.append({"zona": forma, "nodo": nodo, "escenario": escenario})


func _crear_linea(puntos: PackedVector2Array, ancho: float, color: Color) -> Line2D:
	var l := Line2D.new()
	l.points = puntos
	l.closed = true
	l.width = ancho
	l.default_color = color
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD # suma luz, se ve "neon"
	l.material = mat
	return l


# =============================================================================
#  PANEL DE CODIGO
# =============================================================================

func _crear_panel_codigo() -> void:
	panel_codigo = PanelCodigoScript.new()
	add_child(panel_codigo)
	panel_codigo.codigo_correcto.connect(_on_codigo_correcto)
	panel_codigo.cerrado.connect(_on_panel_cerrado)
	panel_codigo.cerrado.connect(_detener_manos)


func abrir_panel() -> void:
	jugador.reparando = true # congela al jugador mientras escribe
	jugador.velocity = Vector2.ZERO
	if sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")
	panel_codigo.abrir()
	_iniciar_manos()


func _on_panel_cerrado() -> void:
	if not saliendo:
		jugador.reparando = false


func _on_codigo_correcto() -> void:
	abrir_puerta()


# =============================================================================
#  CAMARA DE MANOS (Python)
# =============================================================================

## Abre contar_dedos.py en segundo plano, sin consola. Si ya esta corriendo, no hace nada.
func _iniciar_manos() -> void:
	if not usar_manos:
		return
	if _pid_manos > 0 and OS.is_process_running(_pid_manos):
		return
	var ruta: String = ProjectSettings.globalize_path(script_manos)
	_pid_manos = OS.create_process(comando_python, [ruta], false)
	if _pid_manos <= 0:
		_pid_manos = -1
		_mostrar_mensaje("No se pudo abrir la camara de manos. Usa el teclado", 3.0)


## Cierra la camara de manos si esta abierta
func _detener_manos() -> void:
	if _pid_manos > 0 and OS.is_process_running(_pid_manos):
		OS.kill(_pid_manos)
	_pid_manos = -1


# =============================================================================
#  PUERTA
# =============================================================================

## Dibuja (oculta) la iluminacion de la puerta como hijos de su zona de colision,
## asi se acomoda sola si mueves/redimensionas $Suelo/Puerta/ZonaPuerta en el editor.
func _crear_luz_puerta() -> void:
	var forma: CollisionShape2D = $Suelo/Puerta/ZonaPuerta
	var m := (forma.shape as RectangleShape2D).size / 2.0
	var verde := Color(0.25, 1.0, 0.5)

	luz_puerta = Node2D.new()
	luz_puerta.visible = false
	luz_puerta.z_index = 20
	forma.add_child(luz_puerta)

	var marco := PackedVector2Array([
		Vector2(-m.x, -m.y), Vector2(m.x, -m.y), Vector2(m.x, m.y), Vector2(-m.x, m.y)])

	# Relleno suave de luz sobre la puerta
	var relleno := Polygon2D.new()
	relleno.polygon = marco
	relleno.color = Color(verde.r, verde.g, verde.b, 0.12)
	relleno.material = _material_aditivo()
	luz_puerta.add_child(relleno)

	# Halo + borde (el halo es lo que "respira" en _process)
	halo_puerta = Node2D.new()
	luz_puerta.add_child(halo_puerta)
	halo_puerta.add_child(_crear_linea(marco, 22.0, Color(verde.r, verde.g, verde.b, 0.22)))
	halo_puerta.add_child(_crear_linea(marco, 12.0, Color(verde.r, verde.g, verde.b, 0.30)))
	luz_puerta.add_child(_crear_linea(marco, 4.0, Color(0.8, 1.0, 0.85, 1.0)))

	# La lampara roja de arriba pasa a verde (posicion relativa al centro de la puerta)
	var lampara := Polygon2D.new()
	lampara.polygon = _rect_poligono(Vector2(-6.5, -206.5), Vector2(72, 30))
	lampara.color = Color(0.3, 1.0, 0.5, 0.95)
	luz_puerta.add_child(lampara)
	var brillo_lampara := Polygon2D.new()
	brillo_lampara.polygon = _rect_poligono(Vector2(-6.5, -206.5), Vector2(110, 60))
	brillo_lampara.color = Color(verde.r, verde.g, verde.b, 0.25)
	brillo_lampara.material = _material_aditivo()
	luz_puerta.add_child(brillo_lampara)


func _rect_poligono(centro: Vector2, tam: Vector2) -> PackedVector2Array:
	var h := tam / 2.0
	return PackedVector2Array([
		centro + Vector2(-h.x, -h.y), centro + Vector2(h.x, -h.y),
		centro + Vector2(h.x, h.y), centro + Vector2(-h.x, h.y)])


func _material_aditivo() -> CanvasItemMaterial:
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return mat


func abrir_puerta() -> void:
	puerta_abierta = true
	luz_puerta.visible = escenario_abajo.visible
	luz_puerta.modulate.a = 0.0
	create_tween().tween_property(luz_puerta, "modulate:a", 1.0, 0.8)
	_mostrar_mensaje("PUERTA DESBLOQUEADA - acercate y presiona E para salir", 3.0)


func salir() -> void:
	saliendo = true
	jugador.reparando = true
	jugador.velocity = Vector2.ZERO
	var t := create_tween()
	t.tween_property(_fundido, "color:a", 1.0, 1.0)
	await t.finished
	if escena_siguiente != "" and ResourceLoader.exists(escena_siguiente):
		if comic_al_salir != null:
			ComicScript.ir(get_tree(), comic_al_salir, escena_siguiente, comic_segundos_por_vineta)
		else:
			get_tree().change_scene_to_file(escena_siguiente)
	else:
		_texto_final.visible = true # no hay siguiente nivel todavia


# =============================================================================
#  INTERFAZ (mensajes, fundido a negro, texto final)
# =============================================================================

func _crear_interfaz() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 40
	add_child(capa)

	_fundido = ColorRect.new()
	_fundido.color = Color(0, 0, 0, 0)
	_fundido.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fundido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_fundido)

	_negro_parpadeo = ColorRect.new()
	_negro_parpadeo.color = Color(0, 0, 0, 0)
	_negro_parpadeo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_negro_parpadeo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_negro_parpadeo)

	_aviso = Label.new()
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_aviso.offset_top = -90
	_aviso.offset_bottom = -45
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso.add_theme_font_size_override("font_size", 24)
	_aviso.add_theme_constant_override("outline_size", 2)
	_aviso.add_theme_color_override("font_outline_color", Color.WHITE)
	_aviso.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_aviso.visible = false
	capa.add_child(_aviso)

	_mensaje = Label.new()
	_mensaje.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_mensaje.offset_top = 40
	_mensaje.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mensaje.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mensaje.add_theme_font_size_override("font_size", 26)
	_mensaje.add_theme_constant_override("outline_size", 8)
	_mensaje.add_theme_color_override("font_outline_color", Color.BLACK)
	_mensaje.modulate.a = 0.0
	capa.add_child(_mensaje)

	_texto_final = Label.new()
	_texto_final.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_texto_final.text = "¡ESCAPASTE DEL LABORATORIO!"
	_texto_final.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto_final.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_texto_final.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texto_final.add_theme_font_size_override("font_size", 48)
	_texto_final.add_theme_color_override("font_color", Color(0.3, 1.0, 0.5))
	_texto_final.visible = false
	capa.add_child(_texto_final)


func _mostrar_mensaje(texto: String, duracion: float = 1.8) -> void:
	_mensaje.text = texto
	if _tween_mensaje != null:
		_tween_mensaje.kill()
	_mensaje.modulate.a = 1.0
	_tween_mensaje = create_tween()
	_tween_mensaje.tween_interval(duracion)
	_tween_mensaje.tween_property(_mensaje, "modulate:a", 0.0, 0.5)


# =============================================================================
#  MINIJUEGO DE REPARAR (tuberias)
# =============================================================================

func _crear_minijuego() -> void:
	minijuego = MinijuegoScript.new()
	minijuego.codigo_a_revelar = PanelCodigoScript.CODIGO_CORRECTO # un solo codigo para todo
	add_child(minijuego)
	minijuego.cerrado.connect(_on_minijuego_cerrado)


func abrir_minijuego() -> void:
	jugador.reparando = true # congela al jugador mientras juega
	jugador.velocity = Vector2.ZERO
	if sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")
	minijuego.abrir()


func _on_minijuego_cerrado() -> void:
	if minijuego.resuelto and not luz_encendida and not reparando:
		reparar() # animacion de arreglar + se enciende la luz del cuarto
	else:
		jugador.reparando = false


# =============================================================================
#  VENTANA EMERGENTE DE LA PARED DERECHA
# =============================================================================

## Al acercarte a la pared derecha (nodo ZonaPared) sale una ventana con una imagen.
## La imagen, el titulo y el texto se cambian en el Inspector del nodo raiz.
func _crear_ventana_pared() -> void:
	ventana_pared = VentanaImagenScript.new()
	ventana_pared.titulo = titulo_ventana
	ventana_pared.imagen = imagen_ventana
	ventana_pared.texto = texto_ventana
	ventana_pared.tamano_imagen = tamano_imagen
	add_child(ventana_pared)
	ventana_pared.cerrada.connect(_on_ventana_pared_cerrada)
	if has_node("ZonaPared"):
		$ZonaPared.body_entered.connect(_on_pared_entrada)
		$ZonaPared.body_exited.connect(_on_pared_salida)


func _on_pared_entrada(cuerpo: Node) -> void:
	if cuerpo != jugador or _pared_ya_mostrada or not _puede_interactuar():
		return
	_pared_ya_mostrada = true
	jugador.reparando = true # congela al jugador mientras la ventana esta abierta
	jugador.velocity = Vector2.ZERO
	if sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")
	ventana_pared.abrir()


func _on_pared_salida(cuerpo: Node) -> void:
	if cuerpo == jugador:
		_pared_ya_mostrada = false # al volver a acercarte, sale otra vez


func _on_ventana_pared_cerrada() -> void:
	if not reparando and not saliendo:
		jugador.reparando = false


# =============================================================================
#  MENU DE PAUSA (ESC)
# =============================================================================

func _crear_menu_pausa() -> void:
	var pausa := MenuPausaScript.new()
	pausa.puede_pausar = func() -> bool: return _puede_interactuar()
	add_child(pausa)
	add_child(preload("res://menu/ventana_controles.gd").new())
