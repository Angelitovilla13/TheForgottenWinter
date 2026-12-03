extends Node2D

const OBJETOS_CUARTO_HERMANA := {
	"mesita_noche": {
		"area": ^"AreaMesitaNoche",
		"textura": preload("res://assets/objetos/fotohermanascuartohermana.webp"),
	},
	"cama_conejo": {
		"area": ^"AreaCamaConejo",
		"textura": preload("res://assets/objetos/conejocuartohermana.webp"),
	},
	"espejo": {
		"area": ^"AreaEspejo",
		"textura": preload("res://assets/objetos/espejocuartohermana.webp"),
	},
	"escritorio": {
		"area": ^"AreaEscritorio",
		"textura": preload("res://assets/objetos/cajoncuartohermana.png"),
	},
	"baul": {
		"area": ^"AreaBaul",
		"textura": preload("res://assets/objetos/objetosbaul.jpg"),
	},
}

const RUTA_ICONO_NOTA_CAJON := "res://assets/objetos/notacajoncuartohermana.png"
const RUTA_IMAGEN_NOTA_PISTAS := "res://assets/objetos/notapistas.webp"
const MODULATE_NOTA_NORMAL := Color(0.92, 0.80, 0.66, 1.0)
const MODULATE_NOTA_HOVER := Color(1.0, 0.95, 0.85, 1.0)

const DIALOGOS_ESPEJO: Array[String] = [
	"Sherlyn: ¿Qué es esto?",
	"Sherlyn: ¿Quién es... Sofía?",
]

const DIALOGOS_ESCRITORIO: Array[String] = [
	"Sherlyn: Está cerrado, ¿por qué?",
	"Sherlyn: Necesito abrirlo.",
]

const DIALOGOS_NOTA_PISTAS: Array[String] = [
	"Sherlyn: Son las instrucciones para abrir el...",
	"Sherlyn: Ya veo.",
]

const DIALOGOS_BAUL_SIN_PISTAS: Array[String] = [
	"Sherlyn: Tiene un candado de combinación de cuatro dígitos.",
	"Sherlyn: ¿Cuál podría ser?... Me pregunto si dejó alguna pista en el cuarto.",
]

const DIALOGOS_BAUL_CON_PISTAS: Array[String] = [
	"Sherlyn: Debería revisar las pistas de la nota.",
	"Sherlyn: Primeros dos: el número de la sala... tercero: guardianes de orejas largas... cuarto: los fármacos de mamá.",
]

const DIALOGOS_CLIMAX_BAUL: Array[String] = [
	"Sherlyn: Espera... ¿qué?",
	"Sherlyn: ¿'Otro episodio'?... ¿Habla de mamá... o me está culpando a mí?",
	"Sherlyn: ¿Se fue?",
	"Sherlyn: ¿Quién es esa otra niña en nuestra foto?... ¿Y por qué tenía oculto todo esto?",
	"Sherlyn: Tengo que ir a encontrarla... Se fue a la parroquia. Necesito traerla de regreso.",
]

@onready var area_salida_pasillo: Area2D = $AreaSalidaPasillo
@onready var mascara_nieve: Polygon2D = $MascaraNieve
@onready var nieve: GPUParticles2D = $MascaraNieve/Nieve
@onready var inspeccion_ui: CanvasLayer = $InspeccionCuartoHermana
@onready var imagen_inspeccion: TextureRect = $InspeccionCuartoHermana/ImagenInspeccion
@onready var luz_lampara_conejo: TextureRect = $InspeccionCuartoHermana/ContenedorBrilloConejo/AreaRelativaConejo/LuzLamparaConejo
@onready var vineta_mareo: ColorRect = $InspeccionCuartoHermana/VinetaMareo
@onready var boton_nota_cajon: TextureButton = $InspeccionCuartoHermana/ContenedorNotaCajon/AreaRelativaCajon/BotonNotaCajon
@onready var vista_nota_pistas: Control = $InspeccionCuartoHermana/VistaNotaPistas
@onready var escena_candado: CanvasLayer = $EscenaCandado
@onready var vista_baul_abierto: CanvasLayer = $VistaBaulAbierto
@onready var sonido_vertigo: AudioStreamPlayer = $SonidoVertigo
@onready var sonido_pitido: AudioStreamPlayer = $SonidoPitido
@onready var sonido_cajon_cerrado: AudioStreamPlayer = $SonidoCajonCerrado
@onready var sonido_cajon_forzado: AudioStreamPlayer = $SonidoCajonForzado
@onready var sonido_desliz_cajon: AudioStreamPlayer = $SonidoDeslizCajon

