extends CanvasLayer
## VENTANA EMERGENTE CON IMAGEN (reutilizable). Se construye por codigo.
##
## Uso:
##   var v := preload("res://ventana_imagen.gd").new()
##   v.titulo = "Titulo"; v.imagen = mi_textura; v.texto = "Texto opcional"
##   add_child(v)
##   v.cerrada.connect(...)
##   v.abrir()
##
## Se cierra con el boton, con E o con ESC. Mientras esta abierta bloquea los clics hacia el juego.

signal cerrada

const Estilo = preload("res://menu/estilo_menu.gd")

var titulo: String = "Información"
## Imagen que se muestra (si es null sale un aviso en su lugar)
var imagen: Texture2D
## Texto opcional debajo de la imagen
var texto: String = ""
## Tamaño maximo con el que se muestra la imagen
var tamano_imagen: Vector2 = Vector2(720, 405)

var abierto: bool = false

var _raiz: Control
var _boton_cerrar: Button


func _ready() -> void:
	layer = 50
	visible = false
	_construir_ui()


func abrir() -> void:
	if abierto:
		return
	abierto = true
	visible = true
	_boton_cerrar.grab_focus()


func cerrar() -> void:
	if not abierto:
		return
	abierto = false
	visible = false
	cerrada.emit()


func _input(event: InputEvent) -> void:
	if not abierto:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_E:
			cerrar()
		get_viewport().set_input_as_handled()


func _construir_ui() -> void:
	_raiz = Control.new()
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_STOP # los clics no pasan al juego
	add_child(_raiz)

	var oscuro := ColorRect.new()
	oscuro.color = Color(0, 0, 0, 0.6)
	oscuro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	oscuro.mouse_filter = Control.MOUSE_FILTER_STOP
	_raiz.add_child(oscuro)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(centro)

	var marco := PanelContainer.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.08, 0.09, 0.16, 0.96)
	estilo.border_color = Estilo.COLOR_BORDE
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(10)
	estilo.set_content_margin_all(24)
	marco.add_theme_stylebox_override("panel", estilo)
	centro.add_child(marco)

	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 14)
	marco.add_child(caja)

	var lbl_titulo := Label.new()
	lbl_titulo.text = titulo
	lbl_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_titulo.add_theme_font_size_override("font_size", 34)
	caja.add_child(lbl_titulo)

	var vista := TextureRect.new()
	vista.custom_minimum_size = tamano_imagen
	vista.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vista.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vista.texture = imagen
	caja.add_child(vista)

	if imagen == null:
		var vacio := Label.new()
		vacio.text = "(Aquí va tu imagen: arrástrala a «Imagen Ventana» en el Inspector)"
		vacio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vacio.add_theme_font_size_override("font_size", 22)
		vacio.modulate = Color(1, 1, 1, 0.6)
		vista.add_child(vacio)

	if texto != "":
		var lbl_texto := Label.new()
		lbl_texto.text = texto
		lbl_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl_texto.custom_minimum_size = Vector2(tamano_imagen.x, 0)
		lbl_texto.add_theme_font_size_override("font_size", 22)
		caja.add_child(lbl_texto)

	_boton_cerrar = Estilo.crear_boton("Cerrar  [E]")
	_boton_cerrar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_boton_cerrar.pressed.connect(cerrar)
	caja.add_child(_boton_cerrar)
