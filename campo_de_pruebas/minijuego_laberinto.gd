extends CanvasLayer
## MINIJUEGO: LABERINTO
## Se construye por codigo. Lo abre nivel1/laboratorio_minijuegos.gd al presionar E frente a
## Minijuegos/MinijuegoLaberinto.
##
## - Hay que llevar el cubo desde el punto A (arriba a la izquierda) hasta el punto B (abajo a la derecha).
## - El cubo se mueve casilla por casilla: flechas o WASD, o haciendo clic en una casilla vecina.
## - Los muros no se pueden atravesar. El laberinto es nuevo cada vez que se abre el panel.
## - Al llegar a B emite "completado".
## - REINICIAR devuelve el cubo al punto A (mismo laberinto). ESC o CERRAR cierran el panel.
##
## PARA CAMBIAR EL TAMAÑO: Inspector del nodo raiz del nivel 1, grupo "Laberinto".

signal completado
signal cerrado

const COLOR_OK := Color(0.302, 1.0, 0.502, 1.0)
const COLOR_ERROR := Color(1.0, 0.302, 0.302, 1.0)
const COLOR_AVISO := Color(1.0, 1.0, 1.0, 1.0)
const COLOR_CUBO := Color(0.25, 0.9, 1.0, 1.0)
const COLOR_MURO := Color(0.55, 0.65, 0.95, 1.0)

# Bits de los pasillos abiertos de cada casilla
const N: int = 1
const E: int = 2
const S: int = 4
const W: int = 8

## Casillas de ancho y de alto del laberinto
var columnas: int = 9
var filas: int = 7

var abierto: bool = false
var resuelto: bool = false

var _pasillos: Array[int] = []        # por casilla: bits de los lados por donde se puede pasar
var _visitadas: Array[bool] = []
var _cubo: Vector2i = Vector2i.ZERO
var _meta: Vector2i = Vector2i.ZERO
var _pasos: int = 0
var _lado: float = 46.0               # tamaño de cada casilla en pantalla

var _estilo_panel: StyleBoxFlat
var _tablero: Control
var _lbl_mensaje: Label
var _lbl_pasos: Label


func _ready() -> void:
	layer = 50
	visible = false
	# El tamaño de las casillas depende del alto de la pantalla para que el panel completo quepa
	var alto: float = get_viewport().get_visible_rect().size.y
	_lado = floorf(minf(alto * 0.5, 330.0) / filas)
	_construir_ui()


func abrir() -> void:
	_generar()
	_reiniciar()
	visible = true
	abierto = true
	Sfx.reproducir(&"panel")


func cerrar() -> void:
	if not abierto:
		return
	abierto = false
	visible = false
	cerrado.emit()


# ---------------------------------------------------------------- logica

func _indice(c: Vector2i) -> int:
	return c.y * columnas + c.x