var puede_salir: bool = false
var cambiando_escena: bool = false
var _esperando_salida_inicial: bool = false

var examinando_objeto: bool = false
var puede_interactuar: bool = true
var _areas_cercanas: Array[String] = []
var _objeto_actual: String = ""
var _objeto_inspeccionado: String = ""
var _en_secuencia_mareo: bool = false
var _esperando_mareo_espejo: bool = false
var _en_secuencia_cajon: bool = false
var _esperando_forzar_cajon: bool = false
var _en_candado_baul: bool = false
var _en_vista_baul: bool = false
var _en_climax_baul: bool = false
var _esperando_fin_climax: bool = false
var _esperando_abrir_candado: bool = false
var _leyendo_nota_pistas: bool = false
var _volumen_desliz_original: float = 0.0
var _tween_pitido: Tween = null
var _tween_conejo: Tween = null
var _tween_desliz: Tween = null


func _ready() -> void:
	$Jugador.position = Vector2(885, 405)
	$Jugador/Animacion.flip_h = true
	if Global.punto_spawn == "desde_pasillo":
		Global.punto_spawn = ""

	inspeccion_ui.visible = false
	_actualizar_nieve_exterior()
	AmbienteGlobal.aplicar_oscuridad_escena(self, 0.0)
	luz_lampara_conejo.visible = false
	vineta_mareo.modulate.a = 0.0
	boton_nota_cajon.visible = false
	boton_nota_cajon.modulate = MODULATE_NOTA_NORMAL
	vista_nota_pistas.visible = false
	_volumen_desliz_original = sonido_desliz_cajon.volume_db

	boton_nota_cajon.pressed.connect(_on_boton_nota_cajon_pressed)
	boton_nota_cajon.mouse_entered.connect(_on_boton_nota_cajon_mouse_entered)
	boton_nota_cajon.mouse_exited.connect(_on_boton_nota_cajon_mouse_exited)

	if not escena_candado.desbloqueado.is_connected(_on_candado_desbloqueado):
		escena_candado.desbloqueado.connect(_on_candado_desbloqueado)
	if not escena_candado.cerrado.is_connected(_on_candado_cerrado):
		escena_candado.cerrado.connect(_on_candado_cerrado)
	if not vista_baul_abierto.cerrado.is_connected(_on_baul_cerrado):
		vista_baul_abierto.cerrado.connect(_on_baul_cerrado)

	for id_objeto in OBJETOS_CUARTO_HERMANA.keys():
		var area: Area2D = get_node(OBJETOS_CUARTO_HERMANA[id_objeto]["area"])
		area.get_node("Line2D").visible = false
		area.body_entered.connect(_on_objeto_body_entered.bind(id_objeto))
		area.body_exited.connect(_on_objeto_body_exited.bind(id_objeto))

	if not CajaDialogo.secuencia_terminada.is_connected(_on_dialogo_terminado):
		CajaDialogo.secuencia_terminada.connect(_on_dialogo_terminado)

	area_salida_pasillo.body_entered.connect(_on_area_salida_pasillo_body_entered)
	area_salida_pasillo.body_exited.connect(_on_area_salida_pasillo_body_exited)

	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree():
		return
	if area_salida_pasillo.overlaps_body($Jugador):
		_esperando_salida_inicial = true
	else:
		puede_salir = true


