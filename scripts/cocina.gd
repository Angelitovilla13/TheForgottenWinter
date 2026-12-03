extends Node2D

const OBJETOS_COCINA := {
	"notarefricocina": {
		"area": ^"AreaNotaRefri",
		"textura": preload("res://assets/objetos/notarefricocina.jpg"),
	},
	"cajonizquierdococina": {
		"area": ^"AreaCajonIzquierdo",
		"textura": preload("res://assets/objetos/cajonizquierdococina.jpg"),
	},
	"cajonderechococina": {
		"area": ^"AreaCajonDerecho",
		"textura": preload("res://assets/objetos/cajonderechococina.jpg"),
	},
	"estufacocina": {
		"area": ^"AreaEstufa",
		"textura": preload("res://assets/objetos/estufacocina.jpg"),
	},
	"jarroncocina": {
		"area": ^"AreaJarron",
		"textura": preload("res://assets/objetos/jarroncocina.jpg"),
	},
	"gabinete_palanca": {
		"area": ^"AreaGabinetePalanca",
		"textura": preload("res://assets/objetos/gabinetevaciococina.webp"),
	},
}

const RUTA_PALANCA := "res://assets/objetos/llavedoblepunta.png"
const MODULATE_PALANCA_NORMAL := Color(0.86, 0.74, 0.62, 1.0)
const MODULATE_PALANCA_HOVER := Color(1.0, 0.94, 0.82, 1.0)

@onready var boton_palanca: TextureButton = $InspeccionCocina/ContenedorPalanca/AreaRelativaGabinete/BotonPalanca
@onready var sonido_ruido_arriba: AudioStreamPlayer = $SonidoRuidoArriba
@onready var mascara_nieve: Polygon2D = $MascaraNieve
@onready var nieve: GPUParticles2D = $MascaraNieve/Nieve
@onready var spawn_desde_sala: Marker2D = $SpawnDesdeSala
@onready var spawn_desde_pasillo: Marker2D = $SpawnDesdePasillo

var pensamiento_visto = false
var examinando_objeto: bool = false
var puede_interactuar: bool = true
var _areas_cercanas: Array[String] = []
var _objeto_actual: String = ""
var _objeto_inspeccionado: String = ""


func _ready():
	if Global.punto_spawn == "desde_sala":
		$Jugador.position = spawn_desde_sala.position
		$Jugador/Animacion.flip_h = false
		Global.punto_spawn = ""
	elif Global.punto_spawn == "desde_pasillo":
		$Jugador.position = spawn_desde_pasillo.position
		$Jugador/Animacion.flip_h = true
		Global.punto_spawn = ""
	else:
		$Jugador.position = spawn_desde_sala.position
	$Jugador.actualizar_profundidad()

	$InspeccionCocina.visible = false
	var nevando: bool = Global.nieve_exterior_activa
	mascara_nieve.visible = nevando
	nieve.visible = nevando
	nieve.one_shot = false
	nieve.emitting = nevando
	if nevando:
		print("[Nieve][%s] nieve_exterior_activa=%s | visible=%s | emitting=%s | global_pos=%s" % [name, str(Global.nieve_exterior_activa), str(nieve.visible), str(nieve.emitting), str(nieve.global_position)])
	AmbienteGlobal.aplicar_oscuridad_escena(self, 0.0)
	boton_palanca.visible = false
	boton_palanca.modulate = MODULATE_PALANCA_NORMAL
	boton_palanca.pressed.connect(_on_boton_palanca_pressed)
	boton_palanca.mouse_entered.connect(_on_boton_palanca_mouse_entered)
	boton_palanca.mouse_exited.connect(_on_boton_palanca_mouse_exited)

	for id_objeto in OBJETOS_COCINA.keys():
		var area: Area2D = get_node(OBJETOS_COCINA[id_objeto]["area"])
		area.get_node("Line2D").visible = false
		area.body_entered.connect(_on_objeto_body_entered.bind(id_objeto))
		area.body_exited.connect(_on_objeto_body_exited.bind(id_objeto))
	if not CajaDialogo.secuencia_terminada.is_connected(_on_dialogo_terminado):
		CajaDialogo.secuencia_terminada.connect(_on_dialogo_terminado)

	if Global.fase_tension_activa and not Global.ruido_arriba_reproducido:
		_disparar_ruido_arriba()


func _process(_delta: float) -> void:
	if _areas_cercanas.size() > 1 and not examinando_objeto and not CajaDialogo.visible:
		_actualizar_resaltado()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or CajaDialogo.visible or not puede_interactuar:
		return

	var presiono_interaccion: bool = event.is_action_pressed("interactuar") or event.is_action_pressed("ui_accept")
	var presiono_cancelar: bool = event.is_action_pressed("ui_cancel")

	if examinando_objeto:
		if _objeto_inspeccionado == "gabinete_palanca" and boton_palanca.visible and presiono_interaccion:
			get_viewport().set_input_as_handled()
			_recoger_palanca()
			return
		if presiono_interaccion or presiono_cancelar:
			get_viewport().set_input_as_handled()
			_cerrar_inspeccion()
		return

	if presiono_interaccion and _objeto_actual != "":
		get_viewport().set_input_as_handled()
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
		return false
	if id_objeto == "gabinete_palanca":
		return bool(Global.cajon_hermana_visto)
	return bool(Global.nota_leida)


