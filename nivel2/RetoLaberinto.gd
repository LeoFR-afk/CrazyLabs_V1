extends Control

signal completado
signal atrapado

const MAPA := [
	"###############",
	"#..o#.......p.#",
	"#.#.#.###.###.#",
	"#.#...#...#...#",
	"#.#####.#.#.#.#",
	"#...o...#...#.#",
	"###.#######.#.#",
	"#m....o.......#",
	"###############",
]
const COLORES := [Color("#fb657a"), Color("#56c8ff"), Color("#ffd66b"), Color("#81e6a1")]
const NOMBRES := ["ROJO", "AZUL", "AMARILLO", "VERDE"]

const TIEMPO_PASO := 0.12

var animaciones_alien: SpriteFrames
var _jugador: Vector2i
var _monstruo: Vector2i
var _entrada: Vector2i
var _orbes: Array[Vector2i] = []
var _rastro: Array[Vector2i] = []
var _orden := [0, 1, 2, 3]
var _orden_izquierda := [0, 1, 2, 3]
var _conectados: Array[int] = []
var _orbe_activo := Vector2i(-1, -1)
var _arrastre := -1
var _cursor := Vector2.ZERO
var _avance := 0.0
var _desde: Vector2i
var _moviendo := false
var _mira_izquierda := false
var _tiempo_carrera := 0.0
var _persecucion := 0.0


func _ready() -> void:
	Sfx.reproducir(&"panel") # sonido de abrir el panel
	_orden_izquierda.shuffle()
	_orden = _orden_izquierda.duplicate()
	_orden.push_back(_orden.pop_front())
	for y in range(MAPA.size()):
		for x in range(MAPA[y].length()):
			var celda := Vector2i(x, y)
			match MAPA[y][x]:
				"p":
					_jugador = celda
					_entrada = celda
					_desde = celda
				"m": _monstruo = celda
				"o": _orbes.append(celda)


func _process(delta: float) -> void:
	if _orbe_activo.x >= 0:
		return
	if _moviendo:
		_tiempo_carrera += delta
		queue_redraw()
	_avance -= delta
	if _avance <= 0:
		_moviendo = false
	var direccion := Vector2i.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		direccion = Vector2i.LEFT
	elif Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		direccion = Vector2i.RIGHT
	elif Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		direccion = Vector2i.UP
	elif Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		direccion = Vector2i.DOWN
	if _avance <= 0 and direccion != Vector2i.ZERO:
		_avance = TIEMPO_PASO
		var siguiente := _jugador + direccion
		if MAPA[siguiente.y][siguiente.x] != "#":
			_moviendo = true
			_desde = _jugador
			if direccion.x != 0:
				_mira_izquierda = direccion.x < 0
			_rastro.append(_jugador)
			_jugador = siguiente
			if _orbes.has(_jugador):
				_moviendo = false
				_abrir_cables()
			queue_redraw()
	if _orbe_activo.x >= 0:
		return
	_persecucion += delta
	if _persecucion >= 0.38:
		_persecucion = 0.0
		if not _rastro.is_empty():
			_seguir_rastro(_rastro[0])
		queue_redraw()
	if _jugador == _monstruo:
		set_process(false)
		atrapado.emit()


func _seguir_rastro(destino: Vector2i) -> void:
	var pendientes: Array[Vector2i] = [_monstruo]
	var anterior := {_monstruo: _monstruo}
	var indice := 0
	while indice < pendientes.size() and not anterior.has(destino):
		var actual := pendientes[indice]
		indice += 1
		for direccion in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var siguiente: Vector2i = actual + direccion
			if MAPA[siguiente.y][siguiente.x] != "#" and not anterior.has(siguiente):
				anterior[siguiente] = actual
				pendientes.append(siguiente)
	if not anterior.has(destino):
		return
	var paso := destino
	while anterior[paso] != _monstruo:
		paso = anterior[paso]
	_monstruo = paso
	if _monstruo == destino:
		_rastro.pop_front()


func _abrir_cables() -> void:
	Sfx.reproducir(&"click_panel") # recoge un orbe
	_orbe_activo = _jugador
	_conectados.clear()
	if _orbes.size() < 3:
		_orden_izquierda.push_back(_orden_izquierda.pop_front())
		_orden.push_back(_orden.pop_front())


func _manejar_raton(event: InputEvent) -> void:
	if _orbe_activo.x < 0:
		return
	if event is InputEventMouseMotion and _arrastre >= 0:
		_cursor = event.position
		queue_redraw()
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		for color in range(COLORES.size()):
			if not _conectados.has(color) and _terminal(false, _orden_izquierda.find(color)).has_point(event.position):
				_arrastre = color
				_cursor = event.position
				break
	elif _arrastre >= 0:
		var color := _arrastre
		_arrastre = -1
		if _terminal(true, _orden.find(color)).has_point(event.position):
			_conectados.append(color)
			Sfx.reproducir(&"click_panel") # cable conectado
			if _conectados.size() == COLORES.size():
				Sfx.reproducir(&"reparar") # circuito completo
				_orbes.erase(_orbe_activo)
				_orbe_activo = Vector2i(-1, -1)
	queue_redraw()
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_manejar_raton(event)
		return
	if _orbe_activo.x >= 0 or not _orbes.is_empty() or _jugador != _entrada:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		get_viewport().set_input_as_handled()
		Sfx.reproducir(&"panel")
		completado.emit()