func _process(_delta: float) -> void:
	if _areas_cercanas.size() > 1 and not examinando_objeto and not CajaDialogo.visible and not _en_candado_baul and not _en_vista_baul and not _en_climax_baul:
		_actualizar_resaltado()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or CajaDialogo.visible or not puede_interactuar or _en_secuencia_mareo or _en_secuencia_cajon or _en_candado_baul or _en_vista_baul or _en_climax_baul:
		return

	var presiono_interaccion: bool = event.is_action_pressed("interactuar") or event.is_action_pressed("ui_accept")
	var presiono_cancelar: bool = event.is_action_pressed("ui_cancel")

	if examinando_objeto:
		if _leyendo_nota_pistas:
			var hizo_clic: bool = event is InputEventMouseButton and event.pressed and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT)
			if presiono_interaccion or presiono_cancelar or hizo_clic:
				get_viewport().set_input_as_handled()
				_cerrar_vista_nota_pistas()
			return
		if _objeto_inspeccionado == "escritorio" and boton_nota_cajon.visible and presiono_interaccion:
			get_viewport().set_input_as_handled()
			_abrir_vista_nota_pistas()
			return
		if presiono_interaccion or presiono_cancelar:
			get_viewport().set_input_as_handled()
			_cerrar_inspeccion()
		return

	if presiono_interaccion and _objeto_actual != "":
		get_viewport().set_input_as_handled()
		if _objeto_actual == "escritorio":
			_interactuar_escritorio()
		elif _objeto_actual == "baul":
			_interactuar_baul()
		else:
			_abrir_inspeccion(_objeto_actual)


func _on_objeto_body_entered(body: Node2D, id_objeto: String) -> void:
	if body.name == "Jugador":
		if not _areas_cercanas.has(id_objeto):
			_areas_cercanas.append(id_objeto)
		_actualizar_resaltado()


func _on_objeto_body_exited(body: Node2D, id_objeto: String) -> void:
	if body.name == "Jugador":
		_areas_cercanas.erase(id_objeto)
		_actualizar_resaltado()


func _puede_interactuar_objeto(id_objeto: String) -> bool:
	if Global.busqueda_deshabilitada():
		return id_objeto == "baul"
	return true


func _obtener_objeto_mas_cercano() -> String:
	if _areas_cercanas.is_empty():
		return ""
	var pos_jugador: Vector2 = $Jugador/CollisionShape2D.global_position
	var mejor_id := ""
	var mejor_dist := INF
	for id_objeto in _areas_cercanas:
		if not _puede_interactuar_objeto(id_objeto):
			continue
		var area: Area2D = get_node(OBJETOS_CUARTO_HERMANA[id_objeto]["area"])
		var dist := pos_jugador.distance_squared_to(area.get_node("CollisionShape2D").global_position)
		if dist < mejor_dist:
			mejor_dist = dist
			mejor_id = id_objeto
	return mejor_id


func _actualizar_resaltado() -> void:
	_objeto_actual = _obtener_objeto_mas_cercano()
	var mostrar := not examinando_objeto and not CajaDialogo.visible and not _en_candado_baul and not _en_vista_baul and not _en_climax_baul
	for id_objeto in OBJETOS_CUARTO_HERMANA.keys():
		var area: Area2D = get_node(OBJETOS_CUARTO_HERMANA[id_objeto]["area"])
		area.get_node("Line2D").visible = mostrar and _puede_interactuar_objeto(id_objeto) and (id_objeto == _objeto_actual)


func _bloquear_jugador() -> void:
	$Jugador.set_physics_process(false)
	$Jugador.velocity = Vector2.ZERO
	$Jugador/Animacion.play("idle")
	if $Jugador/AudioPasos.playing and not $Jugador/AudioPasos.stream_paused:
		$Jugador/AudioPasos.stream_paused = true


