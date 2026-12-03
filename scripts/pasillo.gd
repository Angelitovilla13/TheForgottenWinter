extends Node2D

const DIALOGOS_MAMA: Array[String] = [
	"Mamá al teléfono: No lo sé Erick, ella sigue actuando de lo más normal, no sé qué voy a hacer.",
	"Mamá al teléfono: Yo sola no puedo con esto...",
	"Sherlyn: (Y nadie habla del hecho de que mi hermana se volvió loca, solo soy yo el problema.)",
]

const DIALOGOS_HERMANA: Array[String] = [
	"Sherlyn: (La puerta de mi hermana siempre está bajo llave.)",
]

const DIALOGOS_HERMANA_CARTA: Array[String] = [
	"Sherlyn: Es verdad, está cerrada.",
	"Sherlyn: Necesito encontrar la llave.",
	"Sherlyn: ¿En dónde estará?",
]

const DIALOGOS_FOTO_PASILLO: Array[String] = [
	"Sherlyn: Mamá, mi hermana y yo.",
	"Sherlyn: Qué familia tan feliz...",
]

const DIALOGOS_MACETA_PASILLO: Array[String] = [
	"Sherlyn: No hay nada aquí.",
	"Sherlyn: No podía ser tan obvio.",
]

@onready var puerta_mama: Area2D = $PuertaMama
@onready var contorno_mama: Node2D = $PuertaMama/Contorno
@onready var puerta_hermana: Area2D = $PuertaHermana
@onready var contorno_hermana: Node2D = $PuertaHermana/Contorno
@onready var puerta_cuarto: Area2D = $PuertaCuarto
@onready var area_foto_pasillo: Area2D = $AreaFotoPasillo
@onready var contorno_foto_pasillo: Node2D = $AreaFotoPasillo/Contorno
@onready var inspeccion_foto_pasillo: CanvasLayer = $InspeccionFotoPasillo
@onready var area_maceta_pasillo: Area2D = $AreaMacetaPasillo
@onready var contorno_maceta_pasillo: Node2D = $AreaMacetaPasillo/Contorno
@onready var inspeccion_maceta_pasillo: CanvasLayer = $InspeccionMacetaPasillo
@onready var trigger_medio_pasillo: Area2D = $TriggerMedioPasillo
@onready var luz_lampara_techo: PointLight2D = $LuzLamparaTecho
@onready var sonido_desbloquear_puerta: AudioStreamPlayer = $SonidoDesbloquearPuerta
@onready var mascara_nieve_ventana: Polygon2D = $MascaraNieveVentana
@onready var nieve_ventana: GPUParticles2D = $MascaraNieveVentana/NieveVentana
@onready var mascara_nieve_escalera: Polygon2D = $MascaraNieveEscalera
@onready var nieve_escalera: GPUParticles2D = $MascaraNieveEscalera/NieveEscalera

var paso_pasillo: int = 0
var jugador_en_puerta_mama: bool = false
var jugador_en_puerta_hermana: bool = false
var _desbloqueando_puerta: bool = false
var jugador_en_foto_pasillo: bool = false
var examinando_foto: bool = false
var _cerrando_foto: bool = false
var jugador_en_maceta_pasillo: bool = false
var examinando_maceta: bool = false
var _cerrando_maceta: bool = false
var _energia_lampara_original: float = 1.3
var _timer_parpadeo: Timer
var _evento_en_curso: int = -1


