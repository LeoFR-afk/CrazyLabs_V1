
import os
import sys
import time
import math
import socket
import os, sys
# sys.stdout = sys.stderr = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "log_manos.txt"), "w", buffering=1)
import cv2
import mediapipe as mp

BaseOptions = mp.tasks.BaseOptions
HandLandmarker = mp.tasks.vision.HandLandmarker
HandLandmarkerOptions = mp.tasks.vision.HandLandmarkerOptions
VisionRunningMode = mp.tasks.vision.RunningMode

RUTA_MODELO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "hand_landmarker.task")

# Comunicacion con Godot (UDP local)
GODOT = ("127.0.0.1", 4242)
sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)

# Segundos que hay que mantener un numero para confirmarlo
TIEMPO_CONFIRMAR = 1.5

# Conexiones entre puntos para dibujar la mano
CONEXIONES = [
    (0, 1), (1, 2), (2, 3), (3, 4),
    (0, 5), (5, 6), (6, 7), (7, 8),
    (5, 9), (9, 10), (10, 11), (11, 12),
    (9, 13), (13, 14), (14, 15), (15, 16),
    (13, 17), (17, 18), (18, 19), (19, 20),
    (0, 17),
]

PUNTAS = [8, 12, 16, 20]
ARTICULACIONES = [6, 10, 14, 18]


def enviar(tipo, valor):
    """Manda un mensaje a Godot con el formato 'tipo,valor'."""
    try:
        sock.sendto(f"{tipo},{valor}".encode(), GODOT)
    except OSError:
        pass


def distancia(a, b):
    return math.hypot(a.x - b.x, a.y - b.y)


def contar_dedos(puntos):
    """Devuelve cuantos dedos estan arriba en una mano."""
    dedos = 0

    # Indice, medio, anular y menique
    for punta, articulacion in zip(PUNTAS, ARTICULACIONES):
        if distancia(puntos[punta], puntos[0]) > distancia(puntos[articulacion], puntos[0]):
            dedos += 1

    # Pulgar
    if distancia(puntos[4], puntos[17]) > distancia(puntos[3], puntos[17]):
        dedos += 1

    return dedos


def dibujar_mano(frame, puntos):
    alto, ancho = frame.shape[:2]
    coords = [(int(p.x * ancho), int(p.y * alto)) for p in puntos]

    for a, b in CONEXIONES:
        cv2.line(frame, coords[a], coords[b], (0, 255, 0), 2)

    for c in coords:
        cv2.circle(frame, c, 5, (0, 0, 255), -1)


def abrir_camara():
    """Prueba varios indices y metodos hasta encontrar una camara que entregue imagen."""
    metodos = [
        (cv2.CAP_MSMF, "MSMF"),
        (cv2.CAP_DSHOW, "DSHOW"),
        (cv2.CAP_ANY, "ANY")
    ]

    for indice in (0, 1, 2):
        for backend, nombre in metodos:
            print(f"[Manos] probando camara {indice} con {nombre}...")

            cam = cv2.VideoCapture(indice, backend)

            if cam.isOpened():
                ok, _ = cam.read()

                if ok:
                    print(f"[Manos] camara lista: indice {indice}, metodo {nombre}")
                    return cam

            cam.release()

    return None


print("[Manos] iniciando...")

if not os.path.exists(RUTA_MODELO):
    print(f"[Manos] ERROR: no existe el modelo en {RUTA_MODELO}")
    sys.exit(1)

camera = abrir_camara()

if camera is None:
    print("[Manos] ERROR: no se pudo abrir ninguna camara.")
    print("        Cierra otros programas que usen la camara (Zoom, Teams, otra ventana de Python).")
    sys.exit(1)

options = HandLandmarkerOptions(
    base_options=BaseOptions(model_asset_path=RUTA_MODELO),
    running_mode=VisionRunningMode.VIDEO,
    num_hands=2,
)

inicio = time.time()

# Estado de la captura de digitos
candidato = None
inicio_candidato = 0.0
listo = True
ultimo_digito = None
codigo_capturado = ""

try:
    with HandLandmarker.create_from_options(options) as detector:
        print("[Manos] modelo cargado. ESC para salir.")

        while True:
            ok, frame = camera.read()

            if not ok:
                print("[Manos] ERROR: la camara dejo de entregar imagen.")
                break

            frame = cv2.flip(frame, 1)
            rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
            imagen = mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb)

            timestamp_ms = int((time.time() - inicio) * 1000)
            resultado = detector.detect_for_video(imagen, timestamp_ms)

            total = 0

            for puntos in resultado.hand_landmarks:
                total += contar_dedos(puntos)

                # Dibujo de las manos (no se muestra porque la ventana esta desactivada)
                dibujar_mano(frame, puntos)

            ahora = time.time()
            hay_mano = len(resultado.hand_landmarks) > 0

            # Numero en vivo para Godot (-1 si no hay mano)
            enviar("live", total if hay_mano else -1)

            # Volver a capturar cuando baja la mano o cambia de numero
            if not hay_mano:
                listo = True
                candidato = None

            elif not listo and total != ultimo_digito:
                listo = True

            # Confirmar el digito si lo mantiene el tiempo suficiente
            progreso = 0.0

            if hay_mano and listo and total <= 9:
                if total != candidato:
                    candidato = total
                    inicio_candidato = ahora

                progreso = min((ahora - inicio_candidato) / TIEMPO_CONFIRMAR, 1.0)

                if progreso >= 1.0:
                    enviar("digit", total)

                    print(f"[Manos] digito confirmado: {total}")

                    ultimo_digito = total
                    codigo_capturado += str(total)
                    listo = False
                    candidato = None

            else:
                candidato = None

            # Interfaz de la camara (comentada para evitar que aparezca la ventana)

            # cv2.putText(frame, f"MANOS: {len(resultado.hand_landmarks)}", (20, 40),
            #             cv2.FONT_HERSHEY_SIMPLEX, 1, (0, 255, 0), 2)

            # cv2.putText(frame, f"NUMERO: {total}", (20, 110),
            #             cv2.FONT_HERSHEY_SIMPLEX, 2, (255, 255, 0), 4)

            # cv2.putText(frame, f"CODIGO: {codigo_capturado}", (20, 190),
            #             cv2.FONT_HERSHEY_SIMPLEX, 1, (255, 255, 255), 2)

            # if progreso > 0:
            #     cv2.rectangle(frame, (20, 130), (20 + int(200 * progreso), 150), (0, 255, 0), -1)
            #     cv2.rectangle(frame, (20, 130), (220, 150), (255, 255, 255), 2)

            # Ventana de visualizacion desactivada
            # cv2.imshow("Contador de dedos", frame)

            # Mantener lectura del teclado sin mostrar la ventana
            # tecla = cv2.waitKey(1) & 0xFF
            # if tecla == 27:
            #     break
            # elif tecla == ord("r"):
            #     codigo_capturado = ""

finally:
    camera.release()
    cv2.destroyAllWindows()
    print("[Manos] Contador finalizado")