func _abrir_inspeccion(id_objeto: String) -> void:
	if not _puede_interactuar_objeto(id_objeto):
		return
	examinando_objeto = true
	puede_interactuar = false
	_objeto_inspeccionado = id_objeto
	Global.bloqueando_menu_inventario = true
	_actualizar_resaltado()
	_bloquear_jugador()

	imagen_inspeccion.position = Vector2.ZERO
	imagen_inspeccion.scale = Vector2.ONE
	imagen_inspeccion.texture = OBJETOS_CUARTO_HERMANA[id_objeto]["textura"]
	vineta_mareo.modulate.a = 0.0
	vista_nota_pistas.visible = false
	_leyendo_nota_pistas = false
	boton_nota_cajon.modulate = MODULATE_NOTA_NORMAL
	boton_nota_cajon.visible = (id_objeto == "escritorio") and not Global.tiene_objeto("nota_pistas_baul")
	_detener_parpadeo_conejo()

	if id_objeto == "cama_conejo":
		luz_lampara_conejo.visible = true
		_iniciar_parpadeo_conejo()

	inspeccion_ui.visible = true

	match id_objeto:
		"mesita_noche":
			CajaDialogo.mostrar_dialogo("Sherlyn: ¿Cuánto tiempo lleva parado este reloj? Si ella estuvo aquí hace poco...")
		"cama_conejo":
			CajaDialogo.mostrar_dialogo("Sherlyn: La cama está perfectamente tendida, puedo sentir el polvo, huele a encierro.")
		"espejo":
			_esperando_mareo_espejo = not Global.espejo_mareo_visto
			CajaDialogo.mostrar_secuencia(DIALOGOS_ESPEJO)

	_liberar_rebote()


func _cerrar_inspeccion() -> void:
	if _en_secuencia_mareo or _en_secuencia_cajon:
		return
	puede_interactuar = false
	_detener_parpadeo_conejo()
	boton_nota_cajon.visible = false
	vista_nota_pistas.visible = false
	_leyendo_nota_pistas = false
	_objeto_inspeccionado = ""
	_esperando_mareo_espejo = false
	imagen_inspeccion.position = Vector2.ZERO
	imagen_inspeccion.scale = Vector2.ONE
	vineta_mareo.modulate.a = 0.0
	inspeccion_ui.visible = false
	Global.bloqueando_menu_inventario = false
	$Jugador.set_physics_process(true)
	examinando_objeto = false
	_actualizar_resaltado()
	_liberar_rebote()


func _interactuar_escritorio() -> void:
	if not _puede_interactuar_objeto("escritorio"):
		return
	if Global.cajon_hermana_abierto:
		_abrir_inspeccion("escritorio")
		return

	if Global.tiene_objeto("palanca_doble"):
		puede_interactuar = false
		_en_secuencia_cajon = true
		_esperando_forzar_cajon = true
		Global.bloqueando_menu_inventario = true
		_bloquear_jugador()
		CajaDialogo.mostrar_dialogo("Sherlyn: Veremos si esta palanca funciona.")
		_actualizar_resaltado()
		_liberar_rebote()
		return

	puede_interactuar = false
	_bloquear_jugador()
	sonido_cajon_cerrado.play()
	Global.cajon_hermana_visto = true
	if not Global.tiene_objeto("palanca_doble"):
		Global.cambiar_pensamiento("El cajón del escritorio está cerrado... necesito alguna herramienta para hacer palanca y abrirlo.")
	CajaDialogo.mostrar_secuencia(DIALOGOS_ESCRITORIO)
	_actualizar_resaltado()
	_liberar_rebote()


func _ejecutar_apertura_cajon() -> void:
	sonido_cajon_forzado.play()
	await sonido_cajon_forzado.finished
	if not is_inside_tree():
		return
	await _reproducir_desliz_cajon()
	if not is_inside_tree():
		return
	Global.cajon_hermana_abierto = true
	Global.marcar_objeto_usado("palanca_doble", "Ya usé esta palanca para forzar el cajón del escritorio.")
	_en_secuencia_cajon = false
	_abrir_inspeccion("escritorio")


