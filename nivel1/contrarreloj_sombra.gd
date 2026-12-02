extends Node
## CONTRARRELOJ + SOMBRA del Nivel 1. Lo crea nivel1.gd (los valores se cambian en el Inspector
## del nodo raiz del Nivel 1, grupo "Contrarreloj y sombra").
##
## - Cuenta regresiva arriba a la derecha (por defecto 3:30).
## - Una sombra negra sube desde abajo del nivel a velocidad constante y llega hasta la puerta de
##   arriba justo cuando el tiempo se acaba; ahi se detiene.
## - Si la sombra toca al jugador (o se acaba el tiempo) la pantalla se pone negra y salen las
##   opciones "Reintentar" y "Salir al menú".
## - Al completar el panel de seguridad, nivel1.gd llama a completar(): se detiene el reloj y la
##   sombra se desvanece.

const Estilo = preload("res://menu/estilo_menu.gd")
const ESCENA_MENU_PRINCIPAL := "res://menu/MenuPrincipal.tscn"

## Ancho (en el mundo) que cubre la sombra, de sobra para todo el nivel
const X_MIN: float = -3200.0
const X_MAX: float = 4200.0
const PASO_X: float = 100.0

# --- configuracion (la pone nivel1.gd antes de llamar a iniciar())
var nivel
var jugador
var tiempo_limite: float = 210.0
## Segundos que la sombra espera quieta al empezar (el reloj ya corre)
var retraso_inicio: float = 3.0
## A cuantos pixeles por DEBAJO del suelo arranca la sombra
var inicio_bajo_suelo: float = 600.0
## Alto del borde difuso de la sombra
var altura_banda: float = 260.0
## 1.0 = velocidad constante. Mayor que 1 = empieza lenta y se acelera al final
var curva: float = 1.0
## Pixeles que la sombra debe pasar por encima de los pies del jugador para contar como "toque"
var margen_toque: float = 25.0
## Segundos que el personaje sigue cayendo dentro de la sombra antes de que salga la pantalla negra
var retraso_derrota: float = 1.6
## Si es true, al ser alcanzado el personaje atraviesa el suelo y se hunde en la sombra
var hundir_al_perder: bool = true

var derrota_activa: bool = false
var completado: bool = false

var _t: float = 0.0            # segundos de juego transcurridos
var _espera: float = 0.0       # espera inicial (mientras se aclara la pantalla)
var _visual: float = 0.0       # tiempo para la ondulacion del borde
var _y_inicio: float = 0.0
var _y_fin: float = 0.0
var _frente: float = 0.0       # altura (Y del mundo) del frente de la sombra
var _terminado: bool = false

var _sombra: Node2D
var _banda: Polygon2D
var _solido: Polygon2D
var _lbl_tiempo: Label


func iniciar() -> void:
	_espera = float(nivel.duracion_entrada)

	# Suelo del nivel: de ahi sale la sombra (debajo, fuera de pantalla)
	var y_suelo: float = 150.0
	var suelo := nivel.get_node_or_null("Colisiones/Suelo") as CollisionShape2D
	if suelo != null and suelo.shape is RectangleShape2D:
		y_suelo = suelo.global_position.y - (suelo.shape as RectangleShape2D).size.y * suelo.global_scale.y / 2.0
	_y_inicio = y_suelo + inicio_bajo_suelo

	# Puerta de arriba: la sombra se detiene a su altura
	var zona := nivel.get_node_or_null("Puerta/ZonaPuerta") as CollisionShape2D
	_y_fin = zona.global_position.y if zona != null else -3440.0

	_frente = _y_inicio
	_crear_sombra()
	_crear_reloj()
	_actualizar_sombra()
	_actualizar_reloj()


func _process(delta: float) -> void:
	if _terminado:
		return
	if nivel.ventana_abierta:
		return # el reloj y la sombra esperan mientras se lee la ventana informativa
	_visual += delta
	_actualizar_sombra() # solo la ondulacion; el frente no se mueve durante la espera

	if _espera > 0.0:
		_espera -= delta
		if _espera <= 0.0:
			nivel.mostrar_mensaje("¡La sombra empieza a subir! Repara todo antes de que te alcance", 4.0)
		return

	_t += delta
	var duracion_sombra: float = maxf(tiempo_limite - retraso_inicio, 1.0)
	var u: float = clampf((_t - retraso_inicio) / duracion_sombra, 0.0, 1.0)
	_frente = lerpf(_y_inicio, _y_fin, pow(u, curva))
	_actualizar_reloj()

	# La sombra sube desde abajo: toca al jugador cuando su frente pasa por encima de sus pies
	if jugador.global_position.y - margen_toque >= _frente:
		_perder("LA SOMBRA TE ALCANZÓ")
	elif _t >= tiempo_limite:
		_perder("SE ACABÓ EL TIEMPO")


## Se llama al completar el panel de seguridad: detiene el reloj y desvanece la sombra
func completar() -> void:
	if _terminado:
		return
	_terminado = true
	completado = true
	_lbl_tiempo.add_theme_color_override("font_color", Color(0.3, 1.0, 0.5))
	var tween := create_tween()
	tween.tween_property(_sombra, "modulate:a", 0.0, 1.5)
	tween.tween_callback(_sombra.hide)


