extends Node2D
## Logica comun de los niveles 1 y 2 (cada nivel solo cambia su escena y sus exports).
##
## Estructura esperada de la escena:
##   Colisiones (StaticBody2D)  -> CollisionShape2D con RectangleShape2D: suelo, paredes, plataformas...
##                                 Para agregar mas colisiones solo agrega otro CollisionShape2D aqui.
##   Puerta (Area2D)            -> al pasar por ella carga "escena_siguiente"
##   ZonaPared (Area2D)         -> zona junto a la pared derecha: al entrar sale la ventana con imagen
##   JugadorPrueba (CharacterBody2D con Camera2D)
##
## VENTANA EMERGENTE: en el Inspector del nodo raiz, grupo "Ventana de la pared derecha",
## escribe el titulo y el texto, y si quieres arrastra una imagen a "Imagen Ventana" (la imagen es
## opcional: con solo texto la ventana sale sin imagen). Sale al entrar el jugador en ZonaPared;
## mueve/redimensiona ese Area2D para decidir donde aparece. Si no la quieres, borra ZonaPared.
##
## COMIC: en el grupo "Comic al salir" arrastra el comic que se mostrara (revelado vineta por
## vineta) entre este nivel y el siguiente.

## Escena que se carga al pasar por la puerta
@export_file("*.tscn") var escena_siguiente: String = ""
## Dibuja un relleno sobre cada colision para verlas sin activar "Visible Collision Shapes"
@export var mostrar_colisiones: bool = true
@export var color_colision: Color = Color(0.35, 0.8, 1.0, 0.35)
## Segundos que tarda en aclararse la pantalla al entrar al nivel
@export var duracion_entrada: float = 0.8
## Segundos que tarda el fundido a negro al pasar por la puerta
@export var duracion_salida: float = 1.0
## Si es true, la puerta pide pulsar E; si es false, basta con pasar por ella
@export var puerta_con_tecla_e: bool = false

@export_group("Ventana de la pared derecha")
@export var titulo_ventana: String = "Información"
## Arrastra aqui la imagen que quieres mostrar en la ventana emergente
@export var imagen_ventana: Texture2D
## Texto opcional debajo de la imagen
@export_multiline var texto_ventana: String = ""
## Tamaño maximo con el que se muestra la imagen en la ventana
@export var tamano_imagen: Vector2 = Vector2(720, 405)
@export_group("Musica")
@export var musica_nivel: AudioStream
@export_range(-40.0, 6.0) var volumen_musica_db: float = -6.0

var _musica: AudioStreamPlayer
@export_group("Comic al salir")
## Mini comic (4 vinetas, 2x2) que se revela poco a poco al pasar por la puerta, antes de cargar
## la escena siguiente. Si lo dejas vacio, se carga la escena siguiente directamente.
@export var comic_al_salir: Texture2D
## Segundos entre una vineta y la siguiente (clic / Espacio las adelanta)
@export var comic_segundos_por_vineta: float = 2.4

const Estilo = preload("res://menu/estilo_menu.gd")
const ComicScript = preload("res://comics/comic_transicion.gd")
const MenuPausaScript = preload("res://menu/menu_pausa.gd")

@onready var jugador = $JugadorPrueba
@onready var sprite: AnimatedSprite2D = get_node_or_null("JugadorPrueba/AnimatedSprite2D")

var saliendo := false
var ventana_abierta := false

var _en_puerta := false
var _en_zona_pared := false
var _ventana_ya_mostrada := false # no se reabre hasta que el jugador se aleje y vuelva

var _fundido: ColorRect
var _aviso: Label
var _mensaje: Label
var _tween_mensaje: Tween
var _ventana: Control
var _boton_cerrar: Button
var _tiempo := 0.0


func _ready() -> void:
	if mostrar_colisiones:
		_mostrar_colisiones()
	_decorar_puerta()
	_crear_interfaz()
	_crear_ventana()
	_conectar_zonas()
	_fundido_de_entrada()
	# En _ready(), antes de _crear_menu_pausa():
	_musica = AudioStreamPlayer.new()
	_musica.stream = musica_nivel
	_musica.volume_db = volumen_musica_db
	add_child(_musica)
	_crear_menu_pausa() # siempre al final


func _process(delta: float) -> void:
	_tiempo += delta
	var hay_aviso := puerta_con_tecla_e and _en_puerta and _puede_interactuar()
	_aviso.visible = hay_aviso
	if hay_aviso:
		_aviso.text = "[E]  Pasar por la puerta"
	if has_node("Puerta/Brillo"):
		get_node("Puerta/Brillo").modulate.a = 0.55 + 0.45 * sin(_tiempo * 3.0)