func _terminal(derecha: bool, fila: int) -> Rect2:
	var centro := size / 2.0
	return Rect2(centro + Vector2(118 if derecha else -248, -86 + fila * 54), Vector2(130, 34))


func _texto(texto: String, y: float, fuente: int) -> void:
	var font := ThemeDB.fallback_font
	var ancho := font.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, fuente).x
	draw_string(font, Vector2((size.x - ancho) / 2.0, y), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, fuente)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0a121e"))
	var lado := floorf(minf((size.x - 40.0) / 15.0, (size.y - 126.0) / 9.0))
	var origen := (size - Vector2(15, 9) * lado) / 2.0
	_texto("Conductos del laboratorio   •   %d/3 orbes" % (3 - _orbes.size()), origen.y - 16, 23)
	for y in range(MAPA.size()):
		for x in range(MAPA[y].length()):
			var area := Rect2(origen + Vector2(x, y) * lado, Vector2.ONE * lado)
			var muro: bool = MAPA[y][x] == "#"
			draw_rect(area.grow(-1), Color("152130ff") if muro else Color("09131fff"))
	for orbe in _orbes:
		var centro := origen + (Vector2(orbe) + Vector2.ONE * 0.5) * lado
		draw_circle(centro, lado * 0.25, Color("05383dff"))
	var punto := origen + (Vector2(_monstruo) + Vector2.ONE * 0.5) * lado
	draw_circle(punto, lado * 0.37, Color("000000ff"))
	draw_circle(punto + Vector2(-1, -0.1) * lado * 0.14, lado * 0.07, Color.WHITE)
	draw_circle(punto + Vector2(1, -0.1) * lado * 0.14, lado * 0.07, Color.WHITE)
	var celda_alien := Vector2(_jugador)
	if _moviendo:
		celda_alien = Vector2(_desde).lerp(celda_alien, clampf(1.0 - _avance / TIEMPO_PASO, 0.0, 1.0))
	var alien := origen + celda_alien * lado
	if animaciones_alien:
		var animacion: StringName = &"RUN" if _moviendo else &"idle"
		var cuadros := animaciones_alien.get_frame_count(animacion)
		var cuadro := int(_tiempo_carrera * 14.0) % cuadros if _moviendo else 0
		var textura := animaciones_alien.get_frame_texture(animacion, cuadro)
		var destino := Rect2(alien, Vector2.ONE * lado)
		if _mira_izquierda:
			draw_set_transform(alien + Vector2(lado, 0), 0.0, Vector2(-1, 1))
			destino.position = Vector2.ZERO
		draw_texture_rect(textura, destino, false)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_circle(alien + Vector2.ONE * lado * 0.5, lado * 0.3, Color("#99ee57"))
	if _orbes.is_empty():
		draw_rect(Rect2(origen + Vector2(_entrada) * lado, Vector2.ONE * lado), Color("#81e6a1"), false, 3.0)
	_texto("Vuelve a la entrada y pulsa E" if _orbes.is_empty() else "WASD o flechas · Recoge los orbes", origen.y + 9 * lado + 32, 21)
	if _orbe_activo.x < 0:
		return
	_dibujar_cables()


func _dibujar_cables() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.08, 0.82))
	var panel := Rect2(size / 2.0 - Vector2(280, 184), Vector2(560, 368))
	draw_rect(panel, Color("#19293b"))
	draw_rect(panel, Color("#54718c"), false, 2.0)
	_texto("Circuito %d de 3" % (4 - _orbes.size()), panel.position.y + 39, 28)
	_texto("Arrastra cada cable al mismo color", panel.position.y + 73, 20)
	for color in _conectados:
		draw_line(_terminal(false, _orden_izquierda.find(color)).get_center(), _terminal(true, _orden.find(color)).get_center(), COLORES[color], 6.0, true)
	if _arrastre >= 0:
		draw_line(_terminal(false, _orden_izquierda.find(_arrastre)).get_center(), _cursor, COLORES[_arrastre], 6.0, true)
	for fila in range(COLORES.size()):
		for derecha in [false, true]:
			var color: int = _orden[fila] if derecha else _orden_izquierda[fila]
			var terminal := _terminal(derecha, fila)
			draw_rect(terminal, COLORES[color])
			draw_string(ThemeDB.fallback_font, terminal.position + Vector2(12, 23), NOMBRES[color], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#101b28"))
