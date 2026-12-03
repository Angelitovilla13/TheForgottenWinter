extends CanvasLayer

const CANTIDAD_SLOTS := 12
const COLUMNAS_GRID := 6
const RUTA_NOTA_PISTAS_DEFECTO := "res://assets/objetos/notapistas.webp"

@onready var contenedor_menu: Control = $ContenedorMenu
@onready var panel_principal: PanelContainer = $ContenedorMenu/Centro/PanelPrincipal
@onready var contenido: VBoxContainer = $ContenedorMenu/Centro/PanelPrincipal/Contenido
@onready var subtitulo_pensamiento: Label = $ContenedorMenu/Centro/PanelPrincipal/Contenido/SubtituloPensamiento
@onready var label_pensamiento: Label = $ContenedorMenu/Centro/PanelPrincipal/Contenido/LabelPensamiento
@onready var separador_superior: HSeparator = $ContenedorMenu/Centro/PanelPrincipal/Contenido/SeparadorSuperior
@onready var cuadricula_slots: GridContainer = $ContenedorMenu/Centro/PanelPrincipal/Contenido/CuadriculaSlots
@onready var separador_inferior: HSeparator = $ContenedorMenu/Centro/PanelPrincipal/Contenido/SeparadorInferior
@onready var label_nombre: Label = $ContenedorMenu/Centro/PanelPrincipal/Contenido/DetalleObjeto/LabelNombre
@onready var label_descripcion: Label = $ContenedorMenu/Centro/PanelPrincipal/Contenido/DetalleObjeto/LabelDescripcion
@onready var boton_leer: Button = $ContenedorMenu/Centro/PanelPrincipal/Contenido/DetalleObjeto/BotonLeer
@onready var label_controles: Label = $ContenedorMenu/Centro/PanelPrincipal/Contenido/LabelControles

@onready var visor_nota: Control = $VisorNota
@onready var imagen_visor_nota: TextureRect = $VisorNota/ImagenVisorNota
@onready var label_cerrar_visor: Label = $VisorNota/LabelCerrarVisor

@onready var toast_notificacion: PanelContainer = $ToastNotificacion
@onready var icono_toast: TextureRect = $ToastNotificacion/FilaToast/IconoToast
@onready var texto_toast: Label = $ToastNotificacion/FilaToast/TextoToast

var _slots: Array[Button] = []
var _iconos_slots: Array[TextureRect] = []
var _estilo_slot_normal: StyleBoxFlat
var _estilo_slot_resaltado: StyleBoxFlat
var _estilo_slot_usado_normal: StyleBoxFlat
var _estilo_slot_usado_resaltado: StyleBoxFlat
var _material_usado: ShaderMaterial
var _slot_seleccionado: int = 0
var _jugador_bloqueado: Node = null
var _physics_previo_jugador: bool = true
var _tween_toast: Tween = null
var _puede_cerrar_visor: bool = false
var _visor_token: int = 0


func _ready() -> void:
	layer = 50
	contenedor_menu.visible = false
	visor_nota.visible = false
	boton_leer.visible = false
	toast_notificacion.visible = false
	toast_notificacion.modulate.a = 0.0

	_aplicar_estilos()
	_construir_slots()

	if not boton_leer.pressed.is_connected(_on_boton_leer_pressed):
		boton_leer.pressed.connect(_on_boton_leer_pressed)
	if not Global.inventario_actualizado.is_connected(_on_inventario_actualizado):
		Global.inventario_actualizado.connect(_on_inventario_actualizado)
	if not Global.objeto_recogido.is_connected(_on_objeto_recogido):
		Global.objeto_recogido.connect(_on_objeto_recogido)
	if not Global.pensamiento_actualizado.is_connected(_on_pensamiento_actualizado):
		Global.pensamiento_actualizado.connect(_on_pensamiento_actualizado)

	_refrescar_vista()