## Al cambiar o reiniciar la escena no se queda sonando ningun efecto (pasos, temblor...)
func _exit_tree() -> void:
	Sfx.detener_todo()


func _puede_interactuar() -> bool:
	return not (saliendo or ventana_abierta or _panel_externo_abierto())


## Los niveles que agregan paneles/minijuegos propios lo sobreescriben: true mientras haya uno abierto
func _panel_externo_abierto() -> bool:
	return false


## Los niveles que bloquean la puerta lo sobreescriben: false = la puerta no deja pasar todavia
func _puerta_disponible() -> bool:
	return true


## Mensaje que se muestra al intentar pasar por la puerta mientras esta bloqueada
func _texto_puerta_bloqueada() -> String:
	return "La puerta está bloqueada"


# =============================================================================
#  COLISIONES VISIBLES
# =============================================================================

func _mostrar_colisiones() -> void:
	if not has_node("Colisiones"):
		return
	for nodo in $Colisiones.get_children():
		if nodo is CollisionShape2D and nodo.shape is RectangleShape2D:
			var m: Vector2 = (nodo.shape as RectangleShape2D).size / 2.0
			var relleno := Polygon2D.new()
			relleno.color = color_colision
			relleno.polygon = _rect(m)
			nodo.add_child(relleno)


func _rect(m: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-m.x, -m.y), Vector2(m.x, -m.y), Vector2(m.x, m.y), Vector2(-m.x, m.y)])


# =============================================================================
#  PUERTA Y ZONA DE LA PARED
# =============================================================================

func _conectar_zonas() -> void:
	if has_node("Puerta"):
		$Puerta.body_entered.connect(_on_puerta_entrada)
		$Puerta.body_exited.connect(_on_puerta_salida)
	if has_node("ZonaPared"):
		$ZonaPared.body_entered.connect(_on_pared_entrada)
		$ZonaPared.body_exited.connect(_on_pared_salida)


## Pone un relleno verde y un borde sobre la puerta (se acomoda sola si la mueves en el editor)
func _decorar_puerta() -> void:
	if not has_node("Puerta"):
		return
	var forma: CollisionShape2D = $Puerta.get_node_or_null("ZonaPuerta")
	if forma == null or not (forma.shape is RectangleShape2D):
		return
	var m: Vector2 = (forma.shape as RectangleShape2D).size / 2.0
	var verde := Color(0.25, 1.0, 0.5)
	var brillo := Node2D.new()
	brillo.name = "Brillo"
	brillo.z_index = 20
	$Puerta.add_child(brillo)
	brillo.position = forma.position
	var relleno := Polygon2D.new()
	relleno.polygon = _rect(m)
	relleno.color = Color(verde.r, verde.g, verde.b, 0.18)
	brillo.add_child(relleno)
	var borde := Line2D.new()
	borde.points = _rect(m)
	borde.closed = true
	borde.width = 4.0
	borde.default_color = Color(0.8, 1.0, 0.85, 1.0)
	brillo.add_child(borde)


func _es_jugador(cuerpo: Node) -> bool:
	return cuerpo == jugador


func _on_puerta_entrada(cuerpo: Node) -> void:
	if not _es_jugador(cuerpo):
		return
	_en_puerta = true
	if not puerta_con_tecla_e:
		pasar_puerta()


func _on_puerta_salida(cuerpo: Node) -> void:
	if _es_jugador(cuerpo):
		_en_puerta = false


func _on_pared_entrada(cuerpo: Node) -> void:
	if not _es_jugador(cuerpo):
		return
	_en_zona_pared = true
	if not _ventana_ya_mostrada and _puede_interactuar():
		abrir_ventana()


func _on_pared_salida(cuerpo: Node) -> void:
	if _es_jugador(cuerpo):
		_en_zona_pared = false
		_ventana_ya_mostrada = false # al volver a acercarse, sale otra vez


