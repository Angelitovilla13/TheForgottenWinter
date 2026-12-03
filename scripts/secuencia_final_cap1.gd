extends CanvasLayer

const FRASES_BLANCO: Array[Dictionary] = [
	{"texto": "¿Por qué todos me odian de repente?", "hold": 3.2},
	{"texto": "¿Por qué?", "hold": 2.8},
	{"texto": "¿Por qué me abandonó?...", "hold": 3.2},
]
const FRASE_FINAL: String = "Voy a saber qué está pasando."
const RUTA_MENU_PRINCIPAL: String = "res://escenas/main.tscn"
const DURACION_FUNDIDO_BLANCO: float = 4.8
const PAUSA_EN_BLANCO_INICIAL: float = 2.8

@onready var fondo_blanco: ColorRect = $FondoBlanco
@onready var fondo_negro: ColorRect = $FondoNegro
@onready var label_frase: Label = $ContenedorFrase/LabelFrase
@onready var contenedor_fin: CenterContainer = $ContenedorFin
@onready var label_titulo_fin: Label = $ContenedorFin/CajaFin/LabelTituloFin
@onready var boton_volver_menu: Button = $ContenedorFin/CajaFin/BotonVolverMenu
@onready var sonido_abrir_puerta: AudioStreamPlayer = $SonidoAbrirPuerta
@onready var sonido_respiracion: AudioStreamPlayer = $SonidoRespiracion

var _en_curso: bool = false
var _puede_avanzar_frase: bool = false
var _salto_frase_solicitado: bool = false
var _esperando_confirmar_menu: bool = false
var _saliendo_al_menu: bool = false


func _ready() -> void:
	layer = 120
	visible = false
	_aplicar_estilos()
	if not boton_volver_menu.pressed.is_connected(_on_boton_volver_menu_pressed):
		boton_volver_menu.pressed.connect(_on_boton_volver_menu_pressed)