func _input(event: InputEvent) -> void:
	if get_tree().paused:
		return

	var presiono_inventario: bool = event.is_action_pressed("abrir_inventario") or event.is_action_pressed("inventario")
	var presiono_interaccion: bool = event.is_action_pressed("interactuar") or event.is_action_pressed("ui_accept")
	var presiono_cancelar: bool = event.is_action_pressed("ui_cancel")

	if visor_nota.visible:
		var presiono_cerrar_visor: bool = presiono_interaccion or presiono_cancelar or presiono_inventario
		var hizo_clic_visor: bool = (
			event is InputEventMouseButton
			and event.pressed
			and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT)
		)
		if presiono_cerrar_visor or hizo_clic_visor:
			get_viewport().set_input_as_handled()
			if _puede_cerrar_visor:
				_cerrar_visor_nota()
		elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return

	if contenedor_menu.visible:
		if presiono_inventario or presiono_cancelar:
			get_viewport().set_input_as_handled()
			cerrar()
			return

		if presiono_interaccion:
			var objeto_sel: Dictionary = _obtener_objeto_seleccionado()
			if _obtener_ruta_lectura(objeto_sel) != "":
				get_viewport().set_input_as_handled()
				_abrir_visor_nota(objeto_sel)
				return
		return

	if presiono_inventario:
		if CajaDialogo.visible or Global.bloqueando_menu_inventario or Global.en_secuencia_final:
			return
		if _obtener_jugador() == null:
			return
		get_viewport().set_input_as_handled()
		abrir()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if visor_nota.visible or contenedor_menu.visible:
		if event.is_action_pressed("interactuar") or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()


func abrir() -> void:
	if contenedor_menu.visible:
		return
	_bloquear_jugador()
	_slot_seleccionado = 0
	_visor_token += 1
	_puede_cerrar_visor = false
	visor_nota.visible = false
	_refrescar_vista()
	contenedor_menu.visible = true
	if not _slots.is_empty():
		_slots[0].call_deferred("grab_focus")


func cerrar() -> void:
	if not contenedor_menu.visible:
		return
	_visor_token += 1
	_puede_cerrar_visor = false
	visor_nota.visible = false
	contenedor_menu.visible = false
	_restaurar_jugador()


func _aplicar_estilos() -> void:
	var estilo_panel := StyleBoxFlat.new()
	estilo_panel.bg_color = Color(0.11, 0.09, 0.08, 0.94)
	estilo_panel.border_color = Color(0.68, 0.56, 0.42, 0.85)
	estilo_panel.set_border_width_all(2)
	estilo_panel.set_corner_radius_all(8)
	estilo_panel.content_margin_left = 20
	estilo_panel.content_margin_top = 18
	estilo_panel.content_margin_right = 20
	estilo_panel.content_margin_bottom = 16
	panel_principal.add_theme_stylebox_override("panel", estilo_panel)

	var estilo_toast := StyleBoxFlat.new()
	estilo_toast.bg_color = Color(0.11, 0.09, 0.08, 0.94)
	estilo_toast.border_color = Color(0.68, 0.56, 0.42, 0.85)
	estilo_toast.set_border_width_all(2)
	estilo_toast.set_corner_radius_all(8)
	estilo_toast.content_margin_left = 14
	estilo_toast.content_margin_top = 10
	estilo_toast.content_margin_right = 16
	estilo_toast.content_margin_bottom = 10
	toast_notificacion.add_theme_stylebox_override("panel", estilo_toast)

	var estilo_sep := StyleBoxLine.new()
	estilo_sep.color = Color(0.68, 0.56, 0.42, 0.32)
	estilo_sep.thickness = 1
	separador_superior.add_theme_stylebox_override("separator", estilo_sep)
	separador_inferior.add_theme_stylebox_override("separator", estilo_sep)

	contenido.add_theme_constant_override("separation", 8)
	cuadricula_slots.columns = COLUMNAS_GRID
	cuadricula_slots.add_theme_constant_override("h_separation", 10)
	cuadricula_slots.add_theme_constant_override("v_separation", 10)

	subtitulo_pensamiento.add_theme_color_override("font_color", Color(0.76, 0.65, 0.52, 0.9))
	subtitulo_pensamiento.add_theme_font_size_override("font_size", 12)

	label_pensamiento.add_theme_color_override("font_color", Color(0.92, 0.86, 0.76))
	label_pensamiento.add_theme_font_size_override("font_size", 15)

	label_nombre.add_theme_color_override("font_color", Color(0.93, 0.76, 0.48))
	label_nombre.add_theme_font_size_override("font_size", 15)

	label_descripcion.add_theme_color_override("font_color", Color(0.84, 0.79, 0.72))
	label_descripcion.add_theme_font_size_override("font_size", 13)

	label_controles.add_theme_color_override("font_color", Color(0.66, 0.58, 0.49, 0.85))
	label_controles.add_theme_font_size_override("font_size", 12)

	texto_toast.add_theme_color_override("font_color", Color(0.94, 0.88, 0.78))
	texto_toast.add_theme_font_size_override("font_size", 14)

	var estilo_boton_leer := StyleBoxFlat.new()
	estilo_boton_leer.bg_color = Color(0.18, 0.14, 0.10, 0.96)
	estilo_boton_leer.border_color = Color(0.82, 0.66, 0.42, 0.9)
	estilo_boton_leer.set_border_width_all(1)
	estilo_boton_leer.set_corner_radius_all(5)
	estilo_boton_leer.content_margin_left = 16
	estilo_boton_leer.content_margin_top = 5
	estilo_boton_leer.content_margin_right = 16
	estilo_boton_leer.content_margin_bottom = 5

	var estilo_boton_leer_hover := StyleBoxFlat.new()
	estilo_boton_leer_hover.bg_color = Color(0.26, 0.20, 0.14, 1.0)
	estilo_boton_leer_hover.border_color = Color(0.95, 0.78, 0.48, 1.0)
	estilo_boton_leer_hover.set_border_width_all(2)
	estilo_boton_leer_hover.set_corner_radius_all(5)
	estilo_boton_leer_hover.content_margin_left = 16
	estilo_boton_leer_hover.content_margin_top = 5
	estilo_boton_leer_hover.content_margin_right = 16
	estilo_boton_leer_hover.content_margin_bottom = 5

	boton_leer.add_theme_stylebox_override("normal", estilo_boton_leer)
	boton_leer.add_theme_stylebox_override("hover", estilo_boton_leer_hover)
	boton_leer.add_theme_stylebox_override("pressed", estilo_boton_leer_hover)
	boton_leer.add_theme_color_override("font_color", Color(0.95, 0.86, 0.70))
	boton_leer.add_theme_color_override("font_hover_color", Color(1.0, 0.93, 0.78))
	boton_leer.add_theme_font_size_override("font_size", 13)

	label_cerrar_visor.add_theme_color_override("font_color", Color(0.88, 0.82, 0.72, 0.92))
	label_cerrar_visor.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label_cerrar_visor.add_theme_constant_override("outline_size", 4)
	label_cerrar_visor.add_theme_font_size_override("font_size", 13)


