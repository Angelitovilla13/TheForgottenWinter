extends Node2D

var jugador_cerca_nota = false
var nota_abierta = false
var _en_nota_cama: bool = false
var _en_area_carta: bool = false
var _esperando_dialogo_nieve: bool = false
var jugador_cerca_gato: bool = false
var interacciones_gato: int = 0
var jugador_cerca_cama: bool = false
var jugador_cerca_libro: bool = false
var jugador_cerca_cajon: bool = false
var examinando_cajon: bool = false
var _cerrando_cajon: bool = false

func _ready():
	$TriggerEntrada.body_entered.connect(_on_puerta_cruzada)
	$NotaCama.body_entered.connect(_on_cama_entrada)
	$NotaCama.body_exited.connect(_on_cama_salida)
	$AreaCarta.body_entered.connect(_on_area_carta_entrada)
	$AreaCarta.body_exited.connect(_on_area_carta_salida)
	$AreaGato.body_entered.connect(_on_gato_entrada)
	$AreaGato.body_exited.connect(_on_gato_salida)
	$AreaCama.body_entered.connect(_on_area_cama_entrada)
	$AreaCama.body_exited.connect(_on_area_cama_salida)
	$AreaLibro.body_entered.connect(_on_area_libro_entrada)
	$AreaLibro.body_exited.connect(_on_area_libro_salida)
	$AreaCajon.body_entered.connect(_on_area_cajon_entrada)
	$AreaCajon.body_exited.connect(_on_area_cajon_salida)
	if not CajaDialogo.secuencia_terminada.is_connected(_on_dialogo_terminado):
		CajaDialogo.secuencia_terminada.connect(_on_dialogo_terminado)
	$CartaCama.visible = true
	$CartaCama/Contorno.visible = false
	$AreaGato/Contorno.visible = false
	$AreaCama/Contorno.visible = false
	$AreaLibro/Contorno.visible = false
	$AreaCajon/Contorno.visible = false
	$InspeccionCajon.visible = false
	
	# Le preguntamos al cerebro si ya leímos la nota
	if Global.nota_leida == true:
		$ModulacionNoche.color = Color(0.15, 0.2, 0.35) 
		$Nieve.visible = true
		$Nieve.emitting = true 
		$AudioNieve.play()
		$TriggerEntrada.set_deferred("monitoring", false)
	else:
		$Nieve.visible = false
		$Nieve.emitting = false
		$AudioNieve.stop()

	_actualizar_estado_carta_hermana()

func _on_puerta_cruzada(body):
	if body.name == "Jugador" and Global.nota_leida:
		$Nieve.visible = true
		$Nieve.emitting = true
		$TriggerEntrada.set_deferred("monitoring", false)

func _on_cama_entrada(body):
	if body.name == "Jugador":
		if not _puede_leer_carta_hermana():
			return
		_en_nota_cama = true
		jugador_cerca_nota = true
		_actualizar_contorno_carta()
		print("Sherlyn está tocando la cama. Lista para leer.") # <--- Chivato 1

func _on_cama_salida(body):
	if body.name == "Jugador":
		_en_nota_cama = false
		jugador_cerca_nota = _en_nota_cama or _en_area_carta
		_actualizar_contorno_carta()
		print("Sherlyn se alejó de la cama.") # <--- Chivato 2

func _on_area_carta_entrada(body):
	if body.name == "Jugador":
		if not _puede_leer_carta_hermana():
			return
		_en_area_carta = true
		jugador_cerca_nota = true
		_actualizar_contorno_carta()

func _on_area_carta_salida(body):
	if body.name == "Jugador":
		_en_area_carta = false
		jugador_cerca_nota = _en_nota_cama or _en_area_carta
		_actualizar_contorno_carta()

func _actualizar_contorno_carta():
	$CartaCama/Contorno.visible = _puede_leer_carta_hermana() and not Global.busqueda_deshabilitada() and jugador_cerca_nota and not nota_abierta and not examinando_cajon and not CajaDialogo.visible
	_actualizar_contorno_cama()

func _on_gato_entrada(body):
	if body.name == "Jugador":
		jugador_cerca_gato = true
		_actualizar_contorno_gato()

func _on_gato_salida(body):
	if body.name == "Jugador":
		jugador_cerca_gato = false
		_actualizar_contorno_gato()

