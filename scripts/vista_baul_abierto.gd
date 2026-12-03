extends CanvasLayer

signal cerrado

const TEXTURA_BAUL_SIN_FOTO: Texture2D = preload("res://assets/objetos/objetosbaul_sinfoto.jpg")
const TEXTURA_BAUL_CON_FOTO: Texture2D = preload("res://assets/objetos/objetosbaul.jpg")
const TEXTURA_FOLLETO: Texture2D = preload("res://assets/objetos/folletoparroquia.png")
const TEXTURA_CARTA: Texture2D = preload("res://assets/objetos/cartabaul.png")
const TEXTURA_FOTO: Texture2D = preload("res://assets/objetos/fototresninas.jpg")

const NOMBRES_OBJETOS: Array[String] = [
	"Folleto",
	"Carta",
	"Fotografía",
]

const IDS_OBJETOS: Array[String] = [
	"folleto",
	"carta",
	"foto",
]

const DIALOGOS_FOLLETO: Array[String] = [
	"Sherlyn: ¿Grupo de apoyo parroquial... 1996?",
	"Sherlyn: ¿Mamá iba a la parroquia en ese entonces?",
]

const DIALOGOS_CARTA: Array[String] = [
	"Sherlyn: Eva escribió esto... tenía miedo de quedarse aquí.",
	"Sherlyn: Dice que se fue a la parroquia.",
]

const DIALOGOS_FOTO: Array[String] = [
	"Sherlyn: ¿Tres niñas?...",
	"Sherlyn: Éramos solo Eva y yo... ¿Quién es la tercera?",
]

@onready var imagen_baul: TextureRect = $ContenedorBaul/AreaBaul/ImagenBaul
@onready var imagen_baul_revelada: TextureRect = $ContenedorBaul/AreaBaul/ImagenBaulRevelada
@onready var boton_folleto: Button = $ContenedorBaul/AreaBaul/CapaHotspots/BotonFolleto
@onready var boton_carta: Button = $ContenedorBaul/AreaBaul/CapaHotspots/BotonCarta
@onready var boton_foto: Button = $ContenedorBaul/AreaBaul/CapaHotspots/BotonFoto
@onready var panel_etiqueta: PanelContainer = $PanelEtiqueta
@onready var label_etiqueta: Label = $PanelEtiqueta/LabelEtiqueta
@onready var label_controles: Label = $LabelControles
@onready var panel_inspeccion_objeto: Control = $PanelInspeccionObjeto
@onready var imagen_objeto: TextureRect = $PanelInspeccionObjeto/ImagenObjeto
@onready var label_cerrar_objeto: Label = $PanelInspeccionObjeto/LabelCerrarObjeto
@onready var sonido_papel: AudioStreamPlayer = $SonidoPapel
@onready var sonido_deslizar: AudioStreamPlayer = $SonidoDeslizar

var _botones: Array[Button] = []
var _indice_seleccionado: int = 0
var _objeto_inspeccionado: String = ""
var _puede_interactuar: bool = false
var _bloqueado_secuencia: bool = false
var _token_interact: int = 0
var _foco_pendiente_tras_dialogo: int = -1

var _estilo_normal: StyleBoxFlat
var _estilo_resaltado: StyleBoxFlat
var _tweens_botones: Array[Tween] = []
var _tween_revelacion: Tween = null


func _ready() -> void:
	visible = false
	panel_inspeccion_objeto.visible = false
	imagen_baul_revelada.visible = false
	imagen_baul_revelada.modulate.a = 0.0

	_botones = [boton_folleto, boton_carta, boton_foto]
	_tweens_botones.resize(_botones.size())

	_preparar_estilos()
	for i in range(_botones.size()):
		var btn: Button = _botones[i]
		btn.mouse_entered.connect(_on_boton_mouse_entered.bind(i))
		btn.focus_entered.connect(_on_boton_focus_entered.bind(i))
		btn.pressed.connect(_on_boton_pressed.bind(i))

	if not CajaDialogo.secuencia_terminada.is_connected(_on_dialogo_terminado):
		CajaDialogo.secuencia_terminada.connect(_on_dialogo_terminado)

	_sincronizar_capa_baul()


func abrir() -> void:
	if visible:
		return
	_bloqueado_secuencia = false
	_objeto_inspeccionado = ""
	_foco_pendiente_tras_dialogo = -1
	panel_inspeccion_objeto.visible = false
	imagen_baul_revelada.visible = false
	imagen_baul_revelada.modulate.a = 0.0

	_sincronizar_capa_baul()

	if not Global.baul_foto_vista:
		AmbienteGlobal.atenuar_musica_baul(true)

	visible = true

	var indice_inicial: int = 2 if (Global.baul_foto_revelada and not Global.baul_foto_vista) else 0
	_seleccionar_indice(indice_inicial, false)
	_enfocar_boton_diferido(indice_inicial)
	_iniciar_cooldown_interaccion()