func _construir_slots() -> void:
	for child in cuadricula_slots.get_children():
		child.queue_free()
	_slots.clear()
	_iconos_slots.clear()

	_estilo_slot_normal = StyleBoxFlat.new()
	_estilo_slot_normal.bg_color = Color(0.07, 0.06, 0.05, 0.9)
	_estilo_slot_normal.border_color = Color(0.42, 0.35, 0.28, 0.65)
	_estilo_slot_normal.set_border_width_all(1)
	_estilo_slot_normal.set_corner_radius_all(6)

	_estilo_slot_resaltado = StyleBoxFlat.new()
	_estilo_slot_resaltado.bg_color = Color(0.16, 0.13, 0.10, 0.95)
	_estilo_slot_resaltado.border_color = Color(0.92, 0.72, 0.42, 0.95)
	_estilo_slot_resaltado.set_border_width_all(2)
	_estilo_slot_resaltado.set_corner_radius_all(6)

	_estilo_slot_usado_normal = StyleBoxFlat.new()
	_estilo_slot_usado_normal.bg_color = Color(0.06, 0.055, 0.05, 0.85)
	_estilo_slot_usado_normal.border_color = Color(0.32, 0.28, 0.24, 0.45)
	_estilo_slot_usado_normal.set_border_width_all(1)
	_estilo_slot_usado_normal.set_corner_radius_all(6)

	_estilo_slot_usado_resaltado = StyleBoxFlat.new()
	_estilo_slot_usado_resaltado.bg_color = Color(0.12, 0.10, 0.09, 0.90)
	_estilo_slot_usado_resaltado.border_color = Color(0.58, 0.50, 0.40, 0.75)
	_estilo_slot_usado_resaltado.set_border_width_all(2)
	_estilo_slot_usado_resaltado.set_corner_radius_all(6)

	var shader_gris := Shader.new()
	shader_gris.code = """
shader_type canvas_item;
void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	float g = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(g), tex.a);
}
"""
	_material_usado = ShaderMaterial.new()
	_material_usado.shader = shader_gris

	for i in range(CANTIDAD_SLOTS):
		var slot := Button.new()
		slot.name = "Slot%d" % i
		slot.custom_minimum_size = Vector2(76, 76)
		slot.focus_mode = Control.FOCUS_ALL
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot.add_theme_stylebox_override("normal", _estilo_slot_normal)
		slot.add_theme_stylebox_override("hover", _estilo_slot_resaltado)
		slot.add_theme_stylebox_override("focus", _estilo_slot_resaltado)
		slot.add_theme_stylebox_override("pressed", _estilo_slot_resaltado)

		var margen := MarginContainer.new()
		margen.set_anchors_preset(Control.PRESET_FULL_RECT)
		margen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margen.add_theme_constant_override("margin_left", 8)
		margen.add_theme_constant_override("margin_top", 8)
		margen.add_theme_constant_override("margin_right", 8)
		margen.add_theme_constant_override("margin_bottom", 8)
		slot.add_child(margen)

		var icono := TextureRect.new()
		icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margen.add_child(icono)

		slot.mouse_entered.connect(_on_slot_seleccionado.bind(i, true))
		slot.pressed.connect(_on_slot_seleccionado.bind(i, true))
		slot.focus_entered.connect(_on_slot_seleccionado.bind(i, false))
		slot.gui_input.connect(_on_slot_gui_input.bind(i))

		cuadricula_slots.add_child(slot)
		_slots.append(slot)
		_iconos_slots.append(icono)