func _ready():
	if Global.punto_spawn == "desde_cocina":
		$Jugador.position = Vector2(380, 580)
		$Jugador/Animacion.flip_h = false
		Global.punto_spawn = ""
	elif Global.punto_spawn == "desde_cuartoprota":
		$Jugador.position = Vector2(552, 294)
		$Jugador/Animacion.flip_h = false
		Global.punto_spawn = ""
	elif Global.punto_spawn == "desde_cuartohermana":
		$Jugador.position = Vector2(735, 365)
		$Jugador/Animacion.flip_h = false
		Global.punto_spawn = ""
	$Jugador.actualizar_profundidad()

	contorno_mama.visible = false
	contorno_hermana.visible = false
	contorno_foto_pasillo.visible = false
	inspeccion_foto_pasillo.visible = false
	contorno_maceta_pasillo.visible = false
	inspeccion_maceta_pasillo.visible = false

	var nevando: bool = Global.nieve_exterior_activa
	mascara_nieve_ventana.visible = nevando
	nieve_ventana.visible = nevando
	nieve_ventana.one_shot = false
	nieve_ventana.emitting = nevando
	mascara_nieve_escalera.visible = nevando
	nieve_escalera.visible = nevando
	nieve_escalera.one_shot = false
	nieve_escalera.emitting = nevando
	if nevando:
		print("[Nieve][%s] nieve_exterior_activa=%s | ventana(vis=%s,emit=%s,pos=%s) | escalera(vis=%s,emit=%s,pos=%s)" % [
			name,
			str(Global.nieve_exterior_activa),
			str(nieve_ventana.visible),
			str(nieve_ventana.emitting),
			str(nieve_ventana.global_position),
			str(nieve_escalera.visible),
			str(nieve_escalera.emitting),
			str(nieve_escalera.global_position),
		])

	AmbienteGlobal.aplicar_oscuridad_escena(self, 0.0)

	_energia_lampara_original = luz_lampara_techo.energy
	_timer_parpadeo = Timer.new()
	_timer_parpadeo.one_shot = true
	_timer_parpadeo.timeout.connect(_on_timer_parpadeo_timeout)
	add_child(_timer_parpadeo)
	_timer_parpadeo.start(_siguiente_intervalo_parpadeo())

	if Global.pasillo_completado:
		paso_pasillo = 2
		puerta_cuarto.set_bloqueada(false)
	else:
		paso_pasillo = 0
		puerta_cuarto.set_bloqueada(true)

	puerta_mama.body_entered.connect(_on_puerta_mama_body_entered)
	puerta_mama.body_exited.connect(_on_puerta_mama_body_exited)
	puerta_hermana.body_entered.connect(_on_puerta_hermana_body_entered)
	puerta_hermana.body_exited.connect(_on_puerta_hermana_body_exited)
	area_foto_pasillo.body_entered.connect(_on_area_foto_pasillo_body_entered)
	area_foto_pasillo.body_exited.connect(_on_area_foto_pasillo_body_exited)
	area_maceta_pasillo.body_entered.connect(_on_area_maceta_pasillo_body_entered)
	area_maceta_pasillo.body_exited.connect(_on_area_maceta_pasillo_body_exited)
	trigger_medio_pasillo.body_entered.connect(_on_trigger_medio_pasillo_body_entered)
	CajaDialogo.secuencia_terminada.connect(_on_dialogo_secuencia_terminada)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or CajaDialogo.visible or _evento_en_curso != -1 or _desbloqueando_puerta:
		return

	var presiono_interaccion: bool = event.is_action_pressed("interactuar") or event.is_action_pressed("ui_accept")
	var presiono_cancelar: bool = event.is_action_pressed("ui_cancel")

	if examinando_foto:
		if not _cerrando_foto and (presiono_interaccion or presiono_cancelar):
			get_viewport().set_input_as_handled()
			_cerrar_inspeccion_foto()
		return

	if examinando_maceta:
		if not _cerrando_maceta and (presiono_interaccion or presiono_cancelar):
			get_viewport().set_input_as_handled()
			_cerrar_inspeccion_maceta()
		return

	if presiono_interaccion:
		if paso_pasillo == 0 and jugador_en_puerta_mama:
			contorno_mama.visible = false
			_evento_en_curso = 0
			CajaDialogo.mostrar_secuencia(DIALOGOS_MAMA)
			get_viewport().set_input_as_handled()
		elif jugador_en_puerta_hermana and Global.puerta_hermana_abierta:
			_desbloqueando_puerta = true
			contorno_hermana.visible = false
			Global.punto_spawn = "desde_pasillo"
			get_viewport().set_input_as_handled()
			get_tree().call_deferred("change_scene_to_file", "res://escenas/cuartohermana.tscn")
		elif jugador_en_puerta_hermana and Global.tiene_objeto("llave_hermana"):
			get_viewport().set_input_as_handled()
			_desbloquear_y_entrar_cuarto_hermana()
		elif Global.nota_leida and jugador_en_puerta_hermana:
			contorno_hermana.visible = false
			_evento_en_curso = 2
			$AudioPuertaSeguro.play()
			CajaDialogo.mostrar_secuencia(DIALOGOS_HERMANA_CARTA)
			Global.buscando_llave_hermana = true
			get_viewport().set_input_as_handled()
		elif paso_pasillo == 1 and jugador_en_puerta_hermana:
			contorno_hermana.visible = false
			_evento_en_curso = 1
			CajaDialogo.mostrar_secuencia(DIALOGOS_HERMANA)
			get_viewport().set_input_as_handled()
		elif not Global.busqueda_deshabilitada() and jugador_en_foto_pasillo:
			_abrir_inspeccion_foto()
			get_viewport().set_input_as_handled()
		elif not Global.busqueda_deshabilitada() and Global.nota_leida and jugador_en_maceta_pasillo:
			_abrir_inspeccion_maceta()
			get_viewport().set_input_as_handled()