func _reproducir_desliz_cajon() -> void:
	if _tween_desliz and _tween_desliz.is_valid():
		_tween_desliz.kill()
	sonido_desliz_cajon.stop()
	sonido_desliz_cajon.volume_db = _volumen_desliz_original
	var duracion_stream: float = sonido_desliz_cajon.stream.get_length() if sonido_desliz_cajon.stream != null else 0.25
	var duracion_util: float = max(0.25, duracion_stream - 6.0)
	var duracion_fade: float = min(0.15, duracion_util * 0.5)
	var espera_antes_fade: float = max(0.0, duracion_util - duracion_fade)
	sonido_desliz_cajon.play()
	_tween_desliz = create_tween()
	if espera_antes_fade > 0.0:
		_tween_desliz.tween_interval(espera_antes_fade)
	_tween_desliz.tween_property(sonido_desliz_cajon, "volume_db", -45.0, duracion_fade)
	_tween_desliz.tween_callback(func():
		if is_instance_valid(sonido_desliz_cajon):
			sonido_desliz_cajon.stop()
			sonido_desliz_cajon.volume_db = _volumen_desliz_original
	)
	await _tween_desliz.finished


func _abrir_vista_nota_pistas() -> void:
	if not boton_nota_cajon.visible:
		return
	puede_interactuar = false
	boton_nota_cajon.visible = false
	boton_nota_cajon.modulate = MODULATE_NOTA_NORMAL
	_leyendo_nota_pistas = true
	vista_nota_pistas.visible = true
	AmbienteGlobal.activar_fase_tension()
	_liberar_rebote()


func _cerrar_vista_nota_pistas() -> void:
	puede_interactuar = false
	_leyendo_nota_pistas = false
	vista_nota_pistas.visible = false
	boton_nota_cajon.visible = false
	_objeto_inspeccionado = ""
	inspeccion_ui.visible = false
	Global.bloqueando_menu_inventario = false
	examinando_objeto = false

	if not Global.tiene_objeto("nota_pistas_baul"):
		Global.agregar_objeto(
			"nota_pistas_baul",
			"Nota con pistas",
			"Una nota escrita a mano que encontré en el escritorio. Presiona E o haz clic para volver a leerla.",
			RUTA_ICONO_NOTA_CAJON,
			RUTA_IMAGEN_NOTA_PISTAS
		)
		Global.cambiar_pensamiento("Con las pistas de la nota debería poder descubrir la combinación del baúl.")
		CajaDialogo.mostrar_secuencia(DIALOGOS_NOTA_PISTAS)
		_actualizar_resaltado()
		_liberar_rebote()
		return

	$Jugador.set_physics_process(true)
	_actualizar_resaltado()
	_liberar_rebote()


func _on_boton_nota_cajon_pressed() -> void:
	if not examinando_objeto or _objeto_inspeccionado != "escritorio" or _leyendo_nota_pistas or CajaDialogo.visible or not puede_interactuar:
		return
	_abrir_vista_nota_pistas()


func _on_boton_nota_cajon_mouse_entered() -> void:
	boton_nota_cajon.modulate = MODULATE_NOTA_HOVER


func _on_boton_nota_cajon_mouse_exited() -> void:
	boton_nota_cajon.modulate = MODULATE_NOTA_NORMAL


func _iniciar_parpadeo_conejo() -> void:
	_detener_parpadeo_conejo()
	luz_lampara_conejo.visible = true
	luz_lampara_conejo.modulate.a = 0.55
	_tween_conejo = create_tween()
	_tween_conejo.set_loops()
	var factor_parpadeo: float = 0.72 if Global.fase_tension_activa else 1.0
	_tween_conejo.tween_interval(randf_range(1.6 * factor_parpadeo, 3.2 * factor_parpadeo))
	_tween_conejo.tween_property(luz_lampara_conejo, "modulate:a", 0.14, 0.07)
	_tween_conejo.tween_property(luz_lampara_conejo, "modulate:a", 0.58, 0.08)
	_tween_conejo.tween_interval(0.06)
	_tween_conejo.tween_property(luz_lampara_conejo, "modulate:a", 0.22, 0.06)
	_tween_conejo.tween_property(luz_lampara_conejo, "modulate:a", 0.55, 0.09)


func _detener_parpadeo_conejo() -> void:
	if _tween_conejo and _tween_conejo.is_valid():
		_tween_conejo.kill()
	_tween_conejo = null
	luz_lampara_conejo.visible = false


