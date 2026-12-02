extends CanvasLayer
## MINIJUEGO: ESCANEO RAPIDO / MEMORIA ESPACIAL (Grid Memory)
## Se construye por codigo. Lo abre nivel1/laboratorio_minijuegos.gd al presionar E frente a
## Minijuegos/MinijuegoGrid.
##
## - Se muestra una cuadricula (4x4 o 5x5) con algunas casillas iluminadas durante 2-3 segundos.
## - Despues se apagan todas y el jugador debe hacer clic en las casillas que estaban iluminadas.
## - Tres rondas, cada vez mas dificiles (mas casillas, menos tiempo, cuadricula mas grande).
## - Una casilla equivocada pierde la ronda: se muestran las que faltaban y se repite con un patron NUEVO.
## - Al terminar la ultima ronda emite "completado".
## - Al cerrar el panel (ESC o CERRAR) el juego se reinicia desde la ronda 1.
##
## PARA AJUSTAR LA DIFICULTAD: Inspector del nodo raiz del nivel 1, grupo "Escaneo rapido (memoria espacial)".

signal completado
signal cerrado

const COLOR_OK := Color(0.302, 1.0, 0.502, 1.0)
const COLOR_ERROR := Color(1.0, 0.302, 0.302, 1.0)
const COLOR_AVISO := Color(1.0, 1.0, 1.0, 1.0)
const COLOR_LUZ := Color(1.0, 0.85, 0.2, 1.0)
const COLOR_BORDE := Color(0.25, 0.35, 0.55, 1.0)
## Pixeles entre casillas
const SEPARACION: int = 6

## Tamaño (casillas por lado) de la cuadricula de cada ronda (el numero de rondas = el largo de esta lista)
var tamanos: Array[int] = [4, 4, 5]
## Cuantas casillas se iluminan en cada ronda
var cantidades: Array[int] = [4, 6, 8]
## Segundos que se ven las casillas iluminadas en cada ronda
var tiempos_vista: Array[float] = [3.0, 2.5, 2.5]

var abierto: bool = false

enum Fase { BLOQUEADO, MOSTRANDO, ENTRADA }
enum Estado { APAGADA, LUZ, CORRECTA, ERROR, FALTABA }

var _fase: Fase = Fase.BLOQUEADO
var _ronda: int = 0
var _patron: Array[int] = []
var _aciertos: Array[int] = []
var _gen: int = 0 # sirve para cancelar esperas pendientes al cerrar/reiniciar
var _tiempo_restante: float = 0.0

var _estilo_panel: StyleBoxFlat
var _rejilla: GridContainer
var _celdas: Array[Button] = []
var _lbl_ronda: Label
var _lbl_mensaje: Label
var _lbl_cuenta: Label
var _barra: ProgressBar
var _lbl_progreso: Label


func _ready() -> void:
	layer = 50
	visible = false
	_construir_ui()


func _process(delta: float) -> void:
	if abierto and _fase == Fase.MOSTRANDO:
		_tiempo_restante = maxf(0.0, _tiempo_restante - delta)
		_lbl_cuenta.text = "Memoriza…  %.1f s" % _tiempo_restante
	elif _lbl_cuenta.text != "":
		_lbl_cuenta.text = ""


func abrir() -> void:
	_gen += 1
	_ronda = 0
	visible = true
	abierto = true
	Sfx.reproducir(&"panel")
	_iniciar_ronda()


func cerrar() -> void:
	if not abierto:
		return
	_gen += 1 # cancela esperas pendientes
	abierto = false
	visible = false
	_fase = Fase.BLOQUEADO
	cerrado.emit()


# ---------------------------------------------------------------- logica

func _total_rondas() -> int:
	return mini(tamanos.size(), mini(cantidades.size(), tiempos_vista.size()))


