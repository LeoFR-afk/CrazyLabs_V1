extends CanvasLayer
## PANEL DE SEGURIDAD (final del nivel 1): 4 interruptores que hay que adivinar.
## Se construye por codigo. Lo abre nivel1/laboratorio_minijuegos.gd al presionar E frente a
## Minijuegos/PanelFinal, y SOLO si ya se completaron todos los minijuegos.
##
## - Hay 4 interruptores. Cada uno debe quedar ENCENDIDO o APAGADO segun el patron secreto.
## - CONFIRMAR revisa la combinacion: si es correcta -> "ACCESO CONCEDIDO" (emite acceso_concedido).
##   Si no, dice cuantos interruptores estan en la posicion correcta (para ir deduciendo cual cambiar).
## - Teclado: 1-4 cambian los interruptores, Enter confirma, ESC cierra.
## - Manos: mostrar 1-4 dedos cambia el interruptor correspondiente (autoload ManosInput).
## - Al cerrar el panel se reinicia (todos apagados).
##
## EL PATRON SECRETO se cambia en el Inspector del nodo raiz del nivel 1 (grupo "Panel de seguridad").

signal acceso_concedido
signal cerrado

const CANTIDAD: int = 4
const COLOR_OK := Color(0.3, 1.0, 0.5)
const COLOR_ERROR := Color(1.0, 0.3, 0.3)
const COLOR_AVISO := Color(1.0, 0.85, 0.3)

## Patron correcto: true = encendido, false = apagado (los pone el nivel)
var patron: Array[bool] = [true, false, false, true]

var abierto: bool = false

var _estado: Array[bool] = []
var _bloqueado: bool = false
var _intentos: int = 0
var _gen: int = 0 # sirve para cancelar esperas pendientes al cerrar

var _estilo_panel: StyleBoxFlat
var _botones: Array[Button] = []
var _lbl_mensaje: Label
var _lbl_intentos: Label


func _ready() -> void:
	layer = 50
	visible = false
	_construir_ui()
	ManosInput.digito_recibido.connect(_on_digito_manos)


func abrir() -> void:
	_gen += 1
	_estado.clear()
	for i in CANTIDAD:
		_estado.append(false)
	_bloqueado = false
	_intentos = 0
	_poner_mensaje("Activa los interruptores correctos", Color.WHITE)
	_actualizar_pantalla()
	visible = true
	abierto = true
	Sfx.reproducir(&"panel")


func cerrar() -> void:
	if not abierto:
		return
	_gen += 1 # cancela esperas pendientes
	abierto = false
	visible = false
	cerrado.emit()


# ---------------------------------------------------------------- logica

func _alternar(indice: int) -> void:
	if _bloqueado or indice < 0 or indice >= CANTIDAD:
		return
	Sfx.reproducir(&"click_panel")
	_estado[indice] = not _estado[indice]
	_actualizar_pantalla()


func _on_digito_manos(digito: int) -> void:
	if abierto and digito >= 1 and digito <= CANTIDAD:
		_alternar(digito - 1)


func _correctos() -> int:
	var n: int = 0
	for i in CANTIDAD:
		if i < patron.size() and _estado[i] == patron[i]:
			n += 1
	return n


func _confirmar() -> void:
	if _bloqueado:
		return
	_bloqueado = true
	_intentos += 1
	var gen: int = _gen
	var buenos: int = _correctos()
	if buenos == CANTIDAD:
		_poner_mensaje("ACCESO CONCEDIDO", COLOR_OK)
		_actualizar_pantalla()
		create_tween().tween_property(_estilo_panel, "border_color", Color.BLACK, 1.2).from(COLOR_OK)
		acceso_concedido.emit()
		await get_tree().create_timer(1.6).timeout
		if gen != _gen:
			return
		cerrar()
	else:
		Sfx.reproducir(&"error")
		_poner_mensaje("ACCESO DENEGADO: %d de %d interruptores correctos" % [buenos, CANTIDAD], COLOR_ERROR)
		create_tween().tween_property(_estilo_panel, "border_color", Color.BLACK, 0.9).from(COLOR_ERROR)
		_actualizar_pantalla()
		await get_tree().create_timer(1.4).timeout
		if gen != _gen:
			return
		_bloqueado = false
		_poner_mensaje("Cambia algún interruptor e inténtalo de nuevo", COLOR_AVISO)
		_actualizar_pantalla()