func _disparar_mareo_espejo() -> void:
	_en_secuencia_mareo = true
	puede_interactuar = false
	Global.espejo_mareo_visto = true

	sonido_vertigo.play()
	_reproducir_pitido_con_fade()

	var tween_vineta := create_tween()
	tween_vineta.tween_property(vineta_mareo, "modulate:a", 0.75, 0.45)
	tween_vineta.tween_property(vineta_mareo, "modulate:a", 0.0, 1.05)

	var tiempo_transcurrido := 0.0
	var duracion_total := 1.5
	while tiempo_transcurrido < duracion_total:
		if not is_inside_tree():
			return
		var progreso := tiempo_transcurrido / duracion_total
		var intensidad := (1.0 - progreso) * 14.0
		imagen_inspeccion.position = Vector2(
			randf_range(-intensidad, intensidad),
			randf_range(-intensidad * 0.7, intensidad * 0.7)
		)
		var pulso := 1.0 + sin(progreso * PI) * 0.045
		imagen_inspeccion.scale = Vector2(pulso, pulso)
		await get_tree().create_timer(0.04).timeout
		tiempo_transcurrido += 0.04

	if not is_inside_tree():
		return
	imagen_inspeccion.position = Vector2.ZERO
	imagen_inspeccion.scale = Vector2.ONE
	vineta_mareo.modulate.a = 0.0
	_en_secuencia_mareo = false
	CajaDialogo.mostrar_dialogo("Sherlyn: Ahg... me punzó la cabeza...")
	_liberar_rebote()


func _reproducir_pitido_con_fade() -> void:
	await get_tree().create_timer(0.15).timeout
	if not is_inside_tree():
		return
	if _tween_pitido and _tween_pitido.is_valid():
		_tween_pitido.kill()
	sonido_pitido.volume_db = -8.0
	sonido_pitido.play()

	_tween_pitido = create_tween()
	_tween_pitido.tween_interval(1.5)
	_tween_pitido.tween_property(sonido_pitido, "volume_db", -45.0, 1.5)
	_tween_pitido.tween_callback(func():
		if is_instance_valid(sonido_pitido):
			sonido_pitido.stop()
	)


func _liberar_rebote() -> void:
	await get_tree().create_timer(0.12).timeout
	if is_inside_tree():
		puede_interactuar = true


func _on_dialogo_terminado() -> void:
	if _esperando_forzar_cajon:
		_esperando_forzar_cajon = false
		_ejecutar_apertura_cajon()
		return
	if _esperando_abrir_candado:
		_esperando_abrir_candado = false
		_abrir_candado_baul()
		return
	if _esperando_fin_climax:
		_esperando_fin_climax = false
		_en_climax_baul = false
		Global.cambiar_pensamiento("Sal de la casa, encuéntrala.")
		Global.puede_salir_casa = true
		Global.bloqueando_menu_inventario = false
		$Jugador.set_physics_process(true)
		puede_interactuar = false
		_actualizar_resaltado()
		_liberar_rebote()
		return
	if _esperando_mareo_espejo and examinando_objeto and _objeto_inspeccionado == "espejo":
		_esperando_mareo_espejo = false
		_disparar_mareo_espejo()
		return
	if _en_vista_baul or _en_climax_baul:
		return
	if not examinando_objeto and not _en_candado_baul:
		$Jugador.set_physics_process(true)
	puede_interactuar = false
	_actualizar_resaltado()
	_liberar_rebote()


func _interactuar_baul() -> void:
	if Global.baul_desbloqueado:
		_abrir_vista_baul()
		return

	if not Global.tiene_objeto("nota_pistas_baul"):
		puede_interactuar = false
		_esperando_abrir_candado = true
		Global.bloqueando_menu_inventario = true
		_bloquear_jugador()
		CajaDialogo.mostrar_secuencia(DIALOGOS_BAUL_SIN_PISTAS)
		_actualizar_resaltado()
		_liberar_rebote()
		return

	if not Global.baul_pistas_comentado:
		Global.baul_pistas_comentado = true
		puede_interactuar = false
		_esperando_abrir_candado = true
		Global.bloqueando_menu_inventario = true
		_bloquear_jugador()
		CajaDialogo.mostrar_secuencia(DIALOGOS_BAUL_CON_PISTAS)
		_actualizar_resaltado()
		_liberar_rebote()
		return

	_abrir_candado_baul()