func _iniciar_ronda() -> void:
	var gen: int = _gen
	_fase = Fase.BLOQUEADO
	_aciertos.clear()
	var n: int = tamanos[_ronda]
	_construir_rejilla(n)
	_patron = _generar_patron(n * n, mini(cantidades[_ronda], n * n - 1))
	_actualizar_indicadores()
	_poner_mensaje("Prepárate…", COLOR_AVISO)

	await get_tree().create_timer(0.9).timeout
	if gen != _gen:
		return

	# Se muestran las casillas
	_fase = Fase.MOSTRANDO
	_tiempo_restante = tiempos_vista[_ronda]
	_poner_mensaje("¡Memoriza las casillas iluminadas!", COLOR_LUZ)
	for i in _patron:
		_pintar(i, Estado.LUZ)
	await get_tree().create_timer(tiempos_vista[_ronda]).timeout
	if gen != _gen:
		return

	# Se ocultan y empieza el turno del jugador
	for i in _patron:
		_pintar(i, Estado.APAGADA)
	_fase = Fase.ENTRADA
	_poner_mensaje("Tu turno: haz clic donde estaban (%d casillas)" % _patron.size(), COLOR_AVISO)


func _generar_patron(total: int, cuantas: int) -> Array[int]:
	var todas: Array[int] = []
	for i in total:
		todas.append(i)
	todas.shuffle()
	var res: Array[int] = []
	for i in cuantas:
		res.append(todas[i])
	return res


func _pulsar(indice: int) -> void:
	if _fase != Fase.ENTRADA or indice in _aciertos:
		return
	Sfx.reproducir(&"click_panel")
	if indice in _patron:
		_aciertos.append(indice)
		_pintar(indice, Estado.CORRECTA)
		_actualizar_indicadores()
		if _aciertos.size() >= _patron.size():
			_acertar_ronda()
	else:
		_fallar_ronda(indice)


func _acertar_ronda() -> void:
	_fase = Fase.BLOQUEADO
	var gen: int = _gen
	_ronda += 1
	_actualizar_indicadores()
	if _ronda >= _total_rondas():
		_poner_mensaje("¡ESCANEO COMPLETADO!", COLOR_OK)
		completado.emit()
		return
	_poner_mensaje("¡CORRECTO! Siguiente ronda…", COLOR_OK)
	await get_tree().create_timer(1.4).timeout
	if gen != _gen:
		return
	_iniciar_ronda()


func _fallar_ronda(indice: int) -> void:
	_fase = Fase.BLOQUEADO
	var gen: int = _gen
	_pintar(indice, Estado.ERROR)
	for i in _patron:
		if not (i in _aciertos):
			_pintar(i, Estado.FALTABA) # revela las casillas que faltaban
	Sfx.reproducir(&"error")
	_poner_mensaje("¡ERROR! Esa casilla no estaba iluminada. Nuevo patrón…", COLOR_ERROR)
	create_tween().tween_property(_estilo_panel, "border_color", Color.BLACK, 0.7).from(COLOR_ERROR)
	await get_tree().create_timer(2.0).timeout
	if gen != _gen:
		return
	_iniciar_ronda()


func _actualizar_indicadores() -> void:
	var total: int = _total_rondas()
	var n: int = tamanos[mini(_ronda, total - 1)]
	_lbl_ronda.text = "RONDA %d / %d   (%dx%d)" % [mini(_ronda + 1, total), total, n, n]
	_barra.max_value = total
	_barra.value = _ronda
	_lbl_progreso.text = "PROGRESO: %d / %d rondas   |   Casillas: %d / %d" % [
		_ronda, total, _aciertos.size(), _patron.size()]


func _poner_mensaje(texto: String, color: Color) -> void:
	_lbl_mensaje.text = texto
	_lbl_mensaje.add_theme_color_override("font_color", color)


func _input(event: InputEvent) -> void:
	if not abierto:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			cerrar()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- casillas

func _construir_rejilla(n: int) -> void:
	for c in _celdas:
		c.queue_free()
	_celdas.clear()
	_rejilla.columns = n
	# El tamaño de las casillas depende del alto de la pantalla para que el panel completo quepa
	var alto: float = get_viewport().get_visible_rect().size.y
	var area: float = minf(alto * 0.44, 290.0)
	var lado: float = floorf((area - SEPARACION * (n - 1)) / n)
	for i in n * n:
		var b := Button.new()
		b.custom_minimum_size = Vector2(lado, lado)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(_pulsar.bind(i))
		_rejilla.add_child(b)
		_celdas.append(b)
		_pintar(i, Estado.APAGADA)


