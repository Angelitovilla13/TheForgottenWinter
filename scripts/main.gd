extends Control

const RUTA_PRIMERA_ESCENA: String = "res://escenas/cinematica.tscn"
const VOLUMEN_VIENTO_MENU_DB: float = -18.0

@onready var menu_principal: Control = $MenuPrincipal
@onready var sonido_viento_menu: AudioStreamPlayer = $SonidoVientoMenu
@onready var menu_ajustes: CanvasLayer = $MenuAjustes
@onready var fade_salida: ColorRect = $FadeSalida

var _cambiando_escena: bool = false


func _ready() -> void:
	get_tree().paused = false
	AmbienteGlobal.detener_todo()
	Global.reiniciar_estado()

	if is_instance_valid(CajaDialogo) and CajaDialogo.visible:
		CajaDialogo.visible = false
		CajaDialogo.set_process_unhandled_input(false)
	if is_instance_valid(InventarioUI) and InventarioUI.contenedor_menu.visible:
		InventarioUI.cerrar()

	fade_salida.visible = false
	fade_salida.modulate.a = 0.0

	if sonido_viento_menu.stream != null:
		AmbienteGlobal.asegurar_loop(sonido_viento_menu.stream)
		sonido_viento_menu.volume_db = VOLUMEN_VIENTO_MENU_DB
		sonido_viento_menu.play()

	if not menu_principal.continuar_pressed.is_connected(_on_continuar_pressed):
		menu_principal.continuar_pressed.connect(_on_continuar_pressed)
	if not menu_principal.nueva_partida_pressed.is_connected(_on_btn_nueva_partida_pressed):
		menu_principal.nueva_partida_pressed.connect(_on_btn_nueva_partida_pressed)
	if not menu_principal.ajustes_pressed.is_connected(_on_ajustes_pressed):
		menu_principal.ajustes_pressed.connect(_on_ajustes_pressed)
	if not menu_principal.salir_pressed.is_connected(_on_salir_pressed):
		menu_principal.salir_pressed.connect(_on_salir_pressed)
	if not menu_ajustes.cerrado.is_connected(_on_ajustes_cerrado):
		menu_ajustes.cerrado.connect(_on_ajustes_cerrado)


func _on_continuar_pressed() -> void:
	if _cambiando_escena or not Global.existe_partida_guardada():
		return
	_iniciar_nueva_partida()


func _on_btn_nueva_partida_pressed() -> void:
	if _cambiando_escena:
		return
	_iniciar_nueva_partida()


func _iniciar_nueva_partida() -> void:
	_cambiando_escena = true
	menu_principal.set_interactivo(false)
	AmbienteGlobal.detener_todo()
	Global.reiniciar_estado()

	fade_salida.visible = true
	fade_salida.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(fade_salida, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if sonido_viento_menu.playing:
		tw.tween_property(sonido_viento_menu, "volume_db", -45.0, 0.6)
	await tw.finished
	if not is_inside_tree():
		return
	if is_instance_valid(sonido_viento_menu):
		sonido_viento_menu.stop()
	get_tree().change_scene_to_file(RUTA_PRIMERA_ESCENA)


func _on_ajustes_pressed() -> void:
	if _cambiando_escena:
		return
	menu_principal.set_interactivo(false)
	menu_principal.visible = false
	menu_ajustes.abrir()


func _on_ajustes_cerrado() -> void:
	if _cambiando_escena:
		return
	menu_principal.visible = true
	menu_principal.set_interactivo(true)
	menu_principal.enfocar_boton(menu_principal.btn_ajustes)


func _on_salir_pressed() -> void:
	if _cambiando_escena:
		return
	_cambiando_escena = true
	menu_principal.set_interactivo(false)
	var tw: Tween = create_tween()
	tw.tween_interval(0.15)
	tw.tween_callback(func(): get_tree().quit())