func _abrir_candado_baul() -> void:
	_en_candado_baul = true
	puede_interactuar = false
	Global.bloqueando_menu_inventario = true
	_bloquear_jugador()
	_actualizar_resaltado()
	escena_candado.abrir()


func _on_candado_cerrado() -> void:
	_en_candado_baul = false
	Global.bloqueando_menu_inventario = false
	$Jugador.set_physics_process(true)
	_actualizar_resaltado()
	_liberar_rebote()


func _on_candado_desbloqueado() -> void:
	_en_candado_baul = false
	_abrir_vista_baul()


func _abrir_vista_baul() -> void:
	_en_vista_baul = true
	puede_interactuar = false
	Global.bloqueando_menu_inventario = true
	_bloquear_jugador()
	_actualizar_resaltado()
	vista_baul_abierto.abrir()


func _on_baul_cerrado() -> void:
	_en_vista_baul = false
	if Global.baul_foto_vista and not Global.climax_baul_completado:
		_ejecutar_climax_baul()
		return
	Global.bloqueando_menu_inventario = false
	$Jugador.set_physics_process(true)
	_actualizar_resaltado()
	_liberar_rebote()


func _ejecutar_climax_baul() -> void:
	Global.climax_baul_completado = true
	Global.nieve_exterior_activa = true
	_en_climax_baul = true
	puede_interactuar = false
	Global.bloqueando_menu_inventario = true
	_bloquear_jugador()
	_actualizar_resaltado()
	_actualizar_nieve_exterior()
	AmbienteGlobal.aplicar_oscuridad_escena(self, 2.0)
	AmbienteGlobal.activar_tension_salida()

	await get_tree().create_timer(0.6).timeout
	if not is_inside_tree():
		return
	_esperando_fin_climax = true
	CajaDialogo.mostrar_secuencia(DIALOGOS_CLIMAX_BAUL)


func _actualizar_nieve_exterior() -> void:
	var nevando: bool = Global.nieve_exterior_activa
	mascara_nieve.visible = nevando
	nieve.visible = nevando
	nieve.one_shot = false
	nieve.emitting = nevando
	if nevando:
		print("[Nieve][%s] nieve_exterior_activa=%s | visible=%s | emitting=%s | global_pos=%s" % [name, str(Global.nieve_exterior_activa), str(nieve.visible), str(nieve.emitting), str(nieve.global_position)])


func _on_area_salida_pasillo_body_entered(body: Node2D) -> void:
	if body.name == "Jugador" and puede_salir and not cambiando_escena:
		cambiando_escena = true
		Global.punto_spawn = "desde_cuartohermana"
		get_tree().call_deferred("change_scene_to_file", "res://escenas/pasillo.tscn")


func _on_area_salida_pasillo_body_exited(body: Node2D) -> void:
	if body.name == "Jugador" and _esperando_salida_inicial:
		_esperando_salida_inicial = false
		puede_salir = true


func _exit_tree() -> void:
	if examinando_objeto or _en_secuencia_cajon or _en_candado_baul or _en_vista_baul or _en_climax_baul:
		Global.bloqueando_menu_inventario = false
	if _tween_conejo and _tween_conejo.is_valid():
		_tween_conejo.kill()
	if _tween_pitido and _tween_pitido.is_valid():
		_tween_pitido.kill()
	if _tween_desliz and _tween_desliz.is_valid():
		_tween_desliz.kill()
	if is_instance_valid(sonido_pitido) and sonido_pitido.playing:
		sonido_pitido.stop()
	if is_instance_valid(sonido_vertigo) and sonido_vertigo.playing:
		sonido_vertigo.stop()
	if is_instance_valid(sonido_cajon_forzado) and sonido_cajon_forzado.playing:
		sonido_cajon_forzado.stop()
	if is_instance_valid(sonido_desliz_cajon) and sonido_desliz_cajon.playing:
		sonido_desliz_cajon.stop()
