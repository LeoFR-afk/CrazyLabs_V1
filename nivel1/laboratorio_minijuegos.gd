extends Node
## Minijuegos del Nivel 1 (terminal, memoria de colores, escaneo rapido y laberinto).
## Lo crea nivel1.gd; los valores (digitos, camara de manos, etc.) se configuran en el Inspector
## del nodo raiz del nivel 1.
##
## Se interactua con la tecla E estando junto al dispositivo (el borde brilla al acercarse).
## Dispositivos = nodos Area2D dentro de "Minijuegos" (cada uno con un CollisionShape2D rectangular):
##   - MinijuegoLaberinto -> laberinto (llevar el cubo de A a B)
##   - MinijuegoPreguntas -> terminal de cultura general
##   - MinijuegoMemoria   -> memoria de colores
##   - MinijuegoGrid      -> escaneo rapido / memoria espacial
##   - PanelFinal         -> panel de 4 interruptores (se abre solo con los CUATRO minijuegos completos)
## Al acertar la combinacion de interruptores se desbloquea la puerta del nivel
## (si "puerta_requiere_panel" esta activo).

signal acceso_concedido

const LaberintoScript = preload("res://campo_de_pruebas/minijuego_laberinto.gd")
const PreguntasScript = preload("res://campo_de_pruebas/minijuego_preguntas.gd")
const MemoriaScript = preload("res://campo_de_pruebas/minijuego_memoria.gd")
const GridScript = preload("res://campo_de_pruebas/minijuego_grid.gd")
const InterruptoresScript = preload("res://nivel1/panel_interruptores.gd")

# --- configuracion (la pone nivel1.gd antes de llamar a iniciar())
var nivel
var longitudes_secuencia: Array[int] = [3, 4, 5]
var laberinto_columnas: int = 9
var laberinto_filas: int = 7
var patron_interruptores: Array[bool] = [true, false, false, true]
var grid_tamanos: Array[int] = [4, 4, 5]
var grid_cantidades: Array[int] = [4, 6, 8]
var grid_tiempos: Array[float] = [3.0, 2.5, 2.5]
var margen_interaccion: float = 40.0
var usar_manos: bool = true
var comando_python: String = "python"
var script_manos: String = "res://VisionManos/contar_dedos.py"
## Si es true, el panel final se abre sin haber completado los minijuegos (para probar)
var saltar_requisitos: bool = false

var acceso_concedido_ok: bool = false

var _jugador
var _laberinto: LaberintoScript
var _preguntas: PreguntasScript
var _memoria: MemoriaScript
var _grid: GridScript
var _final: InterruptoresScript

var _laberinto_completo: bool = false
var _terminal_completa: bool = false
var _memoria_completa: bool = false
var _grid_completo: bool = false

var _zonas: Array = []          # {id, area, forma, aviso, borde}
var _zona_actual: Dictionary = {}
var _tiempo: float = 0.0
var _aviso: Label
var _pid_manos: int = -1        # proceso de Python (camara de manos)


func iniciar() -> void:
	_jugador = nivel.get_node("JugadorPrueba")
	_crear_minijuegos()
	_crear_aviso()
	_registrar_zonas()
	if saltar_requisitos:
		_laberinto_completo = true
		_terminal_completa = true
		_memoria_completa = true
		_grid_completo = true


func _exit_tree() -> void:
	_detener_manos() # por si se cierra el juego o se cambia de escena con la camara abierta


func hay_panel_abierto() -> bool:
	return _laberinto.abierto or _preguntas.abierto or _memoria.abierto or _grid.abierto or _final.abierto


func _process(delta: float) -> void:
	_tiempo += delta
	var pulso: float = 0.65 + 0.35 * sin(_tiempo * 6.0)
	var libre: bool = nivel._puede_interactuar()

	# El borde de cada dispositivo brilla solo si estas cerca (y no hay un panel abierto)
	var mejor: Dictionary = {}
	var mejor_d: float = INF
	for z: Dictionary in _zonas:
		var cerca: bool = libre and _esta_cerca(z)
		var borde: Node2D = z["borde"]
		borde.visible = cerca
		if cerca:
			borde.modulate.a = pulso
			var d: float = absf(_jugador.global_position.x - (z["forma"] as Node2D).global_position.x)
			if d < mejor_d:
				mejor_d = d
				mejor = z
	_zona_actual = mejor

	_aviso.visible = not mejor.is_empty()
	if not mejor.is_empty():
		_aviso.text = "[E]  " + str(mejor["aviso"])


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.physical_keycode != KEY_E:
		return
	if _zona_actual.is_empty() or not nivel._puede_interactuar():
		return
	get_viewport().set_input_as_handled() # que la "e" no se escriba en el campo de la terminal
	_abrir_zona(_zona_actual["id"])


# =============================================================================
#  ZONAS DE INTERACCION
# =============================================================================

