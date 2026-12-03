extends CanvasLayer

signal desbloqueado
signal cerrado

const COMBINACION_CORRECTA: Array[int] = [1, 4, 2, 3]
const CANTIDAD_RUEDAS: int = 4
const DURACION_CLIC_GIRO: float = 0.24
const DURACION_FADE_GIRO: float = 0.06

const COLOR_FLECHA_ACTIVA := Color(0.98, 0.86, 0.56, 0.96)
const COLOR_FLECHA_INACTIVA := Color(0.72, 0.62, 0.48, 0.35)
const COLOR_FLECHA_HOVER := Color(1.0, 0.95, 0.78, 1.0)
const COLOR_TEXTO_ACTIVO := Color(0.09, 0.05, 0.03, 0.98)
const COLOR_TEXTO_SECUNDARIO := Color(0.12, 0.07, 0.05, 0.42)

@onready var capa_ruedas: Control = $ContenedorCandado/AreaCandado/CapaRuedas
@onready var label_controles: Label = $LabelControles
@onready var sonido_giro: AudioStreamPlayer = $SonidoGiro
@onready var sonido_desbloqueo: AudioStreamPlayer = $SonidoDesbloqueo

var digitos: Array[int] = [0, 0, 0, 0]
var rueda_activa: int = 0

var _bloqueado: bool = false
var _puede_interactuar: bool = false
var _token_apertura: int = 0
var _volumen_giro_original: float = -4.0
var _tween_giro_audio: Tween = null
var _tweens_ruedas: Array[Tween] = [null, null, null, null]

var _ventanas: Array[Control] = []
var _carruseles: Array[Control] = []
var _labels_arriba: Array[Label] = []
var _labels_centro: Array[Label] = []
var _labels_abajo: Array[Label] = []
var _bordes: Array[Panel] = []
var _botones_arriba: Array[Button] = []
var _botones_abajo: Array[Button] = []

var _estilo_borde_normal: StyleBoxFlat
var _estilo_borde_activo: StyleBoxFlat
var _estilo_borde_exito: StyleBoxFlat
var _estilo_flecha_vacio: StyleBoxEmpty


func _ready() -> void:
	visible = false
	_volumen_giro_original = sonido_giro.volume_db
	_preparar_estilos()
	_construir_ruedas()
	_refrescar_todas_las_ruedas()
	_actualizar_resaltado_ruedas()


func abrir() -> void:
	if visible:
		return
	_bloqueado = false
	_puede_interactuar = false
	_token_apertura += 1
	var token_actual: int = _token_apertura
	visible = true
	_refrescar_todas_las_ruedas()
	_actualizar_resaltado_ruedas()
	await get_tree().create_timer(0.14).timeout
	if is_inside_tree() and visible and not _bloqueado and _token_apertura == token_actual:
		_puede_interactuar = true


func cerrar(emitir_senal: bool = true) -> void:
	if not visible:
		return
	_token_apertura += 1
	_puede_interactuar = false
	_detener_sonido_giro()
	visible = false
	if emitir_senal:
		cerrado.emit()


func _input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return

	if _bloqueado:
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return

	if CajaDialogo.visible or not _puede_interactuar:
		return

	if event.is_action_pressed("ui_cancel", false):
		get_viewport().set_input_as_handled()
		cerrar(true)
		return

	if event.is_action_pressed("ui_left", false):
		get_viewport().set_input_as_handled()
		cambiar_rueda(-1)
		return

	if event.is_action_pressed("ui_right", false):
		get_viewport().set_input_as_handled()
		cambiar_rueda(1)
		return

	if event.is_action_pressed("ui_up", false):
		get_viewport().set_input_as_handled()
		girar_rueda(rueda_activa, 1)
		return

	if event.is_action_pressed("ui_down", false):
		get_viewport().set_input_as_handled()
		girar_rueda(rueda_activa, -1)
		return

	if event.is_action_pressed("interactuar", false) or event.is_action_pressed("ui_accept", false):
		get_viewport().set_input_as_handled()


