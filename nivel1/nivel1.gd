extends "res://nivel_base.gd"

## NIVEL 1 (viene del Tutorial). Toda la logica comun esta en res://nivel_base.gd.
##
## - Puerta: al pasar por ella carga el Nivel 2.
## - La ventana emergente con imagen de la pared derecha ahora esta en el Tutorial (nodo ZonaPared de esa escena).
## - Colisiones: nodo "Colisiones". Para agregar mas, agrega otro CollisionShape2D (RectangleShape2D).
##
## CAMARAS POR HABITACION
##   Nodo "Habitaciones": cada hijo (Area2D) es una habitacion; el RECTANGULO de su CollisionShape2D
##   define a la vez la zona que activa la camara y los limites de esa camara.
##   Al entrar el jugador a una habitacion se activa su camara (hija del jugador, sigue al personaje
##   pero sin salirse de la habitacion); al salir al pasillo vuelve la camara normal del jugador
##   ("JugadorPrueba/Camera2D"). Para una habitacion nueva: duplica un Area2D de "Habitaciones"
##   y acomoda/redimensiona su forma.
## ARCOS: nodo "Arcos" con poligonos negros semitransparentes (propiedad Color > alfa) en las puertas.
## SALTO: este nivel pone velocidad_salto del jugador un poco mas alta (en la escena, nodo JugadorPrueba).
##
## MINIJUEGOS (nodo "Minijuegos", logica en laboratorio_minijuegos.gd): laberinto, terminal de preguntas,
##   memoria de colores y escaneo rapido (memoria espacial) repartidos por las habitaciones, mas el
##   panel de seguridad (4 interruptores) junto a la puerta de salida. Se usan con la tecla E.
##   El panel solo se abre con los cuatro minijuegos completos y, al acertar la combinacion,
##   desbloquea la puerta (si "puerta_requiere_panel" esta activo).
## CONTRARRELOJ Y SOMBRA (contrarreloj_sombra.gd): cuenta regresiva de 3:30 y una sombra negra que sube
##   hasta la puerta de arriba. Si te toca (o se acaba el tiempo) salen "Reintentar" y "Salir al menú".
##   Al acertar el panel de seguridad: animacion FIX del personaje + temblor de camara (como el tutorial).
## PLATAFORMAS QUE REBOTAN: al caer o pararte en una plataforma ("Plataforma*" dentro de Colisiones)
##   su sprite se hunde y rebota, y el personaje sigue el movimiento.

const LaboratorioScript = preload("res://nivel1/laboratorio_minijuegos.gd")
const ContrarrelojScript = preload("res://nivel1/contrarreloj_sombra.gd")

@export_group("Camaras de habitacion")
## Si la habitacion es mas chica que la pantalla, acerca un poco la camara para no ver fuera de ella
@export var ajustar_zoom_a_habitacion: bool = true

@export_group("Puerta y pruebas")
## Si es true, la puerta del nivel no deja pasar hasta acertar la contrasena del panel de seguridad
@export var puerta_requiere_panel: bool = true
## SOLO PARA PROBAR: abre el panel de seguridad sin haber completado los minijuegos
@export var saltar_requisitos: bool = false

@export_group("Contrarreloj y sombra")
## Activa la cuenta regresiva y la sombra que sube
@export var contrarreloj_activo: bool = true
## Tiempo maximo para completar todo, en segundos (210 = 3:30). La sombra llega a la puerta justo al terminar
@export var tiempo_limite: float = 210.0
## Segundos que la sombra espera quieta al empezar (el reloj ya corre)
@export var sombra_retraso_inicio: float = 3.0
## A cuantos pixeles debajo del suelo arranca la sombra (mas grande = tarda mas en aparecer)
@export var sombra_inicio_bajo_suelo: float = 600.0
## Alto del borde difuso de la sombra, en pixeles
@export var sombra_altura_borde: float = 260.0
## 1.0 = la sombra sube a velocidad constante. Mayor que 1 = empieza lenta y se acelera al final
@export var sombra_curva: float = 1.0
## Segundos que el personaje sigue cayendo dentro de la sombra antes de que salga la pantalla negra
@export var sombra_retraso_derrota: float = 1.6
## Si es true, al ser alcanzado el personaje atraviesa el suelo y se hunde en la sombra
@export var sombra_hundir_personaje: bool = true
## Segundos que tiembla la camara despues de la animacion FIX (el parpadeo del tutorial dura unos 2.8)
@export var duracion_temblor: float = 2.8
## Fuerza del temblor de camara, en pixeles (igual que el tutorial)
@export var fuerza_temblor: float = 5.0