func _actualizar_contorno_gato():
	$AreaGato/Contorno.visible = not Global.busqueda_deshabilitada() and jugador_cerca_gato and not nota_abierta and not examinando_cajon and not CajaDialogo.visible

func _on_area_cama_entrada(body):
	if body.name == "Jugador":
		jugador_cerca_cama = true
		_actualizar_contorno_cama()

func _on_area_cama_salida(body):
	if body.name == "Jugador":
		jugador_cerca_cama = false
		_actualizar_contorno_cama()

func _actualizar_contorno_cama():
	$AreaCama/Contorno.visible = not Global.busqueda_deshabilitada() and jugador_cerca_cama and not jugador_cerca_nota and not nota_abierta and not examinando_cajon and not CajaDialogo.visible

func _on_area_libro_entrada(body):
	if body.name == "Jugador":
		jugador_cerca_libro = true
		_actualizar_contorno_libro()

func _on_area_libro_salida(body):
	if body.name == "Jugador":
		jugador_cerca_libro = false
		_actualizar_contorno_libro()

func _actualizar_contorno_libro():
	$AreaLibro/Contorno.visible = not Global.busqueda_deshabilitada() and jugador_cerca_libro and not nota_abierta and not examinando_cajon and not CajaDialogo.visible

func _on_area_cajon_entrada(body):
	if body.name == "Jugador":
		jugador_cerca_cajon = true
		_actualizar_contorno_cajon()

func _on_area_cajon_salida(body):
	if body.name == "Jugador":
		jugador_cerca_cajon = false
		_actualizar_contorno_cajon()

func _actualizar_contorno_cajon():
	$AreaCajon/Contorno.visible = not Global.busqueda_deshabilitada() and jugador_cerca_cajon and not nota_abierta and not examinando_cajon and not CajaDialogo.visible

func _on_dialogo_terminado():
	_actualizar_contorno_carta()
	_actualizar_contorno_gato()
	_actualizar_contorno_cama()
	_actualizar_contorno_libro()
	_actualizar_contorno_cajon()

func _puede_leer_carta_hermana() -> bool:
	return (
		Global.gato_revisado_cuartoprota
		and Global.libros_revisados_cuartoprota
		and Global.cajon_revisado_cuartoprota
	)

func _actualizar_estado_carta_hermana() -> void:
	var habilitada: bool = _puede_leer_carta_hermana()
	$NotaCama.monitoring = habilitada
	$NotaCama.input_pickable = habilitada
	$AreaCarta.monitoring = habilitada
	$AreaCarta.input_pickable = habilitada
	if not habilitada:
		_en_nota_cama = false
		_en_area_carta = false
		jugador_cerca_nota = false
	_actualizar_contorno_carta()

func _interactuar_con_cama():
	var dialogos_cama: Array[String] = [
		"Sherlyn: No tengo nada de sueño.",
		"Sherlyn: Dormir se ha vuelto una causa perdida."
	]
	CajaDialogo.mostrar_secuencia(dialogos_cama)
	_actualizar_contorno_cama()

func _interactuar_con_libro():
	Global.libros_revisados_cuartoprota = true
	_actualizar_estado_carta_hermana()
	var dialogos_libro: Array[String] = [
		"Sherlyn: De verdad me da pereza la tarea ahora.",
		"Sherlyn: Quizás algún día termine la tarea."
	]
	CajaDialogo.mostrar_secuencia(dialogos_libro)
	_actualizar_contorno_libro()

func _interactuar_con_gato():
	Global.gato_revisado_cuartoprota = true
	_actualizar_estado_carta_hermana()
	$AudioGato.play()
	if interacciones_gato == 0:
		CajaDialogo.mostrar_dialogo("Sherlyn: Mi gatita Luna.")
		interacciones_gato = 1
	elif interacciones_gato == 1:
		var dialogos_luna: Array[String] = [
			"Sherlyn: Siempre está ahí durmiendo la floja...",
			"Sherlyn: ...cómo me gustaría ser ella."
		]
		CajaDialogo.mostrar_secuencia(dialogos_luna)
		interacciones_gato = 2
	else:
		CajaDialogo.mostrar_dialogo("Sherlyn: Solo mi gatita me entiende.")
		interacciones_gato = 0
	_actualizar_contorno_gato()

