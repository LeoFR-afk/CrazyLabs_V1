extends Node
## EFECTOS DE SONIDO (autoload "Sfx"). Se usa desde cualquier script asi:
##
##   Sfx.reproducir(&"salto")          # suena una vez (desde "inicio" hasta "fin")
##   Sfx.mantener(&"caminar")          # para sonidos en bucle: si ya suena no hace nada
##   Sfx.detener(&"caminar")           # lo corta (opcional: Sfx.detener(&"temblor", 0.3) = con fundido)
##   Sfx.detener_todo()                # corta todos (se usa al cambiar de escena)
##
## CADA EFECTO TIENE DOS VARIABLES para decidir en que segundo del audio empieza y termina:
##   <nombre>_inicio  -> segundo del archivo donde empieza a sonar
##   <nombre>_fin     -> segundo del archivo donde se corta (0 = hasta el final del audio)
## Se editan en el Inspector: Proyecto > Configuracion > Autoload > clic en Sfx.tscn (abrir escena),
## o abriendo res://SONIDO/Sfx.tscn y seleccionando el nodo "Sfx".
## Tambien tiene <nombre>_volumen_db por si un efecto suena muy fuerte o muy bajo.
##
## Los efectos "caminar" y "escalar" estan en BUCLE: al llegar a "fin" vuelven a "inicio".

# --------------------------------------------------------------------------- Caminar (bucle)
@export_group("Caminar")
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var caminar_inicio: float = 0.5
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var caminar_fin: float = 5.5
@export_range(-60.0, 24.0, 0.1, "suffix:dB") var caminar_volumen_db: float = 6.0

# --------------------------------------------------------------------------- Salto
@export_group("Salto")
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var salto_inicio: float = 0.0
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var salto_fin: float = 0.35
@export_range(-60.0, 24.0, 0.1, "suffix:dB") var salto_volumen_db: float = 0.0

# --------------------------------------------------------------------------- Escalar (bucle)
@export_group("Escalar")
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var escalar_inicio: float = 0.25
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var escalar_fin: float = 4.5
@export_range(-60.0, 24.0, 0.1, "suffix:dB") var escalar_volumen_db: float = 0.0

# --------------------------------------------------------------------------- Reparar (animacion FIX, dura 1.6 s)
@export_group("Reparar")
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var reparar_inicio: float = 0.75
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var reparar_fin: float = 2.35
@export_range(-60.0, 24.0, 0.1, "suffix:dB") var reparar_volumen_db: float = 0.0

# --------------------------------------------------------------------------- Temblor (camara temblando, ~2.8 s)
@export_group("Temblor")
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var temblor_inicio: float = 0.75
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var temblor_fin: float = 3.5
@export_range(-60.0, 24.0, 0.1, "suffix:dB") var temblor_volumen_db: float = -6.0

# --------------------------------------------------------------------------- Ventila (al entrar a la ventila)
@export_group("Ventila")
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var ventila_inicio: float = 0.0
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var ventila_fin: float = 2.0
@export_range(-60.0, 24.0, 0.1, "suffix:dB") var ventila_volumen_db: float = 0.0

# --------------------------------------------------------------------------- Dentro de la ventila (pantalla en negro)
@export_group("Dentro de la ventila")
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var dentro_ventila_inicio: float = 1.5
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var dentro_ventila_fin: float = 6.0
@export_range(-60.0, 24.0, 0.1, "suffix:dB") var dentro_ventila_volumen_db: float = 0.0

# --------------------------------------------------------------------------- Panel (al abrir un panel / minijuego)
@export_group("Panel")
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var panel_inicio: float = 0.1
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var panel_fin: float = 1.9
@export_range(-60.0, 24.0, 0.1, "suffix:dB") var panel_volumen_db: float = 0.0

# --------------------------------------------------------------------------- Click de panel (botones, teclas, interruptores)
@export_group("Click de panel")
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var click_panel_inicio: float = 0.0
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var click_panel_fin: float = 0.25
@export_range(-60.0, 24.0, 0.1, "suffix:dB") var click_panel_volumen_db: float = 0.0

# --------------------------------------------------------------------------- Error (codigo/respuesta incorrecta, puerta bloqueada...)
@export_group("Error")
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var error_inicio: float = 0.0
@export_range(0.0, 600.0, 0.01, "or_greater", "suffix:s") var error_fin: float = 0.7
@export_range(-60.0, 24.0, 0.1, "suffix:dB") var error_volumen_db: float = 0.0