@export_group("Parpadeo de los arcos")
## Los arcos negros semitransparentes de las puertas (nodos Fondo/Fondo2 a Fondo5, los que van despues de
## "Cuarto") parpadean como luces que fallan
@export var arcos_parpadean: bool = true
## Segundos minimos y maximos entre un parpadeo y el siguiente (cada arco va a su ritmo)
@export var parpadeo_intervalo_min: float = 0.6
@export var parpadeo_intervalo_max: float = 2.8
## Cuanto se apaga el arco en cada parpadeo: 0 = desaparece del todo, 1 = no cambia
@export_range(0.0, 1.0) var parpadeo_alfa_minimo: float = 0.0

@export_group("Plataformas que rebotan")
## Las plataformas se hunden y rebotan al caer o pararte sobre ellas
@export var plataformas_rebotan: bool = true
## Cuanto se hunden, en pixeles (aproximado)
@export var rebote_hundimiento: float = 9.0
## Duracion del rebote en segundos
@export var rebote_duracion: float = 0.75

@export_group("Laberinto")
## Casillas de ancho y de alto del laberinto
@export var laberinto_columnas: int = 9
@export var laberinto_filas: int = 7

@export_group("Memoria de colores")
## Cuantos colores tiene la secuencia de cada ronda (el numero de rondas = el largo de esta lista)
@export var longitudes_secuencia: Array[int] = [3, 4, 5]

@export_group("Escaneo rapido (memoria espacial)")
## Casillas por lado de la cuadricula en cada ronda (el numero de rondas = el largo de esta lista)
@export var grid_tamanos: Array[int] = [4, 4, 5]
## Casillas que se iluminan en cada ronda
@export var grid_cantidades: Array[int] = [4, 6, 8]
## Segundos que se ven las casillas iluminadas en cada ronda
@export var grid_tiempos: Array[float] = [3.0, 2.5, 2.5]

@export_group("Panel de seguridad")
## Combinacion secreta de los 4 interruptores (true = encendido, false = apagado)
@export var patron_interruptores: Array[bool] = [true, false, false, true]

@export_group("Interaccion")
## Pixeles extra alrededor de cada dispositivo en los que todavia se puede usar con E
@export var margen_interaccion: float = 40.0

@export_group("Control por manos")
## Si esta activo, al abrir el panel final se abre solo la camara de manos (Python)
@export var usar_manos: bool = true
## Comando de Python que se usa en tu computadora
@export var comando_python: String = "python"
## Script de Python que cuenta los dedos
@export_file("*.py") var script_manos: String = "res://VisionManos/contar_dedos.py"

var _cam_principal: Camera2D
var _camaras: Dictionary = {}  # Area2D -> Camera2D
var _rects: Dictionary = {}    # Area2D -> Rect2 (en coordenadas del mundo)
var _habitacion_actual: Area2D = null
var _lab: LaboratorioScript
var _reloj: ContrarrelojScript
var _temblando: bool = false
var _cam_temblor: Camera2D = null
var _en_secuencia_final: bool = false