func _on_puerta_mama_body_entered(body: Node2D) -> void:
	if body.name == "Jugador":
		jugador_en_puerta_mama = true
		if paso_pasillo == 0 and _evento_en_curso == -1:
			contorno_mama.visible = true


func _on_puerta_mama_body_exited(body: Node2D) -> void:
	if body.name == "Jugador":
		jugador_en_puerta_mama = false
		contorno_mama.visible = false


func _on_puerta_hermana_body_entered(body: Node2D) -> void:
	if body.name == "Jugador":
		jugador_en_puerta_hermana = true
		if (paso_pasillo == 1 or Global.nota_leida or Global.puerta_hermana_abierta) and _evento_en_curso == -1 and not CajaDialogo.visible and not _desbloqueando_puerta:
			contorno_hermana.visible = true


func _desbloquear_y_entrar_cuarto_hermana() -> void:
	_desbloqueando_puerta = true
	contorno_hermana.visible = false
	$Jugador.set_physics_process(false)
	$Jugador.velocity = Vector2.ZERO
	$Jugador/Animacion.play("idle")
	if $Jugador/AudioPasos.playing and not $Jugador/AudioPasos.stream_paused:
		$Jugador/AudioPasos.stream_paused = true
	sonido_desbloquear_puerta.play()
	await sonido_desbloquear_puerta.finished
	if not is_inside_tree():
		return
	Global.puerta_hermana_abierta = true
	Global.marcar_objeto_usado("llave_hermana", "Ya usé esta llave para abrir el cuarto de mi hermana.")
	Global.cambiar_pensamiento("Por fin logré entrar al cuarto de mi hermana...")
	Global.punto_spawn = "desde_pasillo"
	get_tree().call_deferred("change_scene_to_file", "res://escenas/cuartohermana.tscn")


func _on_puerta_hermana_body_exited(body: Node2D) -> void:
	if body.name == "Jugador":
		jugador_en_puerta_hermana = false
		contorno_hermana.visible = false


func _actualizar_contorno_foto_pasillo() -> void:
	contorno_foto_pasillo.visible = not Global.busqueda_deshabilitada() and jugador_en_foto_pasillo and not examinando_foto and not examinando_maceta and not CajaDialogo.visible


func _on_area_foto_pasillo_body_entered(body: Node2D) -> void:
	if body.name == "Jugador":
		jugador_en_foto_pasillo = true
		_actualizar_contorno_foto_pasillo()


func _on_area_foto_pasillo_body_exited(body: Node2D) -> void:
	if body.name == "Jugador":
		jugador_en_foto_pasillo = false
		_actualizar_contorno_foto_pasillo()


func _abrir_inspeccion_foto() -> void:
	examinando_foto = true
	Global.bloqueando_menu_inventario = true
	_actualizar_contorno_foto_pasillo()
	$Jugador.set_physics_process(false)
	$Jugador.velocity = Vector2.ZERO
	$Jugador/Animacion.play("idle")
	if $Jugador/AudioPasos.playing and not $Jugador/AudioPasos.stream_paused:
		$Jugador/AudioPasos.stream_paused = true
	inspeccion_foto_pasillo.visible = true
	CajaDialogo.mostrar_secuencia(DIALOGOS_FOTO_PASILLO)


