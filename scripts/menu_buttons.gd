extends Control

signal continuar_pressed
signal nueva_partida_pressed
signal ajustes_pressed
signal salir_pressed

const COLOR_NORMAL := Color(0.84, 0.88, 0.94, 0.86)
const COLOR_HOVER := Color(1.18, 1.22, 1.28, 1.0)
const COLOR_DESHABILITADO := Color(0.55, 0.58, 0.65, 0.35)

@onready var btn_continuar: TextureButton = $ButtonsContainer/BtnContinuar
@onready var btn_nueva_partida: TextureButton = $ButtonsContainer/BtnNuevaPartida
@onready var btn_ajustes: TextureButton = $ButtonsContainer/BtnAjustes
@onready var btn_salir: TextureButton = $ButtonsContainer/BtnSalir
@onready var buttons_container: VBoxContainer = $ButtonsContainer
@onready var cursor: TextureRect = $Cursor

var active_buttons: Array[TextureButton] = []
var cursor_base_x: float = 4.0
var _interactivo: bool = true
var _tween_cursor: Tween = null


func _ready() -> void:
	if cursor:
		cursor_base_x = cursor.position.x

	btn_continuar.pressed.connect(_on_continuar_pressed)
	btn_nueva_partida.pressed.connect(_on_nueva_partida_pressed)
	btn_ajustes.pressed.connect(_on_ajustes_pressed)
	btn_salir.pressed.connect(_on_salir_pressed)

	var todos: Array[TextureButton] = [btn_continuar, btn_nueva_partida, btn_ajustes, btn_salir]
	for btn in todos:
		btn.mouse_entered.connect(_on_button_hovered.bind(btn))
		btn.focus_entered.connect(_on_button_focused.bind(btn))

	configurar_estado_continuar(Global.existe_partida_guardada())
	call_deferred("enfocar_inicial")


func configurar_estado_continuar(hay_partida: bool) -> void:
	active_buttons.clear()
	if hay_partida:
		btn_continuar.disabled = false
		btn_continuar.focus_mode = Control.FOCUS_ALL
		btn_continuar.mouse_filter = Control.MOUSE_FILTER_STOP
		btn_continuar.modulate = COLOR_NORMAL
		active_buttons.append(btn_continuar)
	else:
		btn_continuar.disabled = true
		btn_continuar.focus_mode = Control.FOCUS_NONE
		btn_continuar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn_continuar.modulate = COLOR_DESHABILITADO

	for btn in [btn_nueva_partida, btn_ajustes, btn_salir]:
		btn.disabled = false
		btn.focus_mode = Control.FOCUS_ALL
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.modulate = COLOR_NORMAL
		active_buttons.append(btn)

	_configurar_vecinos_foco()


func _configurar_vecinos_foco() -> void:
	var n: int = active_buttons.size()
	for i in range(n):
		var actual: TextureButton = active_buttons[i]
		var anterior: TextureButton = active_buttons[(i - 1 + n) % n]
		var siguiente: TextureButton = active_buttons[(i + 1) % n]
		actual.focus_neighbor_top = actual.get_path_to(anterior)
		actual.focus_neighbor_bottom = actual.get_path_to(siguiente)
		actual.focus_previous = actual.get_path_to(anterior)
		actual.focus_next = actual.get_path_to(siguiente)


func enfocar_inicial() -> void:
	await get_tree().process_frame
	if not is_inside_tree() or active_buttons.is_empty():
		return
	var inicial: TextureButton = active_buttons[0]
	inicial.grab_focus()
	_actualizar_visual_seleccion(inicial, true)


func enfocar_boton(btn: TextureButton) -> void:
	if is_instance_valid(btn) and active_buttons.has(btn):
		btn.call_deferred("grab_focus")
		call_deferred("_actualizar_visual_seleccion", btn, false)
	else:
		call_deferred("enfocar_inicial")


func set_interactivo(activo: bool) -> void:
	_interactivo = activo
	for btn in active_buttons:
		btn.focus_mode = Control.FOCUS_ALL if activo else Control.FOCUS_NONE
		btn.mouse_filter = Control.MOUSE_FILTER_STOP if activo else Control.MOUSE_FILTER_IGNORE


func _on_button_hovered(btn: TextureButton) -> void:
	if not _interactivo or not active_buttons.has(btn):
		return
	if not btn.has_focus():
		btn.grab_focus()
	else:
		_actualizar_visual_seleccion(btn, false)


func _on_button_focused(btn: TextureButton) -> void:
	if not active_buttons.has(btn):
		return
	_actualizar_visual_seleccion(btn, false)


func _actualizar_visual_seleccion(target_btn: TextureButton, instantaneo: bool) -> void:
	for btn in active_buttons:
		btn.modulate = COLOR_HOVER if btn == target_btn else COLOR_NORMAL

	if not btn_continuar.disabled:
		btn_continuar.modulate = COLOR_HOVER if btn_continuar == target_btn else COLOR_NORMAL
	else:
		btn_continuar.modulate = COLOR_DESHABILITADO

	if cursor and is_instance_valid(target_btn):
		var target_y: float = buttons_container.position.y + target_btn.position.y + (target_btn.size.y - cursor.size.y) * 0.5
		cursor.position.x = cursor_base_x
		if _tween_cursor != null and _tween_cursor.is_valid():
			_tween_cursor.kill()
		if instantaneo:
			cursor.position.y = target_y
		else:
			_tween_cursor = create_tween()
			_tween_cursor.tween_property(cursor, "position:y", target_y, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_continuar_pressed() -> void:
	if not _interactivo or btn_continuar.disabled:
		return
	continuar_pressed.emit()


func _on_nueva_partida_pressed() -> void:
	if not _interactivo:
		return
	nueva_partida_pressed.emit()


func _on_ajustes_pressed() -> void:
	if not _interactivo:
		return
	ajustes_pressed.emit()


func _on_salir_pressed() -> void:
	if not _interactivo:
		return
	salir_pressed.emit()