# --- plataformas que rebotan
const TEXTURA_PLATAFORMA: String = "res://campo_de_pruebas/SPRITESv2/PLATAFORMA.png"
var _visual_de: Dictionary = {}    # CollisionShape2D -> Sprite2D (el dibujo de esa plataforma)
var _base_pos: Dictionary = {}     # Sprite2D -> posicion global en reposo
var _rebotes: Array[Dictionary] = []  # {forma, sprite, t}
var _forma_actual: CollisionShape2D = null


func _ready() -> void:
	
	super._ready()
	_configurar_camaras()
	_crear_minijuegos()
	_crear_contrarreloj()
	_configurar_rebotes()
	_iniciar_parpadeo_arcos()


func _process(delta: float) -> void:
	super._process(delta)
	# Temblor de camara (igual que el tutorial): se aplica a la camara que este activa
	if _temblando and _cam_temblor != null:
		_cam_temblor.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * fuerza_temblor


## Sin pausa/interaccion mientras sale la pantalla de derrota o suena la animacion final
func _puede_interactuar() -> bool:
	if _en_secuencia_final or (_reloj != null and _reloj.derrota_activa):
		return false
	return super._puede_interactuar()


## Hay un panel de minijuego abierto (bloquea la pausa, la puerta y la interaccion)
func _panel_externo_abierto() -> bool:
	return _lab != null and _lab.hay_panel_abierto()


func _puerta_disponible() -> bool:
	return not puerta_requiere_panel or (_lab != null and _lab.acceso_concedido_ok)


func _texto_puerta_bloqueada() -> String:
	return "La puerta está bloqueada. Resuelve el panel de seguridad"


func _crear_minijuegos() -> void:
	if not has_node("Minijuegos"):
		return
	_lab = LaboratorioScript.new()
	_lab.nivel = self
	_lab.longitudes_secuencia.assign(longitudes_secuencia)
	_lab.laberinto_columnas = laberinto_columnas
	_lab.laberinto_filas = laberinto_filas
	_lab.patron_interruptores.assign(patron_interruptores)
	_lab.grid_tamanos.assign(grid_tamanos)
	_lab.grid_cantidades.assign(grid_cantidades)
	_lab.grid_tiempos.assign(grid_tiempos)
	_lab.margen_interaccion = margen_interaccion
	_lab.usar_manos = usar_manos
	_lab.comando_python = comando_python
	_lab.script_manos = script_manos
	_lab.saltar_requisitos = saltar_requisitos
	add_child(_lab)
	_lab.iniciar()
	_lab.acceso_concedido.connect(_on_acceso_concedido)


func _on_acceso_concedido() -> void:
	if _reloj != null and _reloj.derrota_activa:
		return # la sombra ya te alcanzo: no cuenta
	if puerta_requiere_panel:
		mostrar_mensaje("ACCESO CONCEDIDO: la puerta está desbloqueada", 4.0)
	if _reloj != null:
		_reloj.completar() # se detiene el reloj y la sombra se desvanece
	_secuencia_arreglo()


## Todo reparado: animacion FIX del personaje y despues solo el temblor de camara (como el tutorial)
func _secuencia_arreglo() -> void:
	_en_secuencia_final = true
	# El panel de seguridad se cierra solo unos segundos despues de acertar: se espera a que termine
	while _lab != null and _lab.hay_panel_abierto():
		await get_tree().process_frame

	jugador.reparando = true
	jugador.velocity = Vector2.ZERO
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation("fix"):
		sprite.play("fix")
		Sfx.reproducir(&"reparar")
		await sprite.animation_finished

	_cam_temblor = get_viewport().get_camera_2d()
	_temblando = true
	Sfx.reproducir(&"temblor")
	await get_tree().create_timer(duracion_temblor).timeout
	_temblando = false
	Sfx.detener(&"temblor", 0.3)
	if _cam_temblor != null:
		_cam_temblor.offset = Vector2.ZERO

	jugador.reparando = false
	_en_secuencia_final = false