func _cerrar_inspeccion_foto() -> void:
	_cerrando_foto = true
	inspeccion_foto_pasillo.visible = false
	Global.bloqueando_menu_inventario = false
	$Jugador.set_physics_process(true)
	await get_tree().create_timer(0.1).timeout
	if is_inside_tree():
		examinando_foto = false
		_cerrando_foto = false
		_actualizar_contorno_foto_pasillo()


func _actualizar_contorno_maceta_pasillo() -> void:
	contorno_maceta_pasillo.visible = not Global.busqueda_deshabilitada() and Global.nota_leida and jugador_en_maceta_pasillo and not examinando_maceta and not examinando_foto and not CajaDialogo.visible


func _on_area_maceta_pasillo_body_entered(body: Node2D) -> void:
	if body.name == "Jugador":
		jugador_en_maceta_pasillo = true
		_actualizar_contorno_maceta_pasillo()


func _on_area_maceta_pasillo_body_exited(body: Node2D) -> void:
	if body.name == "Jugador":
		jugador_en_maceta_pasillo = false
		_actualizar_contorno_maceta_pasillo()


func _abrir_inspeccion_maceta() -> void:
	examinando_maceta = true
	Global.bloqueando_menu_inventario = true
	_actualizar_contorno_maceta_pasillo()
	$Jugador.set_physics_process(false)
	$Jugador.velocity = Vector2.ZERO
	$Jugador/Animacion.play("idle")
	if $Jugador/AudioPasos.playing and not $Jugador/AudioPasos.stream_paused:
		$Jugador/AudioPasos.stream_paused = true
	inspeccion_maceta_pasillo.visible = true
	CajaDialogo.mostrar_secuencia(DIALOGOS_MACETA_PASILLO)


func _cerrar_inspeccion_maceta() -> void:
	_cerrando_maceta = true
	inspeccion_maceta_pasillo.visible = false
	Global.bloqueando_menu_inventario = false
	$Jugador.set_physics_process(true)
	await get_tree().create_timer(0.1).timeout
	if is_inside_tree():
		examinando_maceta = false
		_cerrando_maceta = false
		_actualizar_contorno_maceta_pasillo()


func _exit_tree() -> void:
	if examinando_foto or examinando_maceta:
		Global.bloqueando_menu_inventario = false


func _on_trigger_medio_pasillo_body_entered(body: Node2D) -> void:
	if body.name == "Jugador" and Global.nota_leida and not Global.pensamiento_nieve_pasillo:
		Global.pensamiento_nieve_pasillo = true
		CajaDialogo.mostrar_dialogo("Sherlyn: Como lo imaginé, de nuevo imagino que nieva, y esta vez solo en el cuarto, otra vez...")
		_actualizar_contorno_foto_pasillo()
		_actualizar_contorno_maceta_pasillo()


func _on_timer_parpadeo_timeout() -> void:
	if not is_inside_tree():
		return
	luz_lampara_techo.energy = 0.08
	await get_tree().create_timer(randf_range(0.05, 0.12)).timeout
	if not is_inside_tree():
		return
	luz_lampara_techo.energy = _energia_lampara_original
	await get_tree().create_timer(randf_range(0.06, 0.14)).timeout
	if not is_inside_tree():
		return
	luz_lampara_techo.energy = 0.12
	await get_tree().create_timer(randf_range(0.05, 0.10)).timeout
	if not is_inside_tree():
		return
	luz_lampara_techo.energy = _energia_lampara_original
	_timer_parpadeo.start(_siguiente_intervalo_parpadeo())


func _siguiente_intervalo_parpadeo() -> float:
	var factor: float = 0.72 if Global.fase_tension_activa else 1.0
	return randf_range(3.0 * factor, 8.0 * factor)


func _on_dialogo_secuencia_terminada() -> void:
	if _evento_en_curso == 0:
		_evento_en_curso = -1
		paso_pasillo = 1
		if jugador_en_puerta_hermana:
			contorno_hermana.visible = true
	elif _evento_en_curso == 1:
		_evento_en_curso = -1
		paso_pasillo = 2
		Global.pasillo_completado = true
		puerta_cuarto.set_bloqueada(false)
	elif _evento_en_curso == 2:
		_evento_en_curso = -1
		if jugador_en_puerta_hermana and Global.nota_leida:
			contorno_hermana.visible = true
	_actualizar_contorno_foto_pasillo()
	_actualizar_contorno_maceta_pasillo()