func _obtener_objeto_mas_cercano() -> String:
	if _areas_cercanas.is_empty():
		return ""
	var pos_jugador: Vector2 = $Jugador/CollisionShape2D.global_position
	var mejor_id := ""
	var mejor_dist := INF
	for id_objeto in _areas_cercanas:
		if not _puede_interactuar_objeto(id_objeto):
			continue
		var area: Area2D = get_node(OBJETOS_COCINA[id_objeto]["area"])
		var dist := pos_jugador.distance_squared_to(area.get_node("CollisionShape2D").global_position)
		if dist < mejor_dist:
			mejor_dist = dist
			mejor_id = id_objeto
	return mejor_id


func _actualizar_resaltado() -> void:
	_objeto_actual = _obtener_objeto_mas_cercano()
	var mostrar := not examinando_objeto and not CajaDialogo.visible
	for id_objeto in OBJETOS_COCINA.keys():
		var area: Area2D = get_node(OBJETOS_COCINA[id_objeto]["area"])
		area.get_node("Line2D").visible = mostrar and _puede_interactuar_objeto(id_objeto) and (id_objeto == _objeto_actual)


func _abrir_inspeccion(id_objeto: String) -> void:
	if not _puede_interactuar_objeto(id_objeto):
		return
	examinando_objeto = true
	puede_interactuar = false
	_objeto_inspeccionado = id_objeto
	Global.bloqueando_menu_inventario = true
	_actualizar_resaltado()
	$Jugador.set_physics_process(false)
	$Jugador.velocity = Vector2.ZERO
	$Jugador/Animacion.play("idle")
	if $Jugador/AudioPasos.playing and not $Jugador/AudioPasos.stream_paused:
		$Jugador/AudioPasos.stream_paused = true
	$InspeccionCocina/ImagenInspeccion.texture = OBJETOS_COCINA[id_objeto]["textura"]
	boton_palanca.modulate = MODULATE_PALANCA_NORMAL
	boton_palanca.visible = (id_objeto == "gabinete_palanca") and not Global.tiene_objeto("palanca_doble")
	$InspeccionCocina.visible = true
	if id_objeto == "estufacocina":
		CajaDialogo.mostrar_dialogo("Sherlyn: No sé siquiera por qué busco aquí...")
	_liberar_rebote()


func _cerrar_inspeccion() -> void:
	puede_interactuar = false
	boton_palanca.visible = false
	_objeto_inspeccionado = ""
	$InspeccionCocina.visible = false
	Global.bloqueando_menu_inventario = false
	$Jugador.set_physics_process(true)
	examinando_objeto = false
	_actualizar_resaltado()
	_liberar_rebote()


func _recoger_palanca() -> void:
	if not boton_palanca.visible:
		return
	puede_interactuar = false
	boton_palanca.visible = false
	boton_palanca.modulate = MODULATE_PALANCA_NORMAL
	Global.agregar_objeto(
		"palanca_doble",
		"Palanca de doble punta",
		"Una pequeña palanca de metal. Sirve para forzar cajones o cerraduras.",
		RUTA_PALANCA
	)
	Global.cambiar_pensamiento("Con esta palanca debería poder abrir el cajón del escritorio en el cuarto de mi hermana.")
	CajaDialogo.mostrar_dialogo("Sherlyn: Esto debe servir.")
	_liberar_rebote()


func _on_boton_palanca_pressed() -> void:
	if not examinando_objeto or _objeto_inspeccionado != "gabinete_palanca" or CajaDialogo.visible or not puede_interactuar:
		return
	_recoger_palanca()


func _on_boton_palanca_mouse_entered() -> void:
	boton_palanca.modulate = MODULATE_PALANCA_HOVER


func _on_boton_palanca_mouse_exited() -> void:
	boton_palanca.modulate = MODULATE_PALANCA_NORMAL


func _exit_tree() -> void:
	if examinando_objeto:
		Global.bloqueando_menu_inventario = false


func _liberar_rebote() -> void:
	await get_tree().create_timer(0.12).timeout
	if is_inside_tree():
		puede_interactuar = true


func _on_dialogo_terminado() -> void:
	_actualizar_resaltado()


func _on_trigger_pensamiento_body_entered(body):
	# Ahora le preguntamos al Cerebro Global si ya tuvimos este pensamiento
	if body.name == "Jugador" and Global.pensamiento_cocina == false and Global.nota_leida == false:
		
		CajaDialogo.mostrar_dialogo("Sherlyn: (Siempre me trata como a una niña chiquita...)")
		
		# Le avisamos al Cerebro Global que esto ya pasó para que no se repita nunca
		Global.pensamiento_cocina = true
		_actualizar_resaltado()


func _disparar_ruido_arriba() -> void:
	Global.ruido_arriba_reproducido = true
	await get_tree().create_timer(2.5).timeout
	if not is_inside_tree():
		return
	sonido_ruido_arriba.volume_db = -14.0
	sonido_ruido_arriba.play()
	await get_tree().create_timer(0.5).timeout
	while is_inside_tree() and (CajaDialogo.visible or examinando_objeto or InventarioUI.contenedor_menu.visible):
		await get_tree().process_frame
	if not is_inside_tree():
		return
	CajaDialogo.mostrar_dialogo("Sherlyn: ¿Qué fue eso?... ¿Arriba?")
	_actualizar_resaltado()
