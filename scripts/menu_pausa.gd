extends CanvasLayer

const RUTA_MENU_PRINCIPAL: String = "res://escenas/main.tscn"

const COLOR_TEXTO_NORMAL := Color(0.84, 0.88, 0.94, 0.90)
const COLOR_TEXTO_ACTIVO := Color(1.0, 1.0, 1.0, 1.0)

@onready var contenedor_pausa: VBoxContainer = $Centro/ContenedorPausa
@onready var titulo_pausa: Label = $Centro/ContenedorPausa/TituloPausa
@onready var separador: HSeparator = $Centro/ContenedorPausa/Separador
@onready var btn_reanudar: Button = $Centro/ContenedorPausa/BtnReanudar
@onready var btn_ajustes: Button = $Centro/ContenedorPausa/BtnAjustes
@onready var btn_volver_menu: Button = $Centro/ContenedorPausa/BtnVolverMenu
@onready var btn_salir: Button = $Centro/ContenedorPausa/BtnSalir
@onready var menu_ajustes: CanvasLayer = $MenuAjustes

var _botones_info: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 140
	visible = false

	_botones_info = [
		{"boton": btn_reanudar, "texto": "REANUDAR"},
		{"boton": btn_ajustes, "texto": "AJUSTES"},
		{"boton": btn_volver_menu, "texto": "VOLVER AL MENÚ"},
		{"boton": btn_salir, "texto": "SALIR DEL JUEGO"},
	]

	_aplicar_estilos()
	_configurar_vecinos_foco()

	for info in _botones_info:
		var btn: Button = info["boton"]
		btn.focus_entered.connect(_actualizar_indicadores_botones)
		btn.focus_exited.connect(_actualizar_indicadores_botones)
		btn.mouse_entered.connect(_on_boton_hover.bind(btn))

	btn_reanudar.pressed.connect(cerrar)
	btn_ajustes.pressed.connect(_on_btn_ajustes_pressed)
	btn_volver_menu.pressed.connect(_on_btn_volver_menu_pressed)
	btn_salir.pressed.connect(_on_btn_salir_pressed)
	menu_ajustes.cerrado.connect(_on_menu_ajustes_cerrado)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if menu_ajustes.visible:
		return
	if event.is_action_pressed("pausa", false) or event.is_action_pressed("ui_cancel", false):
		get_viewport().set_input_as_handled()
		cerrar()


func _unhandled_input(event: InputEvent) -> void:
	if visible:
		return
	if event.is_action_pressed("pausa", false):
		if _puede_abrir_pausa():
			get_viewport().set_input_as_handled()
			abrir()


func abrir() -> void:
	if visible or not _puede_abrir_pausa():
		return
	get_tree().paused = true
	menu_ajustes.visible = false
	contenedor_pausa.visible = true
	visible = true
	btn_reanudar.call_deferred("grab_focus")
	call_deferred("_actualizar_indicadores_botones")


func cerrar() -> void:
	if not visible:
		return
	menu_ajustes.visible = false
	contenedor_pausa.visible = true
	visible = false
	get_tree().paused = false


func _puede_abrir_pausa() -> bool:
	if Global.en_secuencia_final:
		return false
	var escena_actual: Node = get_tree().current_scene
	if escena_actual == null:
		return false
	var ruta: String = escena_actual.scene_file_path
	if ruta.ends_with("main.tscn"):
		return false
	var secuencia_final: Node = escena_actual.find_child("SecuenciaFinalCap1", true, false)
	if secuencia_final != null and secuencia_final is CanvasLayer and (secuencia_final as CanvasLayer).visible:
		return false
	return true


func _on_btn_ajustes_pressed() -> void:
	if not visible or menu_ajustes.visible:
		return
	contenedor_pausa.visible = false
	menu_ajustes.abrir()