func cambiar_rueda(delta: int) -> void:
	if _bloqueado:
		return
	rueda_activa = (rueda_activa + delta + CANTIDAD_RUEDAS) % CANTIDAD_RUEDAS
	_actualizar_resaltado_ruedas()


func girar_rueda(indice: int, delta: int) -> void:
	if _bloqueado or indice < 0 or indice >= CANTIDAD_RUEDAS:
		return
	rueda_activa = indice
	digitos[indice] = (digitos[indice] + delta + 10) % 10
	_actualizar_textos_rueda(indice)
	_actualizar_resaltado_ruedas()
	_animar_giro_rueda(indice, delta)
	_reproducir_sonido_giro()
	_verificar_combinacion()


func _verificar_combinacion() -> void:
	if digitos == COMBINACION_CORRECTA:
		_ejecutar_desbloqueo()


func _ejecutar_desbloqueo() -> void:
	_bloqueado = true
	_puede_interactuar = false
	for i in range(CANTIDAD_RUEDAS):
		_bordes[i].add_theme_stylebox_override("panel", _estilo_borde_exito)
		_botones_arriba[i].modulate = COLOR_FLECHA_HOVER
		_botones_abajo[i].modulate = COLOR_FLECHA_HOVER

	await get_tree().create_timer(0.3).timeout
	if not is_inside_tree():
		return

	_detener_sonido_giro()
	sonido_desbloqueo.play()
	await sonido_desbloqueo.finished
	if not is_inside_tree():
		return

	Global.baul_desbloqueado = true
	visible = false
	_bloqueado = false
	desbloqueado.emit()


func _reproducir_sonido_giro() -> void:
	if _tween_giro_audio != null and _tween_giro_audio.is_valid():
		_tween_giro_audio.kill()
	sonido_giro.stop()
	sonido_giro.volume_db = _volumen_giro_original
	sonido_giro.pitch_scale = randf_range(0.95, 1.05)
	sonido_giro.play(0.0)

	var espera: float = max(0.05, DURACION_CLIC_GIRO - DURACION_FADE_GIRO)
	_tween_giro_audio = create_tween()
	_tween_giro_audio.tween_interval(espera)
	_tween_giro_audio.tween_property(sonido_giro, "volume_db", -45.0, DURACION_FADE_GIRO)
	_tween_giro_audio.tween_callback(func():
		if is_instance_valid(sonido_giro):
			sonido_giro.stop()
			sonido_giro.volume_db = _volumen_giro_original
	)


func _detener_sonido_giro() -> void:
	if _tween_giro_audio != null and _tween_giro_audio.is_valid():
		_tween_giro_audio.kill()
	_tween_giro_audio = null
	if is_instance_valid(sonido_giro):
		sonido_giro.stop()
		sonido_giro.volume_db = _volumen_giro_original


func _preparar_estilos() -> void:
	_estilo_borde_normal = StyleBoxFlat.new()
	_estilo_borde_normal.bg_color = Color(0, 0, 0, 0)
	_estilo_borde_normal.border_color = Color(0.08, 0.05, 0.03, 0.75)
	_estilo_borde_normal.set_border_width_all(1)
	_estilo_borde_normal.set_corner_radius_all(2)

	_estilo_borde_activo = StyleBoxFlat.new()
	_estilo_borde_activo.bg_color = Color(1.0, 0.88, 0.56, 0.09)
	_estilo_borde_activo.border_color = Color(0.98, 0.84, 0.46, 0.96)
	_estilo_borde_activo.set_border_width_all(2)
	_estilo_borde_activo.set_corner_radius_all(2)

	_estilo_borde_exito = StyleBoxFlat.new()
	_estilo_borde_exito.bg_color = Color(1.0, 0.92, 0.62, 0.18)
	_estilo_borde_exito.border_color = Color(1.0, 0.94, 0.64, 1.0)
	_estilo_borde_exito.set_border_width_all(2)
	_estilo_borde_exito.set_corner_radius_all(2)

	_estilo_flecha_vacio = StyleBoxEmpty.new()

	label_controles.add_theme_color_override("font_color", Color(0.88, 0.82, 0.72, 0.9))
	label_controles.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label_controles.add_theme_constant_override("outline_size", 4)
	label_controles.add_theme_font_size_override("font_size", 14)


