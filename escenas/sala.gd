extends Node2D

const OBJETOS_SALA := {
	"sacosala": {
		"area": ^"AreaSaco",
		"textura": preload("res://assets/objetos/sacosala.png"),
	},
	"librollavesala": {
		"area": ^"AreaLibroLlaveSala",
		"textura": preload("res://assets/objetos/librollavesala.jpg"),
	},
	"cojin sala": {
		"area": ^"AreaCojinSala",
		"textura": preload("res://assets/objetos/cojinsala.png"),
	},
	"puerta_salida": {
		"area": ^"AreaPuertaSalida",
	},
}

const RUTA_LLAVE := "res://assets/objetos/llaveoculta.png"
const MODULATE_LLAVE_NORMAL := Color(0.94, 0.84, 0.70, 1.0)
const MODULATE_LLAVE_HOVER := Color(1.0, 0.96, 0.86, 1.0)

@onready var luz_lampara: PointLight2D = $LuzLampara
@onready var boton_llave_libro: TextureButton = $InspeccionSala/ContenedorLlave/AreaRelativaLibro/BotonLlaveLibro
@onready var sonido_ruido_arriba: AudioStreamPlayer = $SonidoRuidoArriba
@onready var area_puerta_salida: Area2D = $AreaPuertaSalida
@onready var mascara_nieve_ventana: Polygon2D = $MascaraNieveVentana
@onready var nieve_ventana: GPUParticles2D = $MascaraNieveVentana/NieveVentana
@onready var mascara_nieve_puerta: Polygon2D = $MascaraNievePuerta
@onready var nieve_puerta: GPUParticles2D = $MascaraNievePuerta/NievePuerta
@onready var secuencia_final_cap1: CanvasLayer = $SecuenciaFinalCap1

var examinando_objeto: bool = false
var puede_interactuar: bool = true
var _en_secuencia_final: bool = false
var _areas_cercanas: Array[String] = []
var _objeto_actual: String = ""
var _objeto_inspeccionado: String = ""
var _energia_lampara_original: float = 1.3
var _timer_parpadeo: Timer


# Called when the node enters the scene tree for the first time.
func _ready():
	if Global.punto_spawn == "desde_cocina":
		$Jugador.position = Vector2(1005, 358)
		$Jugador/Animacion.flip_h = true
		Global.punto_spawn = ""
	$Jugador.actualizar_profundidad()

	$InspeccionSala.visible = false
	var nevando: bool = Global.nieve_exterior_activa
	mascara_nieve_ventana.visible = nevando
	nieve_ventana.visible = nevando
	nieve_ventana.one_shot = false
	nieve_ventana.emitting = nevando
	mascara_nieve_puerta.visible = nevando
	nieve_puerta.visible = nevando
	nieve_puerta.one_shot = false
	nieve_puerta.emitting = nevando
	if nevando:
		print("[Nieve][%s] nieve_exterior_activa=%s | ventana(vis=%s,emit=%s,pos=%s) | puerta(vis=%s,emit=%s,pos=%s)" % [
			name,
			str(Global.nieve_exterior_activa),
			str(nieve_ventana.visible),
			str(nieve_ventana.emitting),
			str(nieve_ventana.global_position),
			str(nieve_puerta.visible),
			str(nieve_puerta.emitting),
			str(nieve_puerta.global_position),
		])

	area_puerta_salida.input_pickable = true
	if not area_puerta_salida.input_event.is_connected(_on_area_puerta_salida_input_event):
		area_puerta_salida.input_event.connect(_on_area_puerta_salida_input_event)

	boton_llave_libro.visible = false
	boton_llave_libro.modulate = MODULATE_LLAVE_NORMAL
	boton_llave_libro.pressed.connect(_on_boton_llave_libro_pressed)
	boton_llave_libro.mouse_entered.connect(_on_boton_llave_libro_mouse_entered)
	boton_llave_libro.mouse_exited.connect(_on_boton_llave_libro_mouse_exited)

	for id_objeto in OBJETOS_SALA.keys():
		var area: Area2D = get_node(OBJETOS_SALA[id_objeto]["area"])
		area.get_node("Line2D").visible = false
		area.body_entered.connect(_on_objeto_body_entered.bind(id_objeto))
		area.body_exited.connect(_on_objeto_body_exited.bind(id_objeto))

	if not CajaDialogo.secuencia_terminada.is_connected(_on_dialogo_terminado):
		CajaDialogo.secuencia_terminada.connect(_on_dialogo_terminado)

	AmbienteGlobal.aplicar_oscuridad_escena(self, 0.0)

	_energia_lampara_original = luz_lampara.energy
	_timer_parpadeo = Timer.new()
	_timer_parpadeo.one_shot = true
	_timer_parpadeo.timeout.connect(_on_timer_parpadeo_timeout)
	add_child(_timer_parpadeo)
	_timer_parpadeo.start(_siguiente_intervalo_parpadeo())

	if Global.fase_tension_activa and not Global.ruido_arriba_reproducido:
		_disparar_ruido_arriba()

	# Le preguntamos al Cerebro Global si la mamá ya la regañó y si aún no leemos la nota del cuarto
	if Global.regano_mama == false and Global.nota_leida == false:
		
		# Mostramos el regaño
		CajaDialogo.mostrar_dialogo("Mamá: Sherlyn, ya es muy tarde. Vete a tu cuarto a dormir. (entra a su cuarto)")
		
		# Le avisamos al Cerebro Global que la mamá ya habló para que no lo vuelva a hacer
		Global.regano_mama = true
		_actualizar_resaltado()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	if _areas_cercanas.size() > 1 and not examinando_objeto and not CajaDialogo.visible and not _en_secuencia_final:
		_actualizar_resaltado()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or CajaDialogo.visible or not puede_interactuar or _en_secuencia_final:
		return

	var presiono_interaccion: bool = event.is_action_pressed("interactuar") or event.is_action_pressed("ui_accept")
	var presiono_cancelar: bool = event.is_action_pressed("ui_cancel")

	if examinando_objeto:
		if _objeto_inspeccionado == "librollavesala" and boton_llave_libro.visible and presiono_interaccion:
			get_viewport().set_input_as_handled()
			_recoger_llave_libro()
			return
		if presiono_interaccion or presiono_cancelar:
			get_viewport().set_input_as_handled()
			_cerrar_inspeccion()
		return

	if presiono_interaccion and _objeto_actual != "":
		get_viewport().set_input_as_handled()
		if _objeto_actual == "puerta_salida":
			_interactuar_puerta_salida()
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
	if id_objeto == "puerta_salida":
		return true
	if Global.busqueda_deshabilitada():
		return false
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
		var area: Area2D = get_node(OBJETOS_SALA[id_objeto]["area"])
		var dist := pos_jugador.distance_squared_to(area.get_node("CollisionShape2D").global_position)
		if dist < mejor_dist:
			mejor_dist = dist
			mejor_id = id_objeto
	return mejor_id