func _pintar(indice: int, estado: Estado) -> void:
	if indice < 0 or indice >= _celdas.size():
		return
	var b: Button = _celdas[indice]
	var normal: StyleBoxFlat = _estilo_celda(estado, false)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("pressed", normal)
	b.add_theme_stylebox_override("disabled", normal)
	b.add_theme_stylebox_override("hover", _estilo_celda(estado, true))


func _estilo_celda(estado: Estado, hover: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(10)
	s.set_border_width_all(3)
	match estado:
		Estado.APAGADA:
			s.bg_color = Color(0.12, 0.16, 0.28)
			s.border_color = COLOR_BORDE
			if hover:
				s.bg_color = Color(0.2, 0.26, 0.42)
		Estado.LUZ:
			s.bg_color = COLOR_LUZ
			s.border_color = Color.WHITE
			s.shadow_color = Color(COLOR_LUZ, 0.8)
			s.shadow_size = 22
		Estado.CORRECTA:
			s.bg_color = COLOR_OK.darkened(0.15)
			s.border_color = Color.WHITE
			s.shadow_color = Color(COLOR_OK, 0.6)
			s.shadow_size = 14
		Estado.ERROR:
			s.bg_color = COLOR_ERROR.darkened(0.1)
			s.border_color = Color.WHITE
			s.shadow_color = Color(COLOR_ERROR, 0.7)
			s.shadow_size = 18
		Estado.FALTABA:
			s.bg_color = COLOR_LUZ.darkened(0.55)
			s.border_color = COLOR_LUZ
	return s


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
	caja.custom_minimum_size = Vector2(400, 0)
	caja.add_theme_constant_override("separation", 6)
	margen.add_child(caja)

	caja.add_child(_label("ESCANEO RÁPIDO", 24, Color.WHITE))

	_lbl_ronda = _label("", 17, Color.WHITE)
	caja.add_child(_lbl_ronda)

	_lbl_cuenta = _label("", 16, COLOR_LUZ)
	_lbl_cuenta.custom_minimum_size = Vector2(0, 22)
	caja.add_child(_lbl_cuenta)

	_rejilla = GridContainer.new()
	_rejilla.columns = 4
	_rejilla.add_theme_constant_override("h_separation", SEPARACION)
	_rejilla.add_theme_constant_override("v_separation", SEPARACION)
	_rejilla.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caja.add_child(_rejilla)

	_lbl_mensaje = _label("", 17, COLOR_AVISO)
	_lbl_mensaje.custom_minimum_size = Vector2(0, 26)
	_lbl_mensaje.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(_lbl_mensaje)

	_lbl_progreso = _label("", 14, Color(0.7, 0.8, 0.95))
	caja.add_child(_lbl_progreso)
	_barra = ProgressBar.new()
	_barra.show_percentage = false
	_barra.custom_minimum_size = Vector2(0, 10)
	_barra.add_theme_stylebox_override("background", _estilo(Color(0.02, 0.04, 0.1), COLOR_BORDE, 1, 2))
	_barra.add_theme_stylebox_override("fill", _estilo(COLOR_LUZ, COLOR_LUZ, 0, 2))
	caja.add_child(_barra)

	var cerrar_btn := Button.new()
	cerrar_btn.text = "CERRAR"
	cerrar_btn.custom_minimum_size = Vector2(130, 36)
	cerrar_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cerrar_btn.focus_mode = Control.FOCUS_NONE
	cerrar_btn.add_theme_font_size_override("font_size", 17)
	cerrar_btn.pressed.connect(cerrar)
	caja.add_child(cerrar_btn)


func _label(texto: String, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	return l


func _estilo(fondo: Color, borde: Color, grosor: int, radio: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = borde
	s.set_border_width_all(grosor)
	s.set_corner_radius_all(radio)
	return s