func _on_menu_ajustes_cerrado() -> void:
	if not visible:
		return
	contenedor_pausa.visible = true
	btn_ajustes.call_deferred("grab_focus")
	call_deferred("_actualizar_indicadores_botones")


func _on_btn_volver_menu_pressed() -> void:
	menu_ajustes.visible = false
	visible = false
	get_tree().paused = false
	if is_instance_valid(InventarioUI) and InventarioUI.contenedor_menu.visible:
		InventarioUI.cerrar()
	if is_instance_valid(CajaDialogo) and CajaDialogo.visible:
		CajaDialogo.visible = false
		CajaDialogo.set_process_unhandled_input(false)
	AmbienteGlobal.detener_todo()
	Global.reiniciar_estado()
	get_tree().call_deferred("change_scene_to_file", RUTA_MENU_PRINCIPAL)


func _on_btn_salir_pressed() -> void:
	get_tree().quit()


func _on_boton_hover(btn: Button) -> void:
	if visible and contenedor_pausa.visible and not menu_ajustes.visible and not btn.has_focus():
		btn.grab_focus()


func _actualizar_indicadores_botones() -> void:
	for info in _botones_info:
		var btn: Button = info["boton"]
		var texto_base: String = str(info["texto"])
		btn.text = ("▶  " + texto_base) if btn.has_focus() else texto_base


func _configurar_vecinos_foco() -> void:
	var orden: Array[Button] = [btn_reanudar, btn_ajustes, btn_volver_menu, btn_salir]
	for i in range(orden.size()):
		var actual: Button = orden[i]
		var anterior: Button = orden[(i - 1 + orden.size()) % orden.size()]
		var siguiente: Button = orden[(i + 1) % orden.size()]
		actual.focus_mode = Control.FOCUS_ALL
		actual.focus_neighbor_top = actual.get_path_to(anterior)
		actual.focus_neighbor_bottom = actual.get_path_to(siguiente)
		actual.focus_previous = actual.get_path_to(anterior)
		actual.focus_next = actual.get_path_to(siguiente)


func _aplicar_estilos() -> void:
	titulo_pausa.add_theme_color_override("font_color", Color(0.93, 0.96, 1.0, 0.95))
	titulo_pausa.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	titulo_pausa.add_theme_constant_override("outline_size", 5)
	titulo_pausa.add_theme_font_size_override("font_size", 28)

	var estilo_sep := StyleBoxLine.new()
	estilo_sep.color = Color(0.75, 0.82, 0.92, 0.35)
	estilo_sep.thickness = 1
	separador.add_theme_stylebox_override("separator", estilo_sep)

	var estilo_normal := StyleBoxFlat.new()
	estilo_normal.bg_color = Color(0.06, 0.08, 0.12, 0.62)
	estilo_normal.border_color = Color(0.68, 0.76, 0.88, 0.32)
	estilo_normal.set_border_width_all(1)
	estilo_normal.set_corner_radius_all(6)

	var estilo_activo := StyleBoxFlat.new()
	estilo_activo.bg_color = Color(0.14, 0.18, 0.28, 0.86)
	estilo_activo.border_color = Color(0.92, 0.96, 1.0, 0.92)
	estilo_activo.set_border_width_all(2)
	estilo_activo.set_corner_radius_all(6)

	for info in _botones_info:
		var btn: Button = info["boton"]
		btn.add_theme_stylebox_override("normal", estilo_normal)
		btn.add_theme_stylebox_override("hover", estilo_activo)
		btn.add_theme_stylebox_override("focus", estilo_activo)
		btn.add_theme_stylebox_override("pressed", estilo_activo)
		btn.add_theme_color_override("font_color", COLOR_TEXTO_NORMAL)
		btn.add_theme_color_override("font_hover_color", COLOR_TEXTO_ACTIVO)
		btn.add_theme_color_override("font_focus_color", COLOR_TEXTO_ACTIVO)
		btn.add_theme_font_size_override("font_size", 16)
