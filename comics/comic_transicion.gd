extends Control
## MINI COMIC DE TRANSICION (4 vinetas que se revelan poco a poco).
##
## Se usa entre escenas: el nivel que se acaba llama a
##     ComicTransicion.ir(get_tree(), textura_del_comic, "res://escena/siguiente.tscn")
## y esta escena muestra el comic y despues carga la escena siguiente.
## (nivel_base.gd y el tutorial ya lo hacen solos si les pones un comic en el Inspector.)
##
## El comic se parte en 4 cuadrantes (arriba-izq, arriba-der, abajo-izq, abajo-der), asi que
## funciona con cualquier imagen de 2x2 vinetas.
##
## Controles:  clic / Espacio / Enter -> adelanta a la siguiente vineta (o continua si ya salieron todas)
##             ESC                    -> salta el comic completo

const Estilo = preload("res://menu/estilo_menu.gd")
const ESCENA := "res://comics/ComicTransicion.tscn"

# --- Datos que recibe de quien lo llama (static: sobreviven al cambio de escena) ---
static var _textura: Texture2D
static var _destino: String = ""
static var _segundos_por_vineta: float = 2.4

## Cambia a la escena del comic. Cuando termina carga "destino".
static func ir(arbol: SceneTree, textura: Texture2D, destino: String, segundos_por_vineta: float = 2.4) -> void:
	_textura = textura
	_destino = destino
	_segundos_por_vineta = segundos_por_vineta
	arbol.change_scene_to_file(ESCENA)


const FADE_VINETA := 0.7      # lo que tarda en aparecer cada vineta
const FADE_ENTRADA := 0.6
const FADE_SALIDA := 0.7

var _vinetas: Array[TextureRect] = []
var _reveladas := 0
var _tween_actual: Tween
var _temporizador: Timer
var _aviso: Label
var _fundido: ColorRect
var _saliendo := false
var _todas_listas := false


func _ready() -> void:
	get_tree().paused = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_construir_ui()
	if _textura == null:
		push_warning("ComicTransicion: no hay textura de comic; se salta a la escena siguiente.")
		_continuar()
		return
	create_tween().tween_property(_fundido, "color:a", 0.0, FADE_ENTRADA)
	_temporizador = Timer.new()
	_temporizador.one_shot = true
	_temporizador.timeout.connect(_revelar_siguiente)
	add_child(_temporizador)
	_temporizador.start(FADE_ENTRADA + 0.4)


func _construir_ui() -> void:
	var fondo := ColorRect.new()
	fondo.color = Color(0.03, 0.03, 0.06)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)

	if _textura != null:
		# El contenedor mantiene la proporcion del comic y lo centra
		var aspecto := AspectRatioContainer.new()
		aspecto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		aspecto.offset_top = 24
		aspecto.offset_bottom = -64 # deja sitio al aviso de abajo
		aspecto.offset_left = 24
		aspecto.offset_right = -24
		aspecto.ratio = float(_textura.get_width()) / float(_textura.get_height())
		aspecto.stretch_mode = AspectRatioContainer.STRETCH_FIT
		aspecto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(aspecto)

		var hoja := Control.new()
		hoja.mouse_filter = Control.MOUSE_FILTER_IGNORE
		aspecto.add_child(hoja)

		# Cortes en pixeles enteros (evita costuras si el ancho o el alto de la imagen es impar)
		var ancho: int = _textura.get_width()
		var alto: int = _textura.get_height()
		var corte_x: int = ancho >> 1
		var corte_y: int = alto >> 1
		# Orden de lectura: arriba-izq, arriba-der, abajo-izq, abajo-der
		var esquinas: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]
		for esquina in esquinas:
			var x0: int = corte_x if esquina.x > 0.0 else 0
			var y0: int = corte_y if esquina.y > 0.0 else 0
			var w: int = (ancho - corte_x) if esquina.x > 0.0 else corte_x
			var h: int = (alto - corte_y) if esquina.y > 0.0 else corte_y
			var atlas := AtlasTexture.new()
			atlas.atlas = _textura
			atlas.region = Rect2(x0, y0, w, h)
			var v := TextureRect.new()
			v.texture = atlas
			v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			v.stretch_mode = TextureRect.STRETCH_SCALE
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.anchor_left = esquina.x * 0.5
			v.anchor_right = esquina.x * 0.5 + 0.5
			v.anchor_top = esquina.y * 0.5
			v.anchor_bottom = esquina.y * 0.5 + 0.5
			v.offset_left = 0
			v.offset_right = 0
			v.offset_top = 0
			v.offset_bottom = 0
			v.modulate.a = 0.0
			v.resized.connect(func() -> void: v.pivot_offset = v.size / 2.0)
			hoja.add_child(v)
			_vinetas.append(v)

	_aviso = Estilo.crear_texto("", 22, Color(0.8, 0.85, 1.0))
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_aviso.offset_top = -52
	_aviso.offset_bottom = -12
	_aviso.add_theme_constant_override("outline_size", 0)
	_aviso.modulate.a = 0.0
	add_child(_aviso)

	_fundido = ColorRect.new()
	_fundido.color = Color(0, 0, 0, 1)
	_fundido.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fundido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fundido)


# =============================================================================
#  REVELADO
# =============================================================================

func _revelar_siguiente() -> void:
	if _saliendo or _reveladas >= _vinetas.size():
		return
	var v := _vinetas[_reveladas]
	_reveladas += 1
	v.scale = Vector2(1.07, 1.07)
	_tween_actual = create_tween().set_parallel(true)
	_tween_actual.tween_property(v, "modulate:a", 1.0, FADE_VINETA)
	_tween_actual.tween_property(v, "scale", Vector2.ONE, FADE_VINETA) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if _reveladas < _vinetas.size():
		_mostrar_aviso("Clic / Espacio: siguiente   ·   ESC: saltar")
		_temporizador.start(_segundos_por_vineta)
	else:
		_todas_listas = true
		_mostrar_aviso("Clic / Espacio: continuar")


func _mostrar_aviso(texto: String) -> void:
	_aviso.text = texto
	create_tween().tween_property(_aviso, "modulate:a", 0.75, 0.4)


func _terminar_vineta_actual() -> void:
	# Completa al instante la animacion de la vineta que se esta mostrando
	if _tween_actual != null and _tween_actual.is_running():
		_tween_actual.custom_step(FADE_VINETA)


func _input(event: InputEvent) -> void:
	if _saliendo or _textura == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_continuar()
		elif event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			_avanzar()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_avanzar()


func _avanzar() -> void:
	if _todas_listas:
		if _tween_actual != null and _tween_actual.is_running():
			_terminar_vineta_actual() # el primer clic solo termina la animacion
			return
		_continuar()
	else:
		_terminar_vineta_actual()
		_temporizador.stop()
		_revelar_siguiente()


func _continuar() -> void:
	if _saliendo:
		return
	_saliendo = true
	if _temporizador != null:
		_temporizador.stop()
	var t := create_tween()
	t.tween_property(_fundido, "color:a", 1.0, FADE_SALIDA)
	await t.finished
	if _destino != "" and ResourceLoader.exists(_destino):
		get_tree().change_scene_to_file(_destino)
	else:
		push_warning("ComicTransicion: la escena destino '%s' no existe." % _destino)
		get_tree().change_scene_to_file("res://menu/MenuPrincipal.tscn")