func _actualizar_resaltado() -> void:
	_objeto_actual = _obtener_objeto_mas_cercano()
	var mostrar := not examinando_objeto and not CajaDialogo.visible and not _en_secuencia_final
	for id_objeto in OBJETOS_SALA.keys():
		var area: Area2D = get_node(OBJETOS_SALA[id_objeto]["area"])
		var resaltar_puerta: bool = (id_objeto != "puerta_salida") or Global.carta_hermana_leida
		area.get_node("Line2D").visible = mostrar and resaltar_puerta and _puede_interactuar_objeto(id_objeto) and (id_objeto == _objeto_actual)


func _bloquear_jugador() -> void:
	$Jugador.set_physics_process(false)
	$Jugador.velocity = Vector2.ZERO
	$Jugador/Animacion.play("idle")
	if $Jugador/AudioPasos.playing and not $Jugador/AudioPasos.stream_paused:
		$Jugador/AudioPasos.stream_paused = true


func _on_area_puerta_salida_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if get_tree().paused or _en_secuencia_final or examinando_objeto or CajaDialogo.visible or not puede_interactuar:
		return
	if _objeto_actual != "puerta_salida":
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		_interactuar_puerta_salida()


func _interactuar_puerta_salida() -> void:
	if _en_secuencia_final:
		return
	if not Global.carta_hermana_leida:
		puede_interactuar = false
		_bloquear_jugador()
		CajaDialogo.mostrar_dialogo("Sherlyn: Aún no... tengo que leer la nota que dejó en mi cuarto.")
		_actualizar_resaltado()
		_liberar_rebote()
		return
	if Global.puede_salir_casa:
		_en_secuencia_final = true
		puede_interactuar = false
		Global.bloqueando_menu_inventario = true
		_bloquear_jugador()
		_actualizar_resaltado()
		secuencia_final_cap1.iniciar_secuencia()
		return

	puede_interactuar = false
	_bloquear_jugador()
	CajaDialogo.mostrar_dialogo("Sherlyn: No puedo irme sin saber qué pasó con Eva.")
	_actualizar_resaltado()
	_liberar_rebote()


