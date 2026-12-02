extends Node

signal digito_recibido(digito: int)

const PUERTO := 4242

var udp := PacketPeerUDP.new()
var dedos_en_vivo := -1

func _ready():
	var err = udp.bind(PUERTO, "127.0.0.1")
	if err != OK:
		push_error("No se pudo abrir el puerto UDP %d" % PUERTO)

func _process(_delta):
	while udp.get_available_packet_count() > 0:
		var mensaje = udp.get_packet().get_string_from_utf8()
		var partes = mensaje.split(",")
		if partes.size() != 2:
			continue

		if partes[0] == "live":
			dedos_en_vivo = int(partes[1])
		elif partes[0] == "digit":
			digito_recibido.emit(int(partes[1]))