func _registrar_zonas() -> void:
	_registrar_zona(&"laberinto", "MinijuegoLaberinto", "Resolver laberinto", "")
	_registrar_zona(&"preguntas", "MinijuegoPreguntas", "Usar terminal", "")
	_registrar_zona(&"memoria", "MinijuegoMemoria", "Usar dispositivo de memoria", "")
	_registrar_zona(&"grid", "MinijuegoGrid", "Iniciar escaneo rápido", "")
	_registrar_zona(&"final", "PanelFinal", "Usar panel de seguridad", "")


func _registrar_zona(id: StringName, nombre: String, aviso: String, dibujo: String) -> void:
	var area := nivel.get_node_or_null("Minijuegos/" + nombre) as Area2D
	if area == null:
		push_warning("Nivel 1: falta el nodo Minijuegos/%s" % nombre)
		return
	var forma: CollisionShape2D = null
	for hijo in area.get_children():
		if hijo is CollisionShape2D and hijo.shape is RectangleShape2D:
			forma = hijo
			break
	if forma == null:
		return
	if dibujo != "":
		_dibujar_dispositivo(forma, dibujo)
	_zonas.append({"id": id, "area": area, "forma": forma, "aviso": aviso, "borde": _crear_borde_brillante(forma)})


func _esta_cerca(z: Dictionary) -> bool:
	var area: Area2D = z["area"]
	if area.overlaps_body(_jugador):
		return true
	# Respaldo: el jugador esta junto a la zona (a su altura) aunque no la toque exactamente
	var forma: CollisionShape2D = z["forma"]
	var tam: Vector2 = (forma.shape as RectangleShape2D).size * forma.global_scale.abs()
	var dist: Vector2 = (_jugador.global_position - forma.global_position).abs()
	return dist.x <= tam.x / 2.0 + margen_interaccion and dist.y <= 160.0


func _abrir_zona(id: StringName) -> void:
	match id:
		&"laberinto":
			_congelar_jugador()
			_laberinto.abrir()
		&"preguntas":
			_congelar_jugador()
			_preguntas.abrir()
		&"memoria":
			_congelar_jugador()
			_memoria.abrir()
		&"grid":
			_congelar_jugador()
			_grid.abrir()
		&"final":
			if not (_laberinto_completo and _terminal_completa and _memoria_completa and _grid_completo):
				var faltan: PackedStringArray = []
				if not _laberinto_completo:
					faltan.append("el laberinto")
				if not _terminal_completa:
					faltan.append("la terminal de preguntas")
				if not _memoria_completa:
					faltan.append("la memoria de colores")
				if not _grid_completo:
					faltan.append("el escaneo rápido")
				Sfx.reproducir(&"error")
				nivel.mostrar_mensaje("Panel bloqueado. Falta completar: " + ", ".join(faltan), 3.0)
				return
			_congelar_jugador()
			_final.abrir()
			_iniciar_manos()


## Congela al jugador mientras hay un panel abierto
func _congelar_jugador() -> void:
	_jugador.reparando = true
	_jugador.velocity = Vector2.ZERO
	var sprite := _jugador.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")


func _on_panel_cerrado() -> void:
	_jugador.reparando = false


# =============================================================================
#  MINIJUEGOS
# =============================================================================

func _crear_minijuegos() -> void:
	_laberinto = LaberintoScript.new()
	_laberinto.columnas = laberinto_columnas
	_laberinto.filas = laberinto_filas
	nivel.add_child(_laberinto)
	_laberinto.cerrado.connect(_on_panel_cerrado)
	_laberinto.completado.connect(_on_laberinto_completado)

	_preguntas = PreguntasScript.new()
	nivel.add_child(_preguntas)
	_preguntas.cerrado.connect(_on_panel_cerrado)
	_preguntas.completado.connect(_on_terminal_completada)

	_memoria = MemoriaScript.new()
	_memoria.longitudes = longitudes_secuencia
	nivel.add_child(_memoria)
	_memoria.cerrado.connect(_on_panel_cerrado)
	_memoria.completado.connect(_on_memoria_completada)

	_grid = GridScript.new()
	_grid.tamanos.assign(grid_tamanos)
	_grid.cantidades.assign(grid_cantidades)
	_grid.tiempos_vista.assign(grid_tiempos)
	nivel.add_child(_grid)
	_grid.cerrado.connect(_on_panel_cerrado)
	_grid.completado.connect(_on_grid_completado)

	_final = InterruptoresScript.new()
	_final.patron.assign(patron_interruptores)
	nivel.add_child(_final)
	_final.cerrado.connect(_on_panel_cerrado)
	_final.cerrado.connect(_detener_manos)
	_final.acceso_concedido.connect(_on_acceso_concedido)


func _on_laberinto_completado() -> void:
	_laberinto_completo = true


func _on_terminal_completada(_digitos: Array) -> void:
	_terminal_completa = true


func _on_memoria_completada(_digitos: Array) -> void:
	_memoria_completa = true


func _on_grid_completado() -> void:
	_grid_completo = true


func _on_acceso_concedido() -> void:
	acceso_concedido_ok = true
	acceso_concedido.emit()


# =============================================================================
#  CAMARA DE MANOS (Python)
# =============================================================================