func _poner_mensaje(texto: String, color: Color) -> void:
	_lbl_mensaje.text = texto
	_lbl_mensaje.add_theme_color_override("font_color", color)


func _actualizar_pantalla() -> void:
	for i in CANTIDAD:
		var encendido: bool = _estado[i] if i < _estado.size() else false
		var b: Button = _botones[i]
		b.text = "%d\n%s" % [i + 1, "ENCENDIDO" if encendido else "APAGADO"]
		var normal: StyleBoxFlat = _estilo_boton(encendido, false)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("pressed", normal)
		b.add_theme_stylebox_override("disabled", normal)
		b.add_theme_stylebox_override("hover", _estilo_boton(encendido, true))
	_lbl_intentos.text = "Intentos: %d" % _intentos


func _input(event: InputEvent) -> void:
	if not abierto:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				cerrar()
			KEY_1, KEY_KP_1:
				_alternar(0)
			KEY_2, KEY_KP_2:
				_alternar(1)
			KEY_3, KEY_KP_3:
				_alternar(2)
			KEY_4, KEY_KP_4:
				_alternar(3)
			KEY_ENTER, KEY_KP_ENTER:
				_confirmar()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- interfaz

func _estilo_boton(encendido: bool, hover: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(12)
	s.set_border_width_all(4)
	if encendido:
		s.bg_color = COLOR_OK.darkened(0.25)
		s.border_color = Color.WHITE
		s.shadow_color = Color(COLOR_OK, 0.7)
		s.shadow_size = 18
	else:
		s.bg_color = Color(0.12, 0.15, 0.25)
		s.border_color = Color(0.3, 0.35, 0.5)
	if hover:
		s.bg_color = s.bg_color.lightened(0.12)
	return s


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
	_estilo_panel.bg_color = Color(0.04, 0.07, 0.16, 0.98)
	_estilo_panel.border_color = Color.BLACK
	_estilo_panel.set_border_width_all(2)
	_estilo_panel.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", _estilo_panel)
	centro.add_child(panel)

	var margen := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + lado, 20)
	panel.add_child(margen)

	var caja := VBoxContainer.new()
	caja.custom_minimum_size = Vector2(500, 0)
	caja.add_theme_constant_override("separation", 12)
	margen.add_child(caja)

	caja.add_child(_label("PANEL DE SEGURIDAD", 26, Color.WHITE))
	caja.add_child(_label("Deja encendidos solo los interruptores correctos", 16, Color(0.7, 0.8, 0.95)))

	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 14)
	caja.add_child(fila)
	for i in CANTIDAD:
		var b := Button.new()
		b.custom_minimum_size = Vector2(100, 130)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.pressed.connect(_alternar.bind(i))
		fila.add_child(b)
		_botones.append(b)

	_lbl_mensaje = _label("", 18, Color.WHITE)
	_lbl_mensaje.custom_minimum_size = Vector2(0, 28)
	caja.add_child(_lbl_mensaje)

	_lbl_intentos = _label("", 15, Color(0.7, 0.8, 0.95))
	caja.add_child(_lbl_intentos)

	var botones := HBoxContainer.new()
	botones.alignment = BoxContainer.ALIGNMENT_CENTER
	botones.add_theme_constant_override("separation", 14)
	caja.add_child(botones)
	botones.add_child(_boton("CONFIRMAR", _confirmar))
	botones.add_child(_boton("CERRAR", cerrar))

	_estado.clear()
	for i in CANTIDAD:
		_estado.append(false)
	_actualizar_pantalla()


func _boton(texto: String, accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(150, 40)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(accion)
	return b


func _label(texto: String, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	return l