func _abrir_inspeccion(id_objeto: String) -> void:
	if not _puede_interactuar_objeto(id_objeto):
		return
	examinando_objeto = true
	puede_interactuar = false
	_objeto_inspeccionado = id_objeto
	Global.bloqueando_menu_inventario = true
	_actualizar_resaltado()
	_bloquear_jugador()
	$InspeccionSala/ImagenInspeccion.texture = OBJETOS_SALA[id_objeto]["textura"]
	boton_llave_libro.modulate = MODULATE_LLAVE_NORMAL
	boton_llave_libro.visible = (id_objeto == "librollavesala") and not Global.tiene_objeto("llave_hermana")
	$InspeccionSala.visible = true
	if id_objeto == "cojin sala":
		CajaDialogo.mostrar_dialogo("Sherlyn: No puede ser que esté buscando aquí...")
	_liberar_rebote()


func _cerrar_inspeccion() -> void:
	puede_interactuar = false
	boton_llave_libro.visible = false
	_objeto_inspeccionado = ""
	$InspeccionSala.visible = false
	Global.bloqueando_menu_inventario = false
	$Jugador.set_physics_process(true)
	examinando_objeto = false
	_actualizar_resaltado()
	_liberar_rebote()


func _recoger_llave_libro() -> void:
	if not boton_llave_libro.visible:
		return
	puede_interactuar = false
	boton_llave_libro.visible = false
	boton_llave_libro.modulate = MODULATE_LLAVE_NORMAL
	Global.agregar_objeto(
		"llave_hermana",
		"Llave antigua",
		"La llave del cuarto de mi hermana. Estaba escondida entre las páginas del libro.",
		RUTA_LLAVE
	)
	Global.cambiar_pensamiento("Ya tengo la llave. Debería subir a abrir el cuarto de mi hermana.")
	CajaDialogo.mostrar_dialogo("Sherlyn: Aquí estaba... la llave del cuarto de mi hermana.")
	_liberar_rebote()


func _on_boton_llave_libro_pressed() -> void:
	if not examinando_objeto or _objeto_inspeccionado != "librollavesala" or CajaDialogo.visible or not puede_interactuar:
		return
	_recoger_llave_libro()


func _on_boton_llave_libro_mouse_entered() -> void:
	boton_llave_libro.modulate = MODULATE_LLAVE_HOVER


func _on_boton_llave_libro_mouse_exited() -> void:
	boton_llave_libro.modulate = MODULATE_LLAVE_NORMAL


func _exit_tree() -> void:
	if examinando_objeto:
		Global.bloqueando_menu_inventario = false


func _liberar_rebote() -> void:
	await get_tree().create_timer(0.12).timeout
	if is_inside_tree():
		puede_interactuar = true


func _on_dialogo_terminado() -> void:
	if _en_secuencia_final:
		return
	if not examinando_objeto:
		$Jugador.set_physics_process(true)
	puede_interactuar = false
	_actualizar_resaltado()
	_liberar_rebote()


func _on_timer_parpadeo_timeout() -> void:
	if not is_inside_tree():
		return
	var bajones := randi_range(1, 3)
	for i in range(bajones):
		luz_lampara.energy = randf_range(0.08, 0.2)
		await get_tree().create_timer(randf_range(0.05, 0.12)).timeout
		if not is_inside_tree():
			return
		luz_lampara.energy = _energia_lampara_original
		if i < bajones - 1:
			await get_tree().create_timer(randf_range(0.06, 0.14)).timeout
			if not is_inside_tree():
				return
	luz_lampara.energy = _energia_lampara_original
	_timer_parpadeo.start(_siguiente_intervalo_parpadeo())


func _siguiente_intervalo_parpadeo() -> float:
	var factor: float = 0.72 if Global.fase_tension_activa else 1.0
	return randf_range(2.5 * factor, 6.0 * factor)


func _disparar_ruido_arriba() -> void:
	Global.ruido_arriba_reproducido = true
	await get_tree().create_timer(2.5).timeout
	if not is_inside_tree() or _en_secuencia_final:
		return
	sonido_ruido_arriba.volume_db = -14.0
	sonido_ruido_arriba.play()
	await get_tree().create_timer(0.5).timeout
	while is_inside_tree() and not _en_secuencia_final and (CajaDialogo.visible or examinando_objeto or InventarioUI.contenedor_menu.visible):
		await get_tree().process_frame
	if not is_inside_tree() or _en_secuencia_final:
		return
	CajaDialogo.mostrar_dialogo("Sherlyn: ¿Qué fue eso?... ¿Arriba?")
	_actualizar_resaltado()