func iniciar_secuencia() -> void:
	if _en_curso:
		return
	_en_curso = true
	_puede_avanzar_frase = false
	_salto_frase_solicitado = false
	_esperando_confirmar_menu = false
	_saliendo_al_menu = false

	Global.bloqueando_menu_inventario = true
	Global.en_secuencia_final = true
	if is_instance_valid(InventarioUI) and InventarioUI.contenedor_menu.visible:
		InventarioUI.cerrar()
	if is_instance_valid(CajaDialogo) and CajaDialogo.visible:
		CajaDialogo.visible = false
		CajaDialogo.set_process_unhandled_input(false)

	fondo_blanco.visible = true
	fondo_blanco.modulate.a = 0.0
	fondo_negro.visible = false
	fondo_negro.modulate.a = 0.0
	label_frase.text = ""
	label_frase.modulate.a = 0.0
	contenedor_fin.visible = false
	label_titulo_fin.modulate.a = 0.0
	boton_volver_menu.visible = false
	boton_volver_menu.modulate.a = 0.0

	visible = true

	# 1. Sonido de puerta abriéndose + ventisca (vientonievefinal fade-in 2.0s) + fundido lento a blanco (4.8s)
	sonido_abrir_puerta.play()
	AmbienteGlobal.activar_ventisca_final()

	var tw_blanco: Tween = create_tween()
	tw_blanco.tween_property(fondo_blanco, "modulate:a", 1.0, DURACION_FUNDIDO_BLANCO).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw_blanco.finished
	if not is_inside_tree():
		return

	# Pausa en blanco puro escuchando la ventisca antes de la primera frase (2.8s)
	await get_tree().create_timer(PAUSA_EN_BLANCO_INICIAL).timeout
	if not is_inside_tree():
		return

	# 2. Frases cinematográficas sobre blanco puro (sin caja de diálogo)
	for item in FRASES_BLANCO:
		var texto: String = str(item["texto"])
		var dur_hold: float = float(item["hold"])
		await _mostrar_frase(texto, 0.6, dur_hold, 0.5)
		if not is_inside_tree():
			return

	# 3. Pausa de llanto / respiración (0.4s de blanco puro + respiracionprota nítida)
	await get_tree().create_timer(0.4).timeout
	if not is_inside_tree():
		return

	var inicio_resp_ms: int = Time.get_ticks_msec()
	if sonido_respiracion.stream != null:
		sonido_respiracion.play()
		await sonido_respiracion.finished
		if not is_inside_tree():
			return
	var transcurrido_seg: float = float(Time.get_ticks_msec() - inicio_resp_ms) / 1000.0
	var restante_minimo: float = max(0.0, 2.0 - transcurrido_seg)
	if restante_minimo > 0.0:
		await get_tree().create_timer(restante_minimo).timeout
		if not is_inside_tree():
			return

	# 4. Última frase sobre blanco
	await _mostrar_frase(FRASE_FINAL, 0.7, 3.0, 0.8)
	if not is_inside_tree():
		return

	# 5. Transición a negro puro y pantalla "Fin Capítulo 1"
	AmbienteGlobal.detener_ventisca_final()

	fondo_negro.visible = true
	fondo_negro.modulate.a = 0.0
	var tw_negro: Tween = create_tween()
	tw_negro.tween_property(fondo_negro, "modulate:a", 1.0, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw_negro.finished
	if not is_inside_tree():
		return

	contenedor_fin.visible = true
	label_titulo_fin.modulate.a = 0.0
	var tw_titulo: Tween = create_tween()
	tw_titulo.tween_property(label_titulo_fin, "modulate:a", 1.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw_titulo.finished
	if not is_inside_tree():
		return

	await get_tree().create_timer(2.0).timeout
	if not is_inside_tree():
		return

	boton_volver_menu.visible = true
	boton_volver_menu.modulate.a = 0.0
	boton_volver_menu.call_deferred("grab_focus")
	var tw_boton: Tween = create_tween()
	tw_boton.tween_property(boton_volver_menu, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw_boton.finished
	if not is_inside_tree():
		return

	_esperando_confirmar_menu = true


func _mostrar_frase(texto: String, dur_in: float, dur_hold: float, dur_out: float) -> void:
	label_frase.text = texto
	label_frase.modulate.a = 0.0
	label_frase.pivot_offset = Vector2(0.0, label_frase.size.y)
	label_frase.position = Vector2(randf_range(-2.0, 5.0), randf_range(-4.0, 2.0))
	label_frase.rotation = deg_to_rad(randf_range(-0.9, 0.9))
	_puede_avanzar_frase = false
	_salto_frase_solicitado = false

	var tw_in: Tween = create_tween()
	tw_in.tween_property(label_frase, "modulate:a", 1.0, dur_in).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw_in.finished
	if not is_inside_tree():
		return

	var tiempo_visible: float = 0.0
	while tiempo_visible < dur_hold and is_inside_tree():
		if tiempo_visible >= 1.0:
			_puede_avanzar_frase = true
			if _salto_frase_solicitado:
				break
		await get_tree().process_frame
		tiempo_visible += get_process_delta_time()

	_puede_avanzar_frase = false
	_salto_frase_solicitado = false
	if not is_inside_tree():
		return

	var tw_out: Tween = create_tween()
	tw_out.tween_property(label_frase, "modulate:a", 0.0, dur_out).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw_out.finished


func _input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return

	var es_confirmacion: bool = (
		event.is_action_pressed("interactuar", false)
		or event.is_action_pressed("ui_accept", false)
		or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	)

	if _esperando_confirmar_menu and not _saliendo_al_menu and es_confirmacion:
		get_viewport().set_input_as_handled()
		_volver_al_menu()
		return

	if _puede_avanzar_frase and es_confirmacion:
		get_viewport().set_input_as_handled()
		_salto_frase_solicitado = true
		return

	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	Global.en_secuencia_final = false


func _on_boton_volver_menu_pressed() -> void:
	if _esperando_confirmar_menu and not _saliendo_al_menu:
		_volver_al_menu()


func _volver_al_menu() -> void:
	if _saliendo_al_menu:
		return
	_saliendo_al_menu = true
	_esperando_confirmar_menu = false

	var tw_salida: Tween = create_tween()
	tw_salida.set_parallel(true)
	tw_salida.tween_property(label_titulo_fin, "modulate:a", 0.0, 0.7)
	tw_salida.tween_property(boton_volver_menu, "modulate:a", 0.0, 0.7)
	await tw_salida.finished
	if not is_inside_tree():
		return

	AmbienteGlobal.detener_todo()
	Global.reiniciar_estado()
	get_tree().call_deferred("change_scene_to_file", RUTA_MENU_PRINCIPAL)


func _aplicar_estilos() -> void:
	var fuente_manuscrita := SystemFont.new()
	fuente_manuscrita.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Caveat", "Gabriola"])
	fuente_manuscrita.allow_system_fallback = true

	label_frase.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label_frase.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label_frase.add_theme_font_override("font", fuente_manuscrita)
	label_frase.add_theme_color_override("font_color", Color("#24211E"))
	label_frase.add_theme_font_size_override("font_size", 22)
	label_frase.add_theme_constant_override("line_spacing", 6)

	label_titulo_fin.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
	label_titulo_fin.add_theme_font_size_override("font_size", 46)

	var estilo_normal := StyleBoxFlat.new()
	estilo_normal.bg_color = Color(1.0, 1.0, 1.0, 0.04)
	estilo_normal.border_color = Color(0.82, 0.82, 0.82, 0.35)
	estilo_normal.set_border_width_all(1)
	estilo_normal.set_corner_radius_all(6)
	estilo_normal.content_margin_left = 22
	estilo_normal.content_margin_top = 10
	estilo_normal.content_margin_right = 22
	estilo_normal.content_margin_bottom = 10

	var estilo_activo := StyleBoxFlat.new()
	estilo_activo.bg_color = Color(1.0, 1.0, 1.0, 0.12)
	estilo_activo.border_color = Color(0.96, 0.96, 0.96, 0.75)
	estilo_activo.set_border_width_all(1)
	estilo_activo.set_corner_radius_all(6)
	estilo_activo.content_margin_left = 22
	estilo_activo.content_margin_top = 10
	estilo_activo.content_margin_right = 22
	estilo_activo.content_margin_bottom = 10

	boton_volver_menu.add_theme_stylebox_override("normal", estilo_normal)
	boton_volver_menu.add_theme_stylebox_override("hover", estilo_activo)
	boton_volver_menu.add_theme_stylebox_override("focus", estilo_activo)
	boton_volver_menu.add_theme_stylebox_override("pressed", estilo_activo)
	boton_volver_menu.add_theme_color_override("font_color", Color(0.84, 0.84, 0.84, 0.92))
	boton_volver_menu.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	boton_volver_menu.add_theme_color_override("font_focus_color", Color(1.0, 1.0, 1.0, 1.0))
	boton_volver_menu.add_theme_font_size_override("font_size", 16)