func cerrar(emitir_senal: bool = true) -> void:
	if not visible:
		return
	_token_interact += 1
	_puede_interactuar = false
	_bloqueado_secuencia = false
	_objeto_inspeccionado = ""
	_foco_pendiente_tras_dialogo = -1
	panel_inspeccion_objeto.visible = false
	_liberar_foco_botones()
	visible = false

	if not Global.baul_foto_vista:
		AmbienteGlobal.atenuar_musica_baul(false)

	if emitir_senal:
		cerrado.emit()


func _input(event: InputEvent) -> void:
	if not visible or get_tree().paused:
		return

	if _bloqueado_secuencia:
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return

	if CajaDialogo.visible:
		return

	if not _puede_interactuar:
		return

	var presiono_cancelar: bool = event.is_action_pressed("ui_cancel", false)
	var presiono_aceptar: bool = event.is_action_pressed("interactuar", false) or event.is_action_pressed("ui_accept", false)

	if panel_inspeccion_objeto.visible:
		var hizo_clic: bool = (
			event is InputEventMouseButton
			and event.pressed
			and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT)
		)
		if presiono_cancelar or presiono_aceptar or hizo_clic:
			get_viewport().set_input_as_handled()
			_cerrar_inspeccion_objeto()
		elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
		return

	if presiono_cancelar:
		get_viewport().set_input_as_handled()
		cerrar(true)
		return

	if event.is_action_pressed("ui_left", false):
		get_viewport().set_input_as_handled()
		_mover_seleccion(-1)
		return

	if event.is_action_pressed("ui_right", false):
		get_viewport().set_input_as_handled()
		_mover_seleccion(1)
		return

	if presiono_aceptar:
		get_viewport().set_input_as_handled()
		_inspeccionar_indice(_indice_seleccionado)
		return


func _sincronizar_capa_baul() -> void:
	if Global.baul_foto_revelada:
		imagen_baul.texture = TEXTURA_BAUL_CON_FOTO
		boton_foto.visible = true
		boton_foto.disabled = false
		boton_foto.focus_mode = Control.FOCUS_ALL
	else:
		imagen_baul.texture = TEXTURA_BAUL_SIN_FOTO
		boton_foto.visible = false
		boton_foto.disabled = true
		boton_foto.focus_mode = Control.FOCUS_NONE
		if _indice_seleccionado == 2:
			_indice_seleccionado = 0


func _obtener_indices_disponibles() -> Array[int]:
	var disponibles: Array[int] = [0, 1]
	if Global.baul_foto_revelada and boton_foto.visible and not boton_foto.disabled:
		disponibles.append(2)
	return disponibles


func _mover_seleccion(delta: int) -> void:
	var disponibles: Array[int] = _obtener_indices_disponibles()
	if disponibles.is_empty():
		return
	var pos_actual: int = disponibles.find(_indice_seleccionado)
	if pos_actual == -1:
		pos_actual = 0
	var nueva_pos: int = (pos_actual + delta + disponibles.size()) % disponibles.size()
	_seleccionar_indice(disponibles[nueva_pos], true)


func _seleccionar_indice(indice: int, tomar_foco: bool) -> void:
	var disponibles: Array[int] = _obtener_indices_disponibles()
	if not disponibles.has(indice):
		indice = disponibles[0]
	_indice_seleccionado = indice
	_actualizar_resaltados()
	if tomar_foco and not panel_inspeccion_objeto.visible and not CajaDialogo.visible:
		if not _botones[indice].has_focus():
			_botones[indice].grab_focus()