func _on_slot_seleccionado(indice: int, tomar_foco: bool) -> void:
	_slot_seleccionado = indice
	if tomar_foco and indice >= 0 and indice < _slots.size() and not _slots[indice].has_focus():
		_slots[indice].grab_focus()
	_actualizar_detalle()


func _mover_seleccion(delta: int) -> void:
	if _slots.is_empty():
		return
	var nuevo := clampi(_slot_seleccionado + delta, 0, _slots.size() - 1)
	_slot_seleccionado = nuevo
	_slots[nuevo].grab_focus()
	_actualizar_detalle()


func _refrescar_vista() -> void:
	label_pensamiento.text = "\"%s\"" % Global.pensamiento_actual
	for i in range(_slots.size()):
		var slot: Button = _slots[i]
		var icono: TextureRect = _iconos_slots[i]
		if i < Global.inventario.size():
			var objeto: Dictionary = Global.inventario[i]
			var ruta: String = objeto.get("icono_ruta", "")
			var usado: bool = bool(objeto.get("usado", false))
			icono.texture = load(ruta) if ruta != "" and ResourceLoader.exists(ruta) else null
			icono.modulate = Color(0.55, 0.55, 0.55, 0.65) if usado else Color.WHITE
			icono.material = _material_usado if usado else null
			var estilo_n := _estilo_slot_usado_normal if usado else _estilo_slot_normal
			var estilo_r := _estilo_slot_usado_resaltado if usado else _estilo_slot_resaltado
			slot.add_theme_stylebox_override("normal", estilo_n)
			slot.add_theme_stylebox_override("hover", estilo_r)
			slot.add_theme_stylebox_override("focus", estilo_r)
			slot.add_theme_stylebox_override("pressed", estilo_r)
		else:
			icono.texture = null
			icono.modulate = Color.WHITE
			icono.material = null
			slot.add_theme_stylebox_override("normal", _estilo_slot_normal)
			slot.add_theme_stylebox_override("hover", _estilo_slot_resaltado)
			slot.add_theme_stylebox_override("focus", _estilo_slot_resaltado)
			slot.add_theme_stylebox_override("pressed", _estilo_slot_resaltado)
	_actualizar_detalle()


func _actualizar_detalle() -> void:
	if Global.inventario.is_empty():
		label_nombre.text = ""
		label_nombre.visible = false
		label_descripcion.text = "No llevas nada contigo."
		boton_leer.visible = false
		label_controles.text = "[Tab / Y / B] Cerrar"
		return

	if _slot_seleccionado >= 0 and _slot_seleccionado < Global.inventario.size():
		var objeto: Dictionary = Global.inventario[_slot_seleccionado]
		var usado: bool = bool(objeto.get("usado", false))
		var es_legible: bool = _obtener_ruta_lectura(objeto) != ""
		label_nombre.visible = true
		label_nombre.text = "%s [Usado]" % objeto.get("nombre", "") if usado else objeto.get("nombre", "")
		label_nombre.add_theme_color_override(
			"font_color",
			Color(0.64, 0.58, 0.50) if usado else Color(0.93, 0.76, 0.48)
		)
		label_descripcion.text = objeto.get("descripcion", "")
		boton_leer.visible = es_legible
		label_controles.text = "[E / A / Doble clic] Leer    [Tab / Y / B] Cerrar" if es_legible else "[Tab / Y / B] Cerrar"
	else:
		label_nombre.text = ""
		label_nombre.visible = false
		label_descripcion.text = "Espacio vacío."
		boton_leer.visible = false
		label_controles.text = "[Tab / Y / B] Cerrar"