func _crear_textura_rodillo() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.16, 0.48, 0.82, 1.0])
	grad.colors = PackedColorArray([
		Color(0.18, 0.11, 0.08, 1.0),
		Color(0.45, 0.31, 0.23, 1.0),
		Color(0.62, 0.46, 0.35, 1.0),
		Color(0.40, 0.27, 0.20, 1.0),
		Color(0.16, 0.10, 0.08, 1.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 4
	tex.height = 64
	tex.fill_from = Vector2(0.0, 0.0)
	tex.fill_to = Vector2(0.0, 1.0)
	return tex


func _construir_ruedas() -> void:
	var tex_metal: GradientTexture2D = _crear_textura_rodillo()

	for i in range(CANTIDAD_RUEDAS):
		var ventana: Control = capa_ruedas.get_node("VentanaRueda%d" % i)
		ventana.clip_contents = true
		ventana.mouse_filter = Control.MOUSE_FILTER_STOP
		ventana.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var fondo_metal := TextureRect.new()
		fondo_metal.name = "FondoMetal"
		fondo_metal.set_anchors_preset(Control.PRESET_FULL_RECT)
		fondo_metal.texture = tex_metal
		fondo_metal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fondo_metal.stretch_mode = TextureRect.STRETCH_SCALE
		fondo_metal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ventana.add_child(fondo_metal)

		var carrusel := Control.new()
		carrusel.name = "Carrusel"
		carrusel.set_anchors_preset(Control.PRESET_FULL_RECT)
		carrusel.pivot_offset_ratio = Vector2(0.5, 0.5)
		carrusel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ventana.add_child(carrusel)

		var lbl_arriba: Label = _crear_label_digito("LabelArriba", -0.06, 0.30, 11, COLOR_TEXTO_SECUNDARIO)
		var lbl_centro: Label = _crear_label_digito("LabelCentro", 0.20, 0.80, 19, COLOR_TEXTO_ACTIVO)
		lbl_centro.add_theme_color_override("font_outline_color", Color(0.78, 0.62, 0.45, 0.35))
		lbl_centro.add_theme_constant_override("outline_size", 1)
		var lbl_abajo: Label = _crear_label_digito("LabelAbajo", 0.70, 1.06, 11, COLOR_TEXTO_SECUNDARIO)

		carrusel.add_child(lbl_arriba)
		carrusel.add_child(lbl_centro)
		carrusel.add_child(lbl_abajo)

		var borde := Panel.new()
		borde.name = "BordeActivo"
		borde.set_anchors_preset(Control.PRESET_FULL_RECT)
		borde.mouse_filter = Control.MOUSE_FILTER_IGNORE
		borde.add_theme_stylebox_override("panel", _estilo_borde_normal)
		ventana.add_child(borde)

		ventana.mouse_entered.connect(_on_rueda_hover.bind(i))
		ventana.gui_input.connect(_on_ventana_gui_input.bind(i))

		var btn_arriba: Button = capa_ruedas.get_node("BotonArriba%d" % i)
		var btn_abajo: Button = capa_ruedas.get_node("BotonAbajo%d" % i)
		_configurar_boton_flecha(btn_arriba, i, 1)
		_configurar_boton_flecha(btn_abajo, i, -1)

		_ventanas.append(ventana)
		_carruseles.append(carrusel)
		_labels_arriba.append(lbl_arriba)
		_labels_centro.append(lbl_centro)
		_labels_abajo.append(lbl_abajo)
		_bordes.append(borde)
		_botones_arriba.append(btn_arriba)
		_botones_abajo.append(btn_abajo)


func _crear_label_digito(nombre: String, top_anchor: float, bot_anchor: float, tamano: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.name = nombre
	lbl.anchor_left = 0.0
	lbl.anchor_right = 1.0
	lbl.anchor_top = top_anchor
	lbl.anchor_bottom = bot_anchor
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", tamano)
	return lbl


func _configurar_boton_flecha(btn: Button, indice: int, delta: int) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", _estilo_flecha_vacio)
	btn.add_theme_stylebox_override("hover", _estilo_flecha_vacio)
	btn.add_theme_stylebox_override("pressed", _estilo_flecha_vacio)
	btn.add_theme_stylebox_override("focus", _estilo_flecha_vacio)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.94, 0.72))
	btn.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	btn.add_theme_constant_override("outline_size", 4)
	btn.add_theme_font_size_override("font_size", 15)
	btn.pressed.connect(_on_boton_flecha_pressed.bind(indice, delta))
	btn.mouse_entered.connect(_on_boton_flecha_hover.bind(btn, indice))
	btn.mouse_exited.connect(_actualizar_resaltado_ruedas)


func _on_boton_flecha_hover(btn: Button, indice: int) -> void:
	if _bloqueado or not visible:
		return
	rueda_activa = indice
	_actualizar_resaltado_ruedas()
	btn.modulate = COLOR_FLECHA_HOVER


func _on_rueda_hover(indice: int) -> void:
	if _bloqueado or not visible:
		return
	rueda_activa = indice
	_actualizar_resaltado_ruedas()


func _on_boton_flecha_pressed(indice: int, delta: int) -> void:
	if _bloqueado or not visible or not _puede_interactuar or CajaDialogo.visible:
		return
	girar_rueda(indice, delta)


func _on_ventana_gui_input(event: InputEvent, indice: int) -> void:
	if _bloqueado or not visible or not _puede_interactuar or CajaDialogo.visible:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			get_viewport().set_input_as_handled()
			girar_rueda(indice, 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			get_viewport().set_input_as_handled()
			girar_rueda(indice, -1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			var mitad_y: float = _ventanas[indice].size.y * 0.5
			var delta: int = 1 if event.position.y < mitad_y else -1
			girar_rueda(indice, delta)


func _refrescar_todas_las_ruedas() -> void:
	for i in range(CANTIDAD_RUEDAS):
		_actualizar_textos_rueda(i)


func _actualizar_textos_rueda(indice: int) -> void:
	var val: int = digitos[indice]
	_labels_arriba[indice].text = str((val - 1 + 10) % 10)
	_labels_centro[indice].text = str(val)
	_labels_abajo[indice].text = str((val + 1) % 10)


func _actualizar_resaltado_ruedas() -> void:
	if _bloqueado:
		return
	for i in range(CANTIDAD_RUEDAS):
		var es_activa: bool = (i == rueda_activa)
		_bordes[i].add_theme_stylebox_override("panel", _estilo_borde_activo if es_activa else _estilo_borde_normal)
		var color_flecha: Color = COLOR_FLECHA_ACTIVA if es_activa else COLOR_FLECHA_INACTIVA
		_botones_arriba[i].modulate = color_flecha
		_botones_abajo[i].modulate = color_flecha


func _animar_giro_rueda(indice: int, delta: int) -> void:
	var tw: Tween = _tweens_ruedas[indice]
	if tw != null and tw.is_valid():
		tw.kill()
	var carrusel: Control = _carruseles[indice]
	carrusel.position.y = float(delta) * 11.0
	carrusel.scale = Vector2(0.94, 0.88)
	var nuevo_tw: Tween = create_tween()
	nuevo_tw.set_parallel(true)
	nuevo_tw.tween_property(carrusel, "position:y", 0.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	nuevo_tw.tween_property(carrusel, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tweens_ruedas[indice] = nuevo_tw


func _exit_tree() -> void:
	_detener_sonido_giro()
	for tw in _tweens_ruedas:
		if tw != null and tw.is_valid():
			tw.kill()
	if is_instance_valid(sonido_desbloqueo) and sonido_desbloqueo.playing:
		sonido_desbloqueo.stop()