func _actualizar_resaltados() -> void:
	for i in range(_botones.size()):
		var btn: Button = _botones[i]
		var activo: bool = (i == _indice_seleccionado) and btn.visible and not btn.disabled
		btn.add_theme_stylebox_override("normal", _estilo_resaltado if activo else _estilo_normal)
		var escala_objetivo: Vector2 = Vector2(1.022, 1.022) if activo else Vector2.ONE
		var alpha_objetivo: float = 1.0 if activo else 0.72
		var tw: Tween = _tweens_botones[i]
		if tw != null and tw.is_valid():
			tw.kill()
		var nuevo_tw: Tween = create_tween()
		nuevo_tw.set_parallel(true)
		nuevo_tw.tween_property(btn, "scale", escala_objetivo, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		nuevo_tw.tween_property(btn, "modulate:a", alpha_objetivo, 0.12)
		_tweens_botones[i] = nuevo_tw

	if _indice_seleccionado >= 0 and _indice_seleccionado < NOMBRES_OBJETOS.size():
		label_etiqueta.text = "%s  •  [E / A / Clic] Inspeccionar" % NOMBRES_OBJETOS[_indice_seleccionado]
		panel_etiqueta.visible = not panel_inspeccion_objeto.visible


func _inspeccionar_indice(indice: int) -> void:
	var disponibles: Array[int] = _obtener_indices_disponibles()
	if not disponibles.has(indice):
		return
	_indice_seleccionado = indice
	var id_objeto: String = IDS_OBJETOS[indice]
	_objeto_inspeccionado = id_objeto
	_puede_interactuar = false
	_liberar_foco_botones()
	panel_etiqueta.visible = false
	panel_inspeccion_objeto.visible = true

	match id_objeto:
		"folleto":
			imagen_objeto.texture = TEXTURA_FOLLETO
			sonido_papel.play()
			if not Global.baul_folleto_visto:
				Global.baul_folleto_visto = true
				CajaDialogo.mostrar_secuencia(DIALOGOS_FOLLETO)
			else:
				_iniciar_cooldown_interaccion()
		"carta":
			imagen_objeto.texture = TEXTURA_CARTA
			sonido_papel.play()
			if not Global.baul_carta_vista:
				Global.baul_carta_vista = true
				CajaDialogo.mostrar_secuencia(DIALOGOS_CARTA)
			else:
				_iniciar_cooldown_interaccion()
		"foto":
			imagen_objeto.texture = TEXTURA_FOTO
			sonido_deslizar.play()
			if not Global.baul_foto_vista:
				_ejecutar_secuencia_foto()
			else:
				_iniciar_cooldown_interaccion()


func _ejecutar_secuencia_foto() -> void:
	Global.baul_foto_vista = true
	_bloqueado_secuencia = true
	AmbienteGlobal.ejecutar_corte_foto()
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree() or not visible:
		_bloqueado_secuencia = false
		return
	_bloqueado_secuencia = false
	Global.cambiar_pensamiento("Tengo que ir a la parroquia ahora mismo.")
	CajaDialogo.mostrar_secuencia(DIALOGOS_FOTO)


func _cerrar_inspeccion_objeto() -> void:
	if _bloqueado_secuencia or not panel_inspeccion_objeto.visible:
		return
	var objeto_cerrado: String = _objeto_inspeccionado
	_objeto_inspeccionado = ""
	_puede_interactuar = false
	panel_inspeccion_objeto.visible = false

	if objeto_cerrado == "folleto":
		sonido_papel.play()
		_actualizar_resaltados()
		_enfocar_boton_diferido(0)
		_iniciar_cooldown_interaccion()
		return

	if objeto_cerrado == "carta":
		if not Global.baul_foto_revelada:
			_revelar_foto_capa_2()
			return
		sonido_papel.play()
		_actualizar_resaltados()
		_enfocar_boton_diferido(1)
		_iniciar_cooldown_interaccion()
		return

	# Foto cerrada -> volver a vista del baúl
	_actualizar_resaltados()
	_enfocar_boton_diferido(2)
	_iniciar_cooldown_interaccion()


func _revelar_foto_capa_2() -> void:
	Global.baul_foto_revelada = true
	sonido_deslizar.play()

	if _tween_revelacion != null and _tween_revelacion.is_valid():
		_tween_revelacion.kill()
	imagen_baul_revelada.texture = TEXTURA_BAUL_CON_FOTO
	imagen_baul_revelada.modulate.a = 0.0
	imagen_baul_revelada.visible = true
	_tween_revelacion = create_tween()
	_tween_revelacion.tween_property(imagen_baul_revelada, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween_revelacion.tween_callback(func():
		if is_instance_valid(imagen_baul) and is_instance_valid(imagen_baul_revelada):
			imagen_baul.texture = TEXTURA_BAUL_CON_FOTO
			imagen_baul_revelada.visible = false
			imagen_baul_revelada.modulate.a = 0.0
	)

	boton_foto.visible = true
	boton_foto.disabled = false
	boton_foto.focus_mode = Control.FOCUS_ALL
	_indice_seleccionado = 2
	_foco_pendiente_tras_dialogo = 2
	_actualizar_resaltados()
	_liberar_foco_botones()
	CajaDialogo.mostrar_dialogo("Sherlyn: ¿Qué cayó de la carta...?")


func _on_dialogo_terminado() -> void:
	if not visible:
		return
	if _foco_pendiente_tras_dialogo != -1 and not panel_inspeccion_objeto.visible:
		var destino: int = _foco_pendiente_tras_dialogo
		_foco_pendiente_tras_dialogo = -1
		_seleccionar_indice(destino, false)
		_enfocar_boton_diferido(destino)
	_iniciar_cooldown_interaccion()


func _on_boton_mouse_entered(indice: int) -> void:
	if not visible or panel_inspeccion_objeto.visible or _bloqueado_secuencia or CajaDialogo.visible:
		return
	_seleccionar_indice(indice, true)


func _on_boton_focus_entered(indice: int) -> void:
	if not visible or panel_inspeccion_objeto.visible or _bloqueado_secuencia or CajaDialogo.visible:
		return
	if _indice_seleccionado != indice:
		_indice_seleccionado = indice
		_actualizar_resaltados()


func _on_boton_pressed(indice: int) -> void:
	if not visible or panel_inspeccion_objeto.visible or _bloqueado_secuencia or CajaDialogo.visible or not _puede_interactuar:
		return
	_inspeccionar_indice(indice)


func _enfocar_boton_diferido(indice: int) -> void:
	if indice >= 0 and indice < _botones.size():
		var btn: Button = _botones[indice]
		if btn.visible and not btn.disabled:
			btn.call_deferred("grab_focus")


func _liberar_foco_botones() -> void:
	for btn in _botones:
		if is_instance_valid(btn) and btn.has_focus():
			btn.release_focus()


func _iniciar_cooldown_interaccion() -> void:
	_token_interact += 1
	var token_actual: int = _token_interact
	_puede_interactuar = false
	await get_tree().create_timer(0.14).timeout
	if is_inside_tree() and visible and not _bloqueado_secuencia and not CajaDialogo.visible and _token_interact == token_actual:
		_puede_interactuar = true


func _preparar_estilos() -> void:
	_estilo_normal = StyleBoxFlat.new()
	_estilo_normal.bg_color = Color(1.0, 0.94, 0.80, 0.0)
	_estilo_normal.border_color = Color(1.0, 0.92, 0.72, 0.0)
	_estilo_normal.set_border_width_all(3)
	_estilo_normal.set_corner_radius_all(8)

	_estilo_resaltado = StyleBoxFlat.new()
	_estilo_resaltado.bg_color = Color(1.0, 0.94, 0.78, 0.16)
	_estilo_resaltado.border_color = Color(1.0, 0.90, 0.64, 0.92)
	_estilo_resaltado.set_border_width_all(3)
	_estilo_resaltado.set_corner_radius_all(8)

	for btn in _botones:
		btn.add_theme_stylebox_override("normal", _estilo_normal)
		btn.add_theme_stylebox_override("hover", _estilo_resaltado)
		btn.add_theme_stylebox_override("pressed", _estilo_resaltado)
		btn.add_theme_stylebox_override("focus", _estilo_resaltado)

	var estilo_etiqueta := StyleBoxFlat.new()
	estilo_etiqueta.bg_color = Color(0.08, 0.06, 0.05, 0.82)
	estilo_etiqueta.border_color = Color(0.76, 0.62, 0.42, 0.8)
	estilo_etiqueta.set_border_width_all(1)
	estilo_etiqueta.set_corner_radius_all(6)
	estilo_etiqueta.content_margin_left = 16
	estilo_etiqueta.content_margin_top = 6
	estilo_etiqueta.content_margin_right = 16
	estilo_etiqueta.content_margin_bottom = 6
	panel_etiqueta.add_theme_stylebox_override("panel", estilo_etiqueta)

	label_etiqueta.add_theme_color_override("font_color", Color(0.96, 0.88, 0.72))
	label_etiqueta.add_theme_font_size_override("font_size", 15)

	label_controles.add_theme_color_override("font_color", Color(0.86, 0.80, 0.70, 0.88))
	label_controles.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label_controles.add_theme_constant_override("outline_size", 4)
	label_controles.add_theme_font_size_override("font_size", 13)

	label_cerrar_objeto.add_theme_color_override("font_color", Color(0.88, 0.82, 0.72, 0.92))
	label_cerrar_objeto.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label_cerrar_objeto.add_theme_constant_override("outline_size", 4)
	label_cerrar_objeto.add_theme_font_size_override("font_size", 13)


func _exit_tree() -> void:
	if _tween_revelacion != null and _tween_revelacion.is_valid():
		_tween_revelacion.kill()
	for tw in _tweens_botones:
		if tw != null and tw.is_valid():
			tw.kill()
