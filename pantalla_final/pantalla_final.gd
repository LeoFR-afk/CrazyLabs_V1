extends Control
## PANTALLA FINAL (viene del Nivel 2). Sin colisiones ni personaje: solo fondo, mensaje y botones.
## Se construye por codigo, igual que el menu principal.
##
## ANIMACION (dos formas, se pueden combinar):
##  1) Cuadro a cuadro: arrastra un SpriteFrames a "Animacion" (grupo "Animacion de fondo").
##     Se dibuja encima del fondo y debajo del titulo/botones.
##  2) Con el AnimationPlayer de la escena: crea tus pistas en las animaciones "Nave" y "Alien"
##     (o las que quieras) y escribe sus nombres en "Animaciones Al Iniciar"; se reproducen en orden.
##     Los nodos de la escena (por ejemplo "Nave") se dibujan encima del fondo y debajo del texto.

const Estilo = preload("res://menu/estilo_menu.gd")

## Fondo de la pantalla (cambialo por tu imagen)
@export var fondo: Texture2D = preload("res://pantalla_final/Sprites/Espacio.jpeg")
@export var titulo: String = "¡ESCAPASTE DEL LABORATORIO!"
@export var subtitulo: String = "Gracias por jugar"
## Escena a la que lleva "Jugar de nuevo"
@export_file("*.tscn") var escena_inicio: String = "res://tutorial/Tutorial.tscn"
@export_file("*.tscn") var escena_menu: String = "res://menu/MenuPrincipal.tscn"
@export var duracion_entrada: float = 1.0

@export_group("Animacion de fondo")
## SpriteFrames con tu animacion cuadro a cuadro (opcional)
@export var animacion: SpriteFrames
## Nombre de la animacion dentro del SpriteFrames que se reproduce en bucle
@export var animacion_nombre: StringName = &"default"
## Posicion en pantalla: (0.5, 0.5) = centro, (0, 0) = arriba-izquierda, (1, 1) = abajo-derecha
@export var animacion_posicion: Vector2 = Vector2(0.5, 0.5)
@export var animacion_escala: Vector2 = Vector2(1, 1)
## Animaciones del nodo AnimationPlayer de la escena que se reproducen una tras otra al entrar
@export var animaciones_al_iniciar: Array[StringName] = [&"Nave", &"Alien"]

var _fundido: ColorRect
var _fondo: TextureRect
var _velo: ColorRect
var _anim_sprite: AnimatedSprite2D
var _btn_menu: Button
var _cambiando := false


func _ready() -> void:
	get_tree().paused = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_construir_ui()
	# Los nodos que pusiste en la escena (Nave, etc.) quedan encima del fondo y debajo del texto
	move_child(_fondo, 0)
	move_child(_velo, 1)
	_btn_menu.grab_focus()
	create_tween().tween_property(_fundido, "color:a", 0.0, duracion_entrada)
	_iniciar_animaciones()


func _construir_ui() -> void:
	var imagen := TextureRect.new()
	_fondo = imagen
	imagen.texture = fondo
	imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	imagen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	imagen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(imagen)

	var velo := ColorRect.new()
	_velo = velo
	velo.color = Color(0, 0, 0, 0.5)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(velo)

	if animacion != null:
		_anim_sprite = AnimatedSprite2D.new()
		_anim_sprite.sprite_frames = animacion
		_anim_sprite.scale = animacion_escala
		add_child(_anim_sprite)
		_colocar_animacion()
		resized.connect(_colocar_animacion)
		if animacion.has_animation(animacion_nombre):
			_anim_sprite.play(animacion_nombre)
		else:
			push_warning("PantallaFinal: el SpriteFrames no tiene la animacion '%s'." % animacion_nombre)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)

	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 16)
	caja.alignment = BoxContainer.ALIGNMENT_CENTER
	centro.add_child(caja)

	caja.add_child(Estilo.crear_texto(titulo, 64, Color(0.3, 1.0, 0.5)))
	caja.add_child(Estilo.crear_texto(subtitulo, 30, Color.WHITE))

	var espacio := Control.new()
	espacio.custom_minimum_size = Vector2(0, 40)
	caja.add_child(espacio)

	var btn_de_nuevo := Estilo.crear_boton("Jugar de nuevo")
	btn_de_nuevo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_de_nuevo.pressed.connect(func() -> void: _ir_a(escena_inicio))
	caja.add_child(btn_de_nuevo)

	_btn_menu = Estilo.crear_boton("Menú principal")
	_btn_menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_btn_menu.pressed.connect(func() -> void: _ir_a(escena_menu))
	caja.add_child(_btn_menu)

	var btn_salir := Estilo.crear_boton("Salir")
	btn_salir.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_salir.pressed.connect(func() -> void: get_tree().quit())
	caja.add_child(btn_salir)

	_fundido = ColorRect.new()
	_fundido.color = Color(0, 0, 0, 1)
	_fundido.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fundido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fundido)


func _colocar_animacion() -> void:
	if _anim_sprite != null:
		_anim_sprite.position = size * animacion_posicion


## Reproduce, una tras otra, las animaciones del AnimationPlayer de la escena
func _iniciar_animaciones() -> void:
	var reproductor := get_node_or_null("AnimationPlayer") as AnimationPlayer
	if reproductor == null:
		return
	var primera := true
	for nombre in animaciones_al_iniciar:
		if not reproductor.has_animation(nombre):
			continue
		if primera:
			reproductor.play(nombre)
			primera = false
		else:
			reproductor.queue(nombre)


func _ir_a(ruta: String) -> void:
	if _cambiando or not ResourceLoader.exists(ruta):
		return
	_cambiando = true
	var t := create_tween()
	t.tween_property(_fundido, "color:a", 1.0, 0.5)
	await t.finished
	get_tree().change_scene_to_file(ruta)