## Abre contar_dedos.py en segundo plano (sin consola). Si ya esta corriendo, no hace nada.
func _iniciar_manos() -> void:
	if not usar_manos:
		return
	if _pid_manos > 0 and OS.is_process_running(_pid_manos):
		return
	var ruta: String = ProjectSettings.globalize_path(script_manos)
	_pid_manos = OS.create_process(comando_python, [ruta], true)
	if _pid_manos <= 0:
		_pid_manos = -1
		nivel.mostrar_mensaje("No se pudo abrir la camara de manos. Usa el teclado", 3.0)


## Cierra la camara de manos si esta abierta
func _detener_manos() -> void:
	if _pid_manos > 0 and OS.is_process_running(_pid_manos):
		OS.kill(_pid_manos)
	_pid_manos = -1


# =============================================================================
#  APARIENCIA: borde brillante, aviso "[E]" y dibujo de los dispositivos sin sprite
# =============================================================================

func _crear_aviso() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 40
	nivel.add_child(capa)
	_aviso = Label.new()
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_aviso.offset_top = -90
	_aviso.offset_bottom = -45
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso.add_theme_font_size_override("font_size", 24)
	_aviso.add_theme_constant_override("outline_size", 2)
	_aviso.add_theme_color_override("font_outline_color", Color.WHITE)
	_aviso.visible = false
	capa.add_child(_aviso)


func _crear_borde_brillante(forma: CollisionShape2D) -> Node2D:
	var rect := forma.shape as RectangleShape2D
	var m := rect.size / 2.0
	var puntos := _rect(m)

	var nodo := Node2D.new()
	nodo.visible = false
	nodo.z_index = 20
	forma.add_child(nodo)
	nodo.add_child(_crear_linea(puntos, 14.0, Color(0.2, 0.9, 1.0, 0.25))) # resplandor
	nodo.add_child(_crear_linea(puntos, 3.0, Color(0.7, 1.0, 1.0, 1.0)))   # borde
	return nodo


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


func _rect(m: Vector2, centro: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	return PackedVector2Array([
		centro + Vector2(-m.x, -m.y), centro + Vector2(m.x, -m.y),
		centro + Vector2(m.x, m.y), centro + Vector2(-m.x, m.y)])


## Consola sencilla para los dispositivos que no tienen sprite: cuerpo oscuro + pantalla + luces
func _dibujar_dispositivo(forma: CollisionShape2D, tipo: String) -> void:
	var tam: Vector2 = (forma.shape as RectangleShape2D).size
	var raiz := Node2D.new()
	raiz.name = "Dibujo"
	forma.add_child(raiz)

	var cuerpo_m := Vector2(tam.x * 0.36, tam.y * 0.5)
	var cuerpo := Polygon2D.new()
	cuerpo.polygon = _rect(cuerpo_m, Vector2(0, tam.y * 0.5 - cuerpo_m.y)) # apoyado en la base de la zona
	cuerpo.color = Color(0.08, 0.1, 0.18)
	raiz.add_child(cuerpo)
	var borde := Line2D.new()
	borde.points = cuerpo.polygon
	borde.closed = true
	borde.width = 4.0
	borde.default_color = Color(0.25, 0.55, 0.75)
	raiz.add_child(borde)

	var pantalla_m := Vector2(cuerpo_m.x * 0.78, cuerpo_m.y * 0.6)
	var techo_cuerpo: float = tam.y * 0.5 - cuerpo_m.y * 2.0
	var pantalla_c := Vector2(0, techo_cuerpo + cuerpo_m.y * 0.15 + pantalla_m.y)
	var pantalla := Polygon2D.new()
	pantalla.polygon = _rect(pantalla_m, pantalla_c)
	pantalla.color = Color(0.02, 0.05, 0.1)
	raiz.add_child(pantalla)

	if tipo == "colores":
		var colores := [Color(0.9, 0.12, 0.12), Color(0.15, 0.4, 1.0), Color(0.15, 0.8, 0.25), Color(1.0, 0.85, 0.1)]
		for i in 4:
			var luz := Polygon2D.new()
			var c := pantalla_c + Vector2((i % 2 - 0.5) * pantalla_m.x * 0.9, (floori(i / 2.0) - 0.5) * pantalla_m.y * 0.9)
			luz.polygon = _rect(Vector2(pantalla_m.x * 0.32, pantalla_m.y * 0.32), c)
			luz.color = colores[i]
			raiz.add_child(luz)
	elif tipo == "grid":
		for i in 9:
			var luz := Polygon2D.new()
			var c := pantalla_c + Vector2((i % 3 - 1) * pantalla_m.x * 0.6, (floori(i / 3.0) - 1) * pantalla_m.y * 0.62)
			luz.polygon = _rect(Vector2(pantalla_m.x * 0.2, pantalla_m.y * 0.2), c)
			luz.color = Color(1.0, 0.85, 0.2) if i in [0, 4, 5, 7] else Color(0.2, 0.28, 0.45)
			raiz.add_child(luz)