const SONIDOS: Dictionary = {
	&"caminar": preload("res://SONIDO/EFECTOS_DE_SONIDO/Caminar.mp3"),
	&"salto": preload("res://SONIDO/EFECTOS_DE_SONIDO/Salto.mp3"),
	&"escalar": preload("res://SONIDO/EFECTOS_DE_SONIDO/Escalar.mp3"),
	&"reparar": preload("res://SONIDO/EFECTOS_DE_SONIDO/Reparar.mp3"),
	&"temblor": preload("res://SONIDO/EFECTOS_DE_SONIDO/Temblor.mp3"),
	&"ventila": preload("res://SONIDO/EFECTOS_DE_SONIDO/Ventila.mp3"),
	&"dentro_ventila": preload("res://SONIDO/EFECTOS_DE_SONIDO/DentroDeventilacion.mp3"),
	&"panel": preload("res://SONIDO/EFECTOS_DE_SONIDO/Panel.mp3"),
	&"click_panel": preload("res://SONIDO/EFECTOS_DE_SONIDO/ClickPanel.mp3"),
	&"error": preload("res://SONIDO/EFECTOS_DE_SONIDO/Error.mp3"),
}

## Efectos que se repiten al llegar a "fin"
const EN_BUCLE: Array[StringName] = [&"caminar", &"escalar"]

## Fundido de salida (segundos) al llegar a "fin", para que el corte no suene seco
const FUNDIDO_FINAL: float = 0.06

var _jugadores: Dictionary = {}   # nombre -> AudioStreamPlayer
var _restante: Dictionary = {}    # nombre -> segundos que le quedan hasta "fin" (solo los que suenan)
var _volumen: Dictionary = {}     # nombre -> volumen base en dB
var _fundidos: Dictionary = {}    # nombre -> Tween de un detener() con fundido


func _ready() -> void:
	# Sigue funcionando con el juego en pausa (el click del menu de pausa tiene que sonar)
	process_mode = Node.PROCESS_MODE_ALWAYS
	for nombre: StringName in SONIDOS:
		var p := AudioStreamPlayer.new()
		p.name = String(nombre)
		p.stream = SONIDOS[nombre]
		add_child(p)
		_jugadores[nombre] = p


func _process(delta: float) -> void:
	var en_pausa: bool = get_tree().paused
	for nombre: StringName in _restante.keys():
		var p: AudioStreamPlayer = _jugadores[nombre]
		var bucle: bool = EN_BUCLE.has(nombre)
		# Los sonidos en bucle (pasos, escalar) se silencian mientras el juego esta en pausa
		if bucle:
			p.stream_paused = en_pausa
			if en_pausa:
				continue
		if not p.playing:
			_restante.erase(nombre)
			continue
		_restante[nombre] -= delta
		var resta: float = _restante[nombre]
		if resta <= 0.0:
			if bucle:
				_iniciar(nombre)   # vuelve a "inicio"
			else:
				p.stop()
				p.volume_db = _volumen[nombre]
				_restante.erase(nombre)
		elif resta < FUNDIDO_FINAL:
			p.volume_db = _volumen[nombre] + linear_to_db(maxf(resta / FUNDIDO_FINAL, 0.001))


# =============================================================================
#  API
# =============================================================================

## Suena el efecto desde su "inicio" hasta su "fin" (si ya sonaba, lo reinicia)
func reproducir(nombre: StringName) -> void:
	if not _jugadores.has(nombre):
		push_warning("Sfx: no existe el efecto '%s'" % nombre)
		return
	_iniciar(nombre)


## Para llamarlo cada frame: arranca el efecto solo si todavia no esta sonando
func mantener(nombre: StringName) -> void:
	if _restante.has(nombre) and (_jugadores[nombre] as AudioStreamPlayer).playing:
		return
	reproducir(nombre)


## Corta el efecto. Con "desvanecer" > 0 baja el volumen durante esos segundos antes de cortar
func detener(nombre: StringName, desvanecer: float = 0.0) -> void:
	if not _restante.has(nombre):
		return
	var p: AudioStreamPlayer = _jugadores[nombre]
	_restante.erase(nombre)
	if desvanecer > 0.0 and p.playing:
		var t := create_tween()
		t.tween_property(p, "volume_db", -60.0, desvanecer)
		t.tween_callback(p.stop)
		_fundidos[nombre] = t
	else:
		p.stop()
		p.volume_db = _volumen[nombre]


func detener_todo() -> void:
	for nombre: StringName in _restante.keys():
		detener(nombre)


func esta_sonando(nombre: StringName) -> bool:
	return _restante.has(nombre)


# =============================================================================
#  INTERNO
# =============================================================================

func _iniciar(nombre: StringName) -> void:
	var p: AudioStreamPlayer = _jugadores[nombre]
	var largo: float = p.stream.get_length()
	var inicio: float = clampf(float(get(String(nombre) + "_inicio")), 0.0, largo)
	var fin: float = float(get(String(nombre) + "_fin"))
	if fin <= inicio or fin > largo:
		fin = largo   # fin en 0 (o mal puesto) = hasta el final del audio
	if _fundidos.has(nombre):
		(_fundidos[nombre] as Tween).kill()
		_fundidos.erase(nombre)
	_volumen[nombre] = float(get(String(nombre) + "_volumen_db"))
	p.volume_db = _volumen[nombre]
	p.stream_paused = false
	p.play(inicio)
	_restante[nombre] = fin - inicio