func _crear_contrarreloj() -> void:
	if not contrarreloj_activo:
		return
	_reloj = ContrarrelojScript.new()
	_reloj.nivel = self
	_reloj.jugador = jugador
	_reloj.tiempo_limite = tiempo_limite
	_reloj.retraso_inicio = sombra_retraso_inicio
	_reloj.inicio_bajo_suelo = sombra_inicio_bajo_suelo
	_reloj.altura_banda = sombra_altura_borde
	_reloj.curva = sombra_curva
	_reloj.retraso_derrota = sombra_retraso_derrota
	_reloj.hundir_al_perder = sombra_hundir_personaje
	add_child(_reloj)
	_reloj.iniciar()


func _configurar_camaras() -> void:
	_cam_principal = get_node_or_null("JugadorPrueba/Camera2D")
	if _cam_principal == null or not has_node("Habitaciones"):
		return
	for area in $Habitaciones.get_children():
		if not (area is Area2D):
			continue
		var forma: CollisionShape2D = null
		for hijo in area.get_children():
			if hijo is CollisionShape2D and hijo.shape is RectangleShape2D:
				forma = hijo
				break
		if forma == null:
			continue
		var tam: Vector2 = (forma.shape as RectangleShape2D).size * forma.global_scale
		var rect := Rect2(forma.global_position - tam / 2.0, tam)

		var cam := Camera2D.new()
		cam.name = "Cam" + String(area.name)
		cam.limit_left = int(rect.position.x)
		cam.limit_top = int(rect.position.y)
		cam.limit_right = int(rect.end.x)
		cam.limit_bottom = int(rect.end.y)
		cam.position_smoothing_enabled = false # corte limpio al cruzar la puerta
		jugador.add_child(cam)

		_camaras[area] = cam
		_rects[area] = rect
		area.body_entered.connect(_on_habitacion_entrada.bind(area))
		area.body_exited.connect(_on_habitacion_salida.bind(area))

	get_viewport().size_changed.connect(_ajustar_zoom)
	_ajustar_zoom()


func _ajustar_zoom() -> void:
	var pantalla: Vector2 = get_viewport().get_visible_rect().size
	for area in _camaras:
		var z := 1.0
		if ajustar_zoom_a_habitacion:
			var r: Rect2 = _rects[area]
			z = maxf(1.0, maxf(pantalla.x / r.size.x, pantalla.y / r.size.y))
		(_camaras[area] as Camera2D).zoom = Vector2(z, z)


func _on_habitacion_entrada(cuerpo: Node, area: Area2D) -> void:
	if cuerpo != jugador:
		return
	_habitacion_actual = area
	_activar_camara(_camaras[area])


func _on_habitacion_salida(cuerpo: Node, area: Area2D) -> void:
	if cuerpo != jugador:
		return
	if _habitacion_actual == area: # si ya entro a otra habitacion, no se toca
		_habitacion_actual = null
		_activar_camara(_cam_principal)


func _activar_camara(cam: Camera2D) -> void:
	cam.make_current()
	cam.reset_smoothing()
	cam.force_update_scroll()


# =============================================================================
#  PLATAFORMAS QUE REBOTAN
# =============================================================================

## Une cada colision "Plataforma*" con el sprite de plataforma mas cercano (el que la dibuja)
func _configurar_rebotes() -> void:
	if not plataformas_rebotan or sprite == null or not has_node("Colisiones"):
		return
	var sprites: Array[Sprite2D] = []
	_buscar_sprites_plataforma(self, sprites)
	for forma in $Colisiones.get_children():
		if not (forma is CollisionShape2D) or not String(forma.name).begins_with("Plataforma"):
			continue
		var mejor: Sprite2D = null
		var mejor_d: float = 90.0
		for sp in sprites:
			var d: float = sp.global_position.distance_to(forma.global_position)
			if d < mejor_d:
				mejor_d = d
				mejor = sp
		if mejor != null:
			_visual_de[forma] = mejor
			_base_pos[mejor] = mejor.global_position