func _obtener_objeto_seleccionado() -> Dictionary:
	if _slot_seleccionado >= 0 and _slot_seleccionado < Global.inventario.size():
		return Global.inventario[_slot_seleccionado]
	return {}


func _obtener_ruta_lectura(objeto: Dictionary) -> String:
	if objeto.is_empty():
		return ""
	var ruta: String = str(objeto.get("imagen_lectura_ruta", ""))
	if ruta != "":
		return ruta
	if str(objeto.get("id", "")) == "nota_pistas_baul":
		return RUTA_NOTA_PISTAS_DEFECTO
	return ""


func _on_boton_leer_pressed() -> void:
	if not contenedor_menu.visible or visor_nota.visible:
		return
	var objeto: Dictionary = _obtener_objeto_seleccionado()
	if _obtener_ruta_lectura(objeto) != "":
		_abrir_visor_nota(objeto)


func _on_slot_gui_input(event: InputEvent, indice: int) -> void:
	if not contenedor_menu.visible or visor_nota.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.double_click:
		_on_slot_seleccionado(indice, true)
		var objeto: Dictionary = _obtener_objeto_seleccionado()
		if _obtener_ruta_lectura(objeto) != "":
			get_viewport().set_input_as_handled()
			_abrir_visor_nota(objeto)


func _abrir_visor_nota(objeto: Dictionary) -> void:
	var ruta: String = _obtener_ruta_lectura(objeto)
	if ruta == "" or not ResourceLoader.exists(ruta):
		return
	imagen_visor_nota.texture = load(ruta)
	_visor_token += 1
	var token_actual: int = _visor_token
	_puede_cerrar_visor = false
	visor_nota.visible = true
	await get_tree().create_timer(0.12).timeout
	if is_inside_tree() and visor_nota.visible and _visor_token == token_actual:
		_puede_cerrar_visor = true


func _cerrar_visor_nota() -> void:
	if not visor_nota.visible:
		return
	_visor_token += 1
	_puede_cerrar_visor = false
	visor_nota.visible = false
	if _slot_seleccionado >= 0 and _slot_seleccionado < _slots.size():
		_slots[_slot_seleccionado].call_deferred("grab_focus")


func _on_inventario_actualizado() -> void:
	_refrescar_vista()


func _on_pensamiento_actualizado(_nuevo_texto: String) -> void:
	label_pensamiento.text = "\"%s\"" % Global.pensamiento_actual


func _on_objeto_recogido(objeto: Dictionary) -> void:
	_mostrar_toast(objeto)


func _mostrar_toast(objeto: Dictionary) -> void:
	if _tween_toast and _tween_toast.is_valid():
		_tween_toast.kill()

	var ruta: String = objeto.get("icono_ruta", "")
	icono_toast.texture = load(ruta) if ruta != "" and ResourceLoader.exists(ruta) else null
	texto_toast.text = "Objeto obtenido: %s" % objeto.get("nombre", "")

	toast_notificacion.modulate.a = 0.0
	toast_notificacion.visible = true

	_tween_toast = create_tween()
	_tween_toast.tween_property(toast_notificacion, "modulate:a", 1.0, 0.25)
	_tween_toast.tween_interval(2.6)
	_tween_toast.tween_property(toast_notificacion, "modulate:a", 0.0, 0.4)
	_tween_toast.tween_callback(func(): toast_notificacion.visible = false)


func _obtener_jugador() -> Node:
	var jugador := get_tree().get_first_node_in_group("jugador")
	if jugador != null:
		return jugador
	var escena_actual := get_tree().current_scene
	if escena_actual != null:
		return escena_actual.find_child("Jugador", true, false)
	return null


func _bloquear_jugador() -> void:
	_jugador_bloqueado = _obtener_jugador()
	if _jugador_bloqueado == null:
		return
	_physics_previo_jugador = _jugador_bloqueado.is_physics_processing()
	_jugador_bloqueado.set_physics_process(false)
	if "velocity" in _jugador_bloqueado:
		_jugador_bloqueado.velocity = Vector2.ZERO
	var anim := _jugador_bloqueado.get_node_or_null("Animacion")
	if anim != null and anim.has_method("play"):
		anim.play("idle")
	var pasos := _jugador_bloqueado.get_node_or_null("AudioPasos")
	if pasos != null and pasos.playing and not pasos.stream_paused:
		pasos.stream_paused = true


func _restaurar_jugador() -> void:
	if is_instance_valid(_jugador_bloqueado) and _physics_previo_jugador:
		_jugador_bloqueado.set_physics_process(true)
	_jugador_bloqueado = null