# =============================================================================
#  SOMBRA
# =============================================================================

func _crear_sombra() -> void:
	_sombra = Node2D.new()
	_sombra.name = "SombraAvanza"
	_sombra.z_index = 30 # encima del escenario y del personaje, debajo de la interfaz
	nivel.add_child(_sombra)

	_banda = Polygon2D.new() # borde difuso (de transparente a negro)
	_sombra.add_child(_banda)

	_solido = Polygon2D.new() # todo lo que queda debajo del borde: negro total
	_solido.color = Color.BLACK
	_sombra.add_child(_solido)


func _actualizar_sombra() -> void:
	var arriba: float = _frente - altura_banda * 0.55
	var abajo: float = _frente + altura_banda * 0.45
	var n: int = int((X_MAX - X_MIN) / PASO_X)

	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in range(n + 1):
		var x: float = X_MIN + i * PASO_X
		var onda: float = sin(x * 0.011 + _visual * 1.7) * 14.0 + sin(x * 0.027 - _visual * 2.6) * 8.0
		pts.append(Vector2(x, arriba + onda))
		cols.append(Color(0, 0, 0, 0))
	for i in range(n, -1, -1):
		pts.append(Vector2(X_MIN + i * PASO_X, abajo))
		cols.append(Color(0, 0, 0, 1))
	_banda.polygon = pts
	_banda.vertex_colors = cols

	_solido.polygon = PackedVector2Array([
		Vector2(X_MIN, abajo - 1.0), Vector2(X_MAX, abajo - 1.0),
		Vector2(X_MAX, abajo + 30000.0), Vector2(X_MIN, abajo + 30000.0)])


# =============================================================================
#  RELOJ
# =============================================================================

func _crear_reloj() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 41
	nivel.add_child(capa)

	_lbl_tiempo = Label.new()
	_lbl_tiempo.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_lbl_tiempo.offset_left = -320.0
	_lbl_tiempo.offset_right = -28.0
	_lbl_tiempo.offset_top = 22.0
	_lbl_tiempo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_tiempo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl_tiempo.add_theme_font_size_override("font_size", 44)
	_lbl_tiempo.add_theme_constant_override("outline_size", 10)
	_lbl_tiempo.add_theme_color_override("font_outline_color", Color.BLACK)
	capa.add_child(_lbl_tiempo)


func _actualizar_reloj() -> void:
	var restante: float = maxf(tiempo_limite - _t, 0.0)
	var seg: int = int(ceil(restante))
	_lbl_tiempo.text = "%02d:%02d" % [floori(seg / 60.0), seg % 60]
	var color := Color.WHITE
	if restante <= 30.0:
		color = Color(1.0, 0.25 + 0.2 * sin(_visual * 10.0), 0.2) # rojo parpadeante
	elif restante <= 60.0:
		color = Color(1.0, 0.85, 0.3)
	_lbl_tiempo.add_theme_color_override("font_color", color)


# =============================================================================
#  DERROTA: pantalla negra + Reintentar / Salir al menu
# =============================================================================

func _perder(motivo: String) -> void:
	if _terminado:
		return
	_terminado = true
	derrota_activa = true
	Sfx.reproducir(&"error")

	# El personaje pierde el control pero sigue cayendo dentro de la sombra un momento
	if hundir_al_perder:
		jugador.collision_mask = 0 # ya no choca con nada: se hunde
	var espera: float = 0.0
	while espera < retraso_derrota:
		jugador.reparando = true # (por si se cerro un panel y el juego intento devolverle el control)
		jugador.velocity.x = 0.0
		espera += get_process_delta_time()
		await get_tree().process_frame

	get_tree().paused = true # congela el juego; esta capa sigue funcionando en pausa

	var capa := CanvasLayer.new()
	capa.layer = 120 # arriba de todo (pausa 90, fundido 100)
	capa.process_mode = Node.PROCESS_MODE_ALWAYS
	nivel.add_child(capa)

	var negro := ColorRect.new()
	negro.color = Color(0, 0, 0, 0)
	negro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	negro.mouse_filter = Control.MOUSE_FILTER_STOP # que no se pueda hacer clic en lo de atras
	capa.add_child(negro)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.modulate.a = 0.0
	capa.add_child(centro)

	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 16)
	caja.alignment = BoxContainer.ALIGNMENT_CENTER
	centro.add_child(caja)

	caja.add_child(Estilo.crear_texto(motivo, 64, Color(0.9, 0.9, 0.95)))
	var espacio := Control.new()
	espacio.custom_minimum_size = Vector2(0, 24)
	caja.add_child(espacio)

	var btn_reintentar: Button = Estilo.crear_boton("Reintentar")
	btn_reintentar.pressed.connect(_reintentar)
	caja.add_child(btn_reintentar)

	var btn_menu: Button = Estilo.crear_boton("Salir al menú")
	btn_menu.pressed.connect(_salir_al_menu)
	caja.add_child(btn_menu)

	# 1) la pantalla se pone negra  2) aparecen el texto y las opciones
	var tween := capa.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(negro, "color:a", 1.0, 0.45)
	tween.tween_property(centro, "modulate:a", 1.0, 0.4)
	tween.tween_callback(btn_reintentar.grab_focus)


func _reintentar() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _salir_al_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(ESCENA_MENU_PRINCIPAL)
