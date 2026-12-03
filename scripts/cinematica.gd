extends Control

const RUTA_PRIMERA_HABITACION: String = "res://escenas/Sala.tscn"
const DURACION_FADE_A_NEGRO_INICIAL: float = 0.5
const DURACION_FADE_IN_TITULO: float = 1.6
const DURACION_PERMANENCIA_TITULO: float = 2.8
const TIEMPO_MINIMO_PARA_SALTAR: float = 1.0
const DURACION_FADE_OUT_TITULO: float = 1.6

@export var imagenes: Array[Texture2D]
@export var tiempos: Array[float]
@export var textos: Array[String]

@onready var pantalla_titulo: Control = $PantallaTituloCapitulo
@onready var fondo_negro_titulo: ColorRect = $PantallaTituloCapitulo/FondoNegroTitulo
@onready var imagen_titulo: TextureRect = $PantallaTituloCapitulo/ImagenTituloCapitulo
@onready var audio_intro: AudioStreamPlayer = $AudioStreamPlayer

var imagen_actual: int = 0
var _en_titulo_capitulo: bool = false
var _puede_saltar_titulo: bool = false
var _salto_titulo_solicitado: bool = false


func _ready() -> void:
	pantalla_titulo.visible = false
	fondo_negro_titulo.modulate.a = 0.0
	imagen_titulo.modulate.a = 0.0
	if imagenes.size() > 0:
		mostrar_imagen(0)


func mostrar_imagen(indice: int) -> void:
	$Pantalla.texture = imagenes[indice]

	# 1. Revisamos si esta imagen tiene algún pensamiento asignado
	if indice < textos.size() and textos[indice] != "":
		CajaDialogo.mostrar_dialogo(textos[indice])
	else:
		CajaDialogo.hide()

	# 2. Configuramos el tiempo de esta imagen
	if indice < tiempos.size() and tiempos[indice] > 0:
		$Timer.wait_time = tiempos[indice]
	else:
		$Timer.wait_time = 3.0

	$Timer.start()


func _on_timer_timeout() -> void:
	if _en_titulo_capitulo:
		return

	imagen_actual += 1

	if imagen_actual < imagenes.size():
		mostrar_imagen(imagen_actual)
	else:
		$Timer.stop()
		_mostrar_pantalla_titulo_capitulo()


func _mostrar_pantalla_titulo_capitulo() -> void:
	if _en_titulo_capitulo:
		return
	_en_titulo_capitulo = true
	_puede_saltar_titulo = false
	_salto_titulo_solicitado = false
	Global.bloqueando_menu_inventario = true

	if is_instance_valid(CajaDialogo):
		CajaDialogo.visible = false
		CajaDialogo.set_process_unhandled_input(false)

	# 1. Transición suave a negro puro desde la última toma de despertando
	fondo_negro_titulo.color = Color(0, 0, 0, 1)
	fondo_negro_titulo.modulate.a = 0.0
	imagen_titulo.modulate.a = 0.0
	pantalla_titulo.visible = true

	var tw_negro: Tween = create_tween()
	tw_negro.set_parallel(true)
	tw_negro.tween_property(fondo_negro_titulo, "modulate:a", 1.0, DURACION_FADE_A_NEGRO_INICIAL).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if is_instance_valid(audio_intro) and audio_intro.playing:
		tw_negro.tween_property(audio_intro, "volume_db", -45.0, DURACION_FADE_A_NEGRO_INICIAL)
	await tw_negro.finished
	if not is_inside_tree():
		return

	if is_instance_valid(audio_intro) and audio_intro.playing:
		audio_intro.stop()

	await get_tree().create_timer(0.2).timeout
	if not is_inside_tree():
		return

	# 2. Entrada de capitulo1_titulo.jpg difuminándose desde negro puro (1.6s)
	var tw_entrada: Tween = create_tween()
	tw_entrada.tween_property(imagen_titulo, "modulate:a", 1.0, DURACION_FADE_IN_TITULO).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw_entrada.finished
	if not is_inside_tree():
		return

	# 3. Permanencia (2.8s, con salto opcional tras 1.0s mediante ui_accept / interactuar / clic)
	var tiempo_visible: float = 0.0
	while tiempo_visible < DURACION_PERMANENCIA_TITULO and is_inside_tree():
		if tiempo_visible >= TIEMPO_MINIMO_PARA_SALTAR:
			_puede_saltar_titulo = true
			if _salto_titulo_solicitado:
				break
		await get_tree().process_frame
		tiempo_visible += get_process_delta_time()

	_puede_saltar_titulo = false
	_salto_titulo_solicitado = false
	if not is_inside_tree():
		return

	# 4. Salida degradándose hacia negro puro (1.6s)
	var tw_salida: Tween = create_tween()
	tw_salida.tween_property(imagen_titulo, "modulate:a", 0.0, DURACION_FADE_OUT_TITULO).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw_salida.finished
	if not is_inside_tree():
		return

	await get_tree().create_timer(0.15).timeout
	if not is_inside_tree():
		return

	Global.bloqueando_menu_inventario = false
	get_tree().change_scene_to_file(RUTA_PRIMERA_HABITACION)


func _input(event: InputEvent) -> void:
	if not _en_titulo_capitulo or get_tree().paused:
		return
	if not _puede_saltar_titulo:
		return

	var es_avance: bool = (
		event.is_action_pressed("ui_accept", false)
		or event.is_action_pressed("interactuar", false)
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	)
	if es_avance:
		get_viewport().set_input_as_handled()
		_salto_titulo_solicitado = true


func _exit_tree() -> void:
	if _en_titulo_capitulo:
		Global.bloqueando_menu_inventario = false