func _buscar_sprites_plataforma(nodo: Node, lista: Array[Sprite2D]) -> void:
	if nodo is Sprite2D and nodo.texture != null and nodo.texture.resource_path == TEXTURA_PLATAFORMA:
		lista.append(nodo)
	for hijo in nodo.get_children():
		_buscar_sprites_plataforma(hijo, lista)


func _physics_process(delta: float) -> void:
	if not plataformas_rebotan or sprite == null:
		return

	# Rebote nuevo cuando el jugador cae o se para en una plataforma distinta
	var forma := _forma_bajo_jugador()
	if forma != _forma_actual:
		_forma_actual = forma
		if forma != null and _visual_de.has(forma):
			_iniciar_rebote(forma)

	# Animacion: se hunde, rebota hacia arriba y se amortigua (el personaje sigue el movimiento)
	var hundimiento_jugador: float = 0.0
	for i in range(_rebotes.size() - 1, -1, -1):
		var r: Dictionary = _rebotes[i]
		r["t"] += delta
		var spr: Sprite2D = r["sprite"]
		var u: float = r["t"] / rebote_duracion
		if u >= 1.0:
			spr.global_position = _base_pos[spr]
			_rebotes.remove_at(i)
			continue
		var dip: float = rebote_hundimiento * 1.7 * sin(3.0 * PI * u) * exp(-3.2 * u)
		spr.global_position = _base_pos[spr] + Vector2(0.0, dip)
		if r["forma"] == _forma_actual:
			hundimiento_jugador = dip
	sprite.offset = Vector2(sprite.offset.x, hundimiento_jugador)


func _iniciar_rebote(forma: CollisionShape2D) -> void:
	var spr: Sprite2D = _visual_de[forma]
	for i in range(_rebotes.size() - 1, -1, -1):
		if _rebotes[i]["sprite"] == spr:
			spr.global_position = _base_pos[spr]
			_rebotes.remove_at(i)
	_rebotes.append({"forma": forma, "sprite": spr, "t": 0.0})


## Forma de colision (CollisionShape2D) sobre la que esta parado el jugador, o null si esta en el aire
func _forma_bajo_jugador() -> CollisionShape2D:
	if not jugador.is_on_floor():
		return null
	for i in jugador.get_slide_collision_count():
		var c: KinematicCollision2D = jugador.get_slide_collision(i)
		if c.get_normal().y > -0.7:
			continue
		var cuerpo = c.get_collider()
		if cuerpo is CollisionObject2D:
			var id_forma: int = cuerpo.shape_find_owner(c.get_collider_shape_index())
			var nodo = cuerpo.shape_owner_get_owner(id_forma)
			if nodo is CollisionShape2D:
				return nodo
	return null


# =============================================================================
#  PARPADEO DE LOS ARCOS
# =============================================================================

## Cada arco (Fondo/Fondo2..Fondo5) parpadea por su cuenta: espera un rato y hace 2-4 parpadeos rapidos
func _iniciar_parpadeo_arcos() -> void:
	if not arcos_parpadean:
		return
	for nombre in ["Fondo2", "Fondo3", "Fondo4", "Fondo5"]:
		var arco := get_node_or_null("Fondo/" + nombre) as Sprite2D
		if arco != null:
			_parpadear(arco, arco.modulate.a, randf_range(0.0, parpadeo_intervalo_max))


func _parpadear(arco: Sprite2D, alfa: float, espera: float) -> void:
	if not is_instance_valid(arco):
		return
	var t := create_tween() # el tween es de este nodo: se detiene solo al cambiar de escena
	t.tween_interval(espera)
	for i in randi_range(2, 4):
		t.tween_property(arco, "modulate:a", alfa * parpadeo_alfa_minimo, 0.05)
		t.tween_property(arco, "modulate:a", alfa, 0.08)
	t.tween_callback(_parpadear.bind(arco, alfa, randf_range(parpadeo_intervalo_min, parpadeo_intervalo_max)))