func _abrir_inspeccion_cajon():
	Global.cajon_revisado_cuartoprota = true
	_actualizar_estado_carta_hermana()
	examinando_cajon = true
	Global.bloqueando_menu_inventario = true
	$InspeccionCajon.visible = true
	_actualizar_contorno_cajon()
	$Jugador.set_physics_process(false)
	$Jugador.velocity = Vector2.ZERO
	$Jugador/Animacion.play("idle")
	if $Jugador/AudioPasos.playing and not $Jugador/AudioPasos.stream_paused:
		$Jugador/AudioPasos.stream_paused = true
	CajaDialogo.mostrar_dialogo("Sherlyn: Está completamente vacío... por ahora.")

func _cerrar_inspeccion_cajon():
	_cerrando_cajon = true
	$InspeccionCajon.visible = false
	Global.bloqueando_menu_inventario = false
	$Jugador.set_physics_process(true)
	await get_tree().create_timer(0.15).timeout
	if is_inside_tree():
		examinando_cajon = false
		_cerrando_cajon = false
		_actualizar_contorno_cajon()
		_actualizar_contorno_carta()

func _exit_tree():
	if examinando_cajon or nota_abierta:
		Global.bloqueando_menu_inventario = false

func _unhandled_input(event):
	if get_tree().paused or _esperando_dialogo_nieve or (CajaDialogo.visible and not nota_abierta):
		return
	var presiono_interaccion: bool = event.is_action_pressed("interactuar") or event.is_action_pressed("ui_accept")
	var presiono_cancelar: bool = event.is_action_pressed("ui_cancel")

	if examinando_cajon:
		if not _cerrando_cajon and (presiono_interaccion or presiono_cancelar):
			get_viewport().set_input_as_handled()
			_cerrar_inspeccion_cajon()
		return
	if nota_abierta and (presiono_interaccion or presiono_cancelar):
		# Si la nota ya estaba abierta, la cerramos
		$UINota.visible = false
		nota_abierta = false
		Global.bloqueando_menu_inventario = false
		_actualizar_contorno_carta()
		get_viewport().set_input_as_handled()
		print("Nota cerrada.")

		var primera_lectura: bool = not Global.nota_leida
		Global.nota_leida = true
		Global.carta_hermana_leida = true
		$Nieve.visible = true
		$Nieve.emitting = true
		if not $AudioNieve.playing:
			$AudioNieve.play()
		if primera_lectura:
			if not Global.tiene_objeto("llave_hermana"):
				Global.cambiar_pensamiento("Mamá debió dejar la llave del cuarto de mi hermana por alguna parte de la casa...")
			_esperando_dialogo_nieve = true
			await get_tree().create_timer(0.5).timeout
			_esperando_dialogo_nieve = false
			if is_inside_tree():
				var dialogos_post_carta: Array[String] = [
					"Sherlyn: ¿Qué? ¿Qué es esto?",
					"Sherlyn: Llevo toda la tarde sin verla...",
					"Sherlyn: Tengo que ir a su cuarto.",
					"Sherlyn: ¿Está... nevando...?"
				]
				CajaDialogo.mostrar_secuencia(dialogos_post_carta)
		return
	if presiono_interaccion:
		if Global.busqueda_deshabilitada():
			return
		if jugador_cerca_nota == true and _puede_leer_carta_hermana():
			# Si la nota estaba cerrada y Sherlyn ya revisó gato, libros y cajón
			$UINota.visible = true
			$ModulacionNoche.color = Color(0.15, 0.2, 0.35) # Tono terrorífico
			nota_abierta = true
			Global.carta_hermana_leida = true
			Global.bloqueando_menu_inventario = true
			AmbienteGlobal.iniciar_musica_base()
			_actualizar_contorno_carta()
			get_viewport().set_input_as_handled()
		elif jugador_cerca_gato == true:
			_interactuar_con_gato()
			get_viewport().set_input_as_handled()
		elif jugador_cerca_cama == true:
			_interactuar_con_cama()
			get_viewport().set_input_as_handled()
		elif jugador_cerca_libro == true:
			_interactuar_con_libro()
			get_viewport().set_input_as_handled()
		elif jugador_cerca_cajon == true:
			_abrir_inspeccion_cajon()
			get_viewport().set_input_as_handled()