func pasar_puerta() -> void:
	if saliendo or ventana_abierta or _panel_externo_abierto():
		return
	if not _puerta_disponible():
		Sfx.reproducir(&"error")
		mostrar_mensaje(_texto_puerta_bloqueada(), 2.5)
		return
	saliendo = true
	jugador.reparando = true # congela al jugador (propiedad de PruebaEmilio.gd)
	jugador.velocity = Vector2.ZERO
	var t := create_tween()
	t.tween_property(_fundido, "color:a", 1.0, duracion_salida)
	await t.finished
	if escena_siguiente != "" and ResourceLoader.exists(escena_siguiente):
		if comic_al_salir != null:
			ComicScript.ir(get_tree(), comic_al_salir, escena_siguiente, comic_segundos_por_vineta)
		else:
			get_tree().change_scene_to_file(escena_siguiente)
	else:
		push_warning("%s: 'escena_siguiente' esta vacia o no existe." % name)
		saliendo = false
		jugador.reparando = false
		create_tween().tween_property(_fundido, "color:a", 0.0, 0.3)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if ventana_abierta:
		if event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_E:
			cerrar_ventana()
			get_viewport().set_input_as_handled()
		return
	if event.physical_keycode == KEY_E and puerta_con_tecla_e and _en_puerta and _puede_interactuar():
		get_viewport().set_input_as_handled()
		pasar_puerta()


# =============================================================================
#  VENTANA EMERGENTE CON IMAGEN
# =============================================================================

func _crear_ventana() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 50
	add_child(capa)

	_ventana = Control.new()
	_ventana.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ventana.mouse_filter = Control.MOUSE_FILTER_STOP
	_ventana.visible = false
	capa.add_child(_ventana)

	var oscuro := ColorRect.new()
	oscuro.color = Color(0, 0, 0, 0.6)
	oscuro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	oscuro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ventana.add_child(oscuro)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ventana.add_child(centro)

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

	var titulo := Label.new()
	titulo.text = titulo_ventana
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 34)
	caja.add_child(titulo)

	# La imagen es opcional: solo se crea si hay textura (o si no hay ni imagen ni texto, como recordatorio)
	if imagen_ventana != null:
		var imagen := TextureRect.new()
		imagen.custom_minimum_size = tamano_imagen
		imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		imagen.texture = imagen_ventana
		caja.add_child(imagen)
	elif texto_ventana == "":
		var vacio := Label.new()
		vacio.text = "(Escribe el texto de esta ventana en «Texto Ventana» del Inspector)"
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vacio.custom_minimum_size = Vector2(tamano_imagen.x, 0)
		vacio.add_theme_font_size_override("font_size", 22)
		vacio.modulate = Color(1, 1, 1, 0.6)
		caja.add_child(vacio)

	if texto_ventana != "":
		var texto := Label.new()
		texto.text = texto_ventana
		texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texto.custom_minimum_size = Vector2(tamano_imagen.x, 0)
		texto.add_theme_font_size_override("font_size", 22)
		caja.add_child(texto)

	_boton_cerrar = Estilo.crear_boton("Cerrar  [E]")
	_boton_cerrar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_boton_cerrar.pressed.connect(cerrar_ventana)
	caja.add_child(_boton_cerrar)


func abrir_ventana() -> void:
	if ventana_abierta:
		return
	ventana_abierta = true
	_ventana_ya_mostrada = true
	jugador.reparando = true # congela al jugador mientras la ventana esta abierta
	jugador.velocity = Vector2.ZERO
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")
	_ventana.visible = true
	_boton_cerrar.grab_focus()


func cerrar_ventana() -> void:
	if not ventana_abierta:
		return
	ventana_abierta = false
	_ventana.visible = false
	if not saliendo:
		jugador.reparando = false
	if musica_nivel != null and not _musica.playing:
		_musica.play()

# =============================================================================
#  INTERFAZ, FUNDIDO Y PAUSA
# =============================================================================

func _crear_interfaz() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 40
	add_child(capa)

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

	# Fundido a negro: empieza negro y se aclara al entrar; se oscurece al pasar la puerta
	var capa_fundido := CanvasLayer.new()
	capa_fundido.layer = 100
	add_child(capa_fundido)
	_fundido = ColorRect.new()
	_fundido.color = Color(0, 0, 0, 1)
	_fundido.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fundido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_fundido.add_child(_fundido)


func _fundido_de_entrada() -> void:
	create_tween().tween_property(_fundido, "color:a", 0.0, duracion_entrada)


func _crear_menu_pausa() -> void:
	var pausa := MenuPausaScript.new()
	pausa.puede_pausar = func() -> bool: return _puede_interactuar()
	add_child(pausa)


## Mensaje grande arriba de la pantalla que se desvanece solo
func mostrar_mensaje(texto: String, duracion: float = 1.8) -> void:
	_mensaje.text = texto
	if _tween_mensaje != null:
		_tween_mensaje.kill()
	_mensaje.modulate.a = 1.0
	_tween_mensaje = create_tween()
	_tween_mensaje.tween_interval(duracion)
	_tween_mensaje.tween_property(_mensaje, "modulate:a", 0.0, 0.5)