func _dentro(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < columnas and c.y < filas


func _delta(dir: int) -> Vector2i:
	match dir:
		N:
			return Vector2i(0, -1)
		E:
			return Vector2i(1, 0)
		S:
			return Vector2i(0, 1)
	return Vector2i(-1, 0)


func _opuesto(dir: int) -> int:
	match dir:
		N:
			return S
		E:
			return W
		S:
			return N
	return E


## Laberinto "perfecto" (un solo camino entre A y B) con busqueda en profundidad: siempre tiene solucion
func _generar() -> void:
	_pasillos.clear()
	_pasillos.resize(columnas * filas)
	_pasillos.fill(0)
	var vistas: Array[bool] = []
	vistas.resize(columnas * filas)
	vistas.fill(false)

	var pila: Array[Vector2i] = [Vector2i.ZERO]
	vistas[0] = true
	while not pila.is_empty():
		var c: Vector2i = pila.back()
		var libres: Array[int] = []
		for dir in [N, E, S, W]:
			var v: Vector2i = c + _delta(dir)
			if _dentro(v) and not vistas[_indice(v)]:
				libres.append(dir)
		if libres.is_empty():
			pila.pop_back()
			continue
		var dir_elegida: int = libres[randi() % libres.size()]
		var vecina: Vector2i = c + _delta(dir_elegida)
		_pasillos[_indice(c)] |= dir_elegida
		_pasillos[_indice(vecina)] |= _opuesto(dir_elegida)
		vistas[_indice(vecina)] = true
		pila.append(vecina)

	_meta = Vector2i(columnas - 1, filas - 1)


func _reiniciar() -> void:
	_cubo = Vector2i.ZERO
	_pasos = 0
	resuelto = false
	_visitadas.clear()
	_visitadas.resize(columnas * filas)
	_visitadas.fill(false)
	_visitadas[0] = true
	_poner_mensaje("Lleva el cubo de A a B (flechas o WASD)", COLOR_AVISO)
	_actualizar_pasos()
	_tablero.queue_redraw()


func _mover(dir: int) -> void:
	if not abierto or resuelto:
		return
	if (_pasillos[_indice(_cubo)] & dir) == 0:
		# Choca con un muro
		create_tween().tween_property(_estilo_panel, "border_color", Color.BLACK, 0.3).from(COLOR_ERROR)
		return
	_cubo += _delta(dir)
	_pasos += 1
	Sfx.reproducir(&"click_panel")
	_visitadas[_indice(_cubo)] = true
	_actualizar_pasos()
	_tablero.queue_redraw()
	if _cubo == _meta:
		resuelto = true
		_poner_mensaje("¡LABERINTO COMPLETADO!", COLOR_OK)
		completado.emit()


func _poner_mensaje(texto: String, color: Color) -> void:
	_lbl_mensaje.text = texto
	_lbl_mensaje.add_theme_color_override("font_color", color)


func _actualizar_pasos() -> void:
	_lbl_pasos.text = "Pasos: %d" % _pasos


func _input(event: InputEvent) -> void:
	if not abierto:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				cerrar()
			KEY_UP, KEY_W:
				_mover(N)
			KEY_RIGHT, KEY_D:
				_mover(E)
			KEY_DOWN, KEY_S:
				_mover(S)
			KEY_LEFT, KEY_A:
				_mover(W)
		get_viewport().set_input_as_handled()


## Clic en una casilla vecina al cubo
func _on_tablero_gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var c := Vector2i(int(event.position.x / _lado), int(event.position.y / _lado))
	var d: Vector2i = c - _cubo
	if d == Vector2i(0, -1):
		_mover(N)
	elif d == Vector2i(1, 0):
		_mover(E)
	elif d == Vector2i(0, 1):
		_mover(S)
	elif d == Vector2i(-1, 0):
		_mover(W)


# ---------------------------------------------------------------- dibujo

func _dibujar_tablero() -> void:
	if _pasillos.is_empty():
		return
	var tam := Vector2(columnas * _lado, filas * _lado)
	_tablero.draw_rect(Rect2(Vector2.ZERO, tam), Color(0.03, 0.05, 0.11))

	# Casillas por las que ya paso el cubo (rastro)
	for y in filas:
		for x in columnas:
			if _visitadas[y * columnas + x]:
				_tablero.draw_rect(Rect2(Vector2(x, y) * _lado, Vector2(_lado, _lado)), Color(0.1, 0.2, 0.32))

	# Punto A y punto B
	_dibujar_punto(Vector2i.ZERO, Color(0.2, 0.7, 0.35), "A")
	_dibujar_punto(_meta, Color(0.9, 0.7, 0.15), "B")

	# Muros
	for y in filas:
		for x in columnas:
			var p := Vector2(x, y) * _lado
			var bits: int = _pasillos[y * columnas + x]
			if (bits & N) == 0:
				_tablero.draw_line(p, p + Vector2(_lado, 0), COLOR_MURO, 4.0)
			if (bits & W) == 0:
				_tablero.draw_line(p, p + Vector2(0, _lado), COLOR_MURO, 4.0)
			if x == columnas - 1:
				_tablero.draw_line(p + Vector2(_lado, 0), p + Vector2(_lado, _lado), COLOR_MURO, 4.0)
			if y == filas - 1:
				_tablero.draw_line(p + Vector2(0, _lado), p + Vector2(_lado, _lado), COLOR_MURO, 4.0)

	# Cubo
	var margen: float = _lado * 0.2
	var rc := Rect2(Vector2(_cubo) * _lado + Vector2(margen, margen), Vector2(_lado - margen * 2.0, _lado - margen * 2.0))
	_tablero.draw_rect(rc, COLOR_CUBO)
	_tablero.draw_rect(rc, Color.WHITE, false, 2.0)


func _dibujar_punto(c: Vector2i, color: Color, letra: String) -> void:
	var r := Rect2(Vector2(c) * _lado + Vector2(3, 3), Vector2(_lado - 6, _lado - 6))
	_tablero.draw_rect(r, Color(color, 0.55))
	var fuente: Font = ThemeDB.fallback_font
	var tam_fuente: int = int(_lado * 0.5)
	var pos := Vector2(c) * _lado + Vector2(0, _lado * 0.5 + tam_fuente * 0.35)
	_tablero.draw_string(fuente, pos, letra, HORIZONTAL_ALIGNMENT_CENTER, _lado, tam_fuente, Color(1, 1, 1, 0.9))


# ---------------------------------------------------------------- interfaz

func _construir_ui() -> void:
	var raiz := Control.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_STOP # los clics no pasan al juego
	add_child(raiz)

	var oscuro := ColorRect.new()
	oscuro.color = Color(0, 0, 0, 0.72)
	oscuro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	oscuro.mouse_filter = Control.MOUSE_FILTER_STOP
	raiz.add_child(oscuro)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(centro)

	var panel := PanelContainer.new()
	_estilo_panel = StyleBoxFlat.new()
	_estilo_panel.bg_color = Color(0.04, 0.05, 0.12, 0.98)
	_estilo_panel.border_color = Color.BLACK
	_estilo_panel.set_border_width_all(2)
	_estilo_panel.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", _estilo_panel)
	centro.add_child(panel)

	var margen := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 14)
	panel.add_child(margen)

	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 8)
	margen.add_child(caja)

	caja.add_child(_label("LABERINTO", 24, Color.WHITE))

	_tablero = Control.new()
	_tablero.custom_minimum_size = Vector2(columnas * _lado, filas * _lado)
	_tablero.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tablero.mouse_filter = Control.MOUSE_FILTER_STOP
	_tablero.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_tablero.draw.connect(_dibujar_tablero)
	_tablero.gui_input.connect(_on_tablero_gui_input)
	caja.add_child(_tablero)

	_lbl_mensaje = _label("", 17, COLOR_AVISO)
	_lbl_mensaje.custom_minimum_size = Vector2(0, 26)
	caja.add_child(_lbl_mensaje)

	_lbl_pasos = _label("", 14, Color(0.7, 0.8, 0.95))
	caja.add_child(_lbl_pasos)

	var botones := HBoxContainer.new()
	botones.alignment = BoxContainer.ALIGNMENT_CENTER
	botones.add_theme_constant_override("separation", 12)
	caja.add_child(botones)
	botones.add_child(_boton("REINICIAR", _reiniciar))
	botones.add_child(_boton("CERRAR", cerrar))


func _boton(texto: String, accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(130, 36)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(accion)
	return b


func _label(texto: String, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	return l
