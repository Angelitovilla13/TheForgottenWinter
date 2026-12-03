extends CanvasLayer

signal cerrado

const COLOR_TEXTO_NORMAL := Color(0.76, 0.81, 0.90, 0.92)
const COLOR_TEXTO_ACTIVO := Color(0.97, 0.98, 1.0, 1.0)
const COLOR_VALOR := Color(0.68, 0.76, 0.88, 0.92)

@onready var panel_principal: PanelContainer = $Centro/PanelPrincipal
@onready var titulo: Label = $Centro/PanelPrincipal/Contenido/Titulo
@onready var separador_superior: HSeparator = $Centro/PanelPrincipal/Contenido/SeparadorSuperior
@onready var separador_inferior: HSeparator = $Centro/PanelPrincipal/Contenido/SeparadorInferior

@onready var label_musica: Label = $Centro/PanelPrincipal/Contenido/Controles/FilaMusica/LabelMusica
@onready var slider_musica: HSlider = $Centro/PanelPrincipal/Contenido/Controles/FilaMusica/SliderMusica
@onready var valor_musica: Label = $Centro/PanelPrincipal/Contenido/Controles/FilaMusica/ValorMusica

@onready var label_sfx: Label = $Centro/PanelPrincipal/Contenido/Controles/FilaSFX/LabelSFX
@onready var slider_sfx: HSlider = $Centro/PanelPrincipal/Contenido/Controles/FilaSFX/SliderSFX
@onready var valor_sfx: Label = $Centro/PanelPrincipal/Contenido/Controles/FilaSFX/ValorSFX

@onready var label_brillo: Label = $Centro/PanelPrincipal/Contenido/Controles/FilaBrillo/LabelBrillo
@onready var slider_brillo: HSlider = $Centro/PanelPrincipal/Contenido/Controles/FilaBrillo/SliderBrillo
@onready var valor_brillo: Label = $Centro/PanelPrincipal/Contenido/Controles/FilaBrillo/ValorBrillo

@onready var label_pantalla: Label = $Centro/PanelPrincipal/Contenido/Controles/FilaPantalla/LabelPantalla
@onready var check_pantalla: CheckButton = $Centro/PanelPrincipal/Contenido/Controles/FilaPantalla/CheckPantallaCompleta

@onready var btn_volver: Button = $Centro/PanelPrincipal/Contenido/BtnVolver
@onready var guia_controles: Label = $Centro/PanelPrincipal/Contenido/GuiaControles

var _sincronizando: bool = false
var _controles_foco: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 150
	visible = false

	_aplicar_estilos()
	_configurar_vecinos_foco()

	_controles_foco = [
		{"control": slider_musica, "label": label_musica, "texto": "Volumen Música"},
		{"control": slider_sfx, "label": label_sfx, "texto": "Volumen SFX"},
		{"control": slider_brillo, "label": label_brillo, "texto": "Brillo"},
		{"control": check_pantalla, "label": label_pantalla, "texto": "Pantalla Completa"},
		{"control": btn_volver, "label": null, "texto": "VOLVER"},
	]

	for entry in _controles_foco:
		var ctrl: Control = entry["control"]
		ctrl.focus_entered.connect(_actualizar_resaltado_foco)
		ctrl.focus_exited.connect(_actualizar_resaltado_foco)
		ctrl.mouse_entered.connect(_on_control_hover.bind(ctrl))

	slider_musica.value_changed.connect(_on_slider_musica_changed)
	slider_sfx.value_changed.connect(_on_slider_sfx_changed)
	slider_brillo.value_changed.connect(_on_slider_brillo_changed)
	check_pantalla.toggled.connect(_on_check_pantalla_toggled)
	btn_volver.pressed.connect(cerrar)

	_sincronizar_desde_ambiente()


func abrir() -> void:
	_sincronizar_desde_ambiente()
	visible = true
	slider_musica.call_deferred("grab_focus")
	call_deferred("_actualizar_resaltado_foco")


func cerrar() -> void:
	if not visible:
		return
	AmbienteGlobal.guardar_ajustes()
	visible = false
	cerrado.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel", false) or event.is_action_pressed("pausa", false):
		get_viewport().set_input_as_handled()
		cerrar()


func _sincronizar_desde_ambiente() -> void:
	_sincronizando = true
	slider_musica.value = AmbienteGlobal.volumen_musica
	slider_sfx.value = AmbienteGlobal.volumen_sfx
	slider_brillo.value = AmbienteGlobal.brillo
	check_pantalla.button_pressed = AmbienteGlobal.pantalla_completa
	_actualizar_etiquetas_valores()
	_sincronizando = false


func _actualizar_etiquetas_valores() -> void:
	valor_musica.text = "%d%%" % int(round(slider_musica.value * 100.0))
	valor_sfx.text = "%d%%" % int(round(slider_sfx.value * 100.0))
	valor_brillo.text = "%d%%" % int(round(slider_brillo.value * 100.0))


func _on_slider_musica_changed(valor: float) -> void:
	_actualizar_etiquetas_valores()
	if _sincronizando:
		return
	AmbienteGlobal.establecer_volumen_musica(valor, true)


func _on_slider_sfx_changed(valor: float) -> void:
	_actualizar_etiquetas_valores()
	if _sincronizando:
		return
	AmbienteGlobal.establecer_volumen_sfx(valor, true)


func _on_slider_brillo_changed(valor: float) -> void:
	_actualizar_etiquetas_valores()
	if _sincronizando:
		return
	AmbienteGlobal.establecer_brillo(valor, true)


func _on_check_pantalla_toggled(activo: bool) -> void:
	if _sincronizando:
		return
	AmbienteGlobal.establecer_pantalla_completa(activo, true)


func _on_control_hover(ctrl: Control) -> void:
	if visible and is_instance_valid(ctrl) and not ctrl.has_focus():
		ctrl.grab_focus()


func _actualizar_resaltado_foco() -> void:
	for entry in _controles_foco:
		var ctrl: Control = entry["control"]
		var lbl: Label = entry["label"]
		var texto_base: String = str(entry["texto"])
		var activo: bool = is_instance_valid(ctrl) and ctrl.has_focus()
		if lbl != null:
			lbl.text = ("▶ " + texto_base) if activo else ("   " + texto_base)
			lbl.add_theme_color_override("font_color", COLOR_TEXTO_ACTIVO if activo else COLOR_TEXTO_NORMAL)
		elif ctrl == btn_volver:
			btn_volver.text = "▶  VOLVER" if activo else "VOLVER"


func _configurar_vecinos_foco() -> void:
	var orden: Array[Control] = [
		slider_musica,
		slider_sfx,
		slider_brillo,
		check_pantalla,
		btn_volver,
	]
	for i in range(orden.size()):
		var actual: Control = orden[i]
		var anterior: Control = orden[(i - 1 + orden.size()) % orden.size()]
		var siguiente: Control = orden[(i + 1) % orden.size()]
		actual.focus_mode = Control.FOCUS_ALL
		actual.focus_neighbor_top = actual.get_path_to(anterior)
		actual.focus_neighbor_bottom = actual.get_path_to(siguiente)
		actual.focus_previous = actual.get_path_to(anterior)
		actual.focus_next = actual.get_path_to(siguiente)


func _aplicar_estilos() -> void:
	var estilo_panel := StyleBoxFlat.new()
	estilo_panel.bg_color = Color(0.06, 0.075, 0.11, 0.96)
	estilo_panel.border_color = Color(0.58, 0.68, 0.84, 0.52)
	estilo_panel.set_border_width_all(2)
	estilo_panel.set_corner_radius_all(8)
	estilo_panel.content_margin_left = 34
	estilo_panel.content_margin_top = 26
	estilo_panel.content_margin_right = 34
	estilo_panel.content_margin_bottom = 24
	panel_principal.add_theme_stylebox_override("panel", estilo_panel)

	var estilo_sep := StyleBoxLine.new()
	estilo_sep.color = Color(0.58, 0.68, 0.84, 0.25)
	estilo_sep.thickness = 1
	separador_superior.add_theme_stylebox_override("separator", estilo_sep)
	separador_inferior.add_theme_stylebox_override("separator", estilo_sep)

	titulo.add_theme_color_override("font_color", Color(0.93, 0.96, 1.0, 1.0))
	titulo.add_theme_font_size_override("font_size", 26)

	for lbl in [label_musica, label_sfx, label_brillo, label_pantalla]:
		lbl.add_theme_color_override("font_color", COLOR_TEXTO_NORMAL)
		lbl.add_theme_font_size_override("font_size", 16)

	for val_lbl in [valor_musica, valor_sfx, valor_brillo]:
		val_lbl.add_theme_color_override("font_color", COLOR_VALOR)
		val_lbl.add_theme_font_size_override("font_size", 15)

	var estilo_slider_bg := StyleBoxFlat.new()
	estilo_slider_bg.bg_color = Color(0.16, 0.20, 0.28, 0.9)
	estilo_slider_bg.set_corner_radius_all(3)
	estilo_slider_bg.content_margin_top = 4
	estilo_slider_bg.content_margin_bottom = 4

	var estilo_slider_fill := StyleBoxFlat.new()
	estilo_slider_fill.bg_color = Color(0.72, 0.82, 0.96, 0.92)
	estilo_slider_fill.set_corner_radius_all(3)

	var estilo_slider_fill_hl := StyleBoxFlat.new()
	estilo_slider_fill_hl.bg_color = Color(0.90, 0.95, 1.0, 1.0)
	estilo_slider_fill_hl.set_corner_radius_all(3)

	for slider in [slider_musica, slider_sfx, slider_brillo]:
		slider.add_theme_stylebox_override("slider", estilo_slider_bg)
		slider.add_theme_stylebox_override("grabber_area", estilo_slider_fill)
		slider.add_theme_stylebox_override("grabber_area_highlight", estilo_slider_fill_hl)

	var estilo_btn_normal := StyleBoxFlat.new()
	estilo_btn_normal.bg_color = Color(0.11, 0.14, 0.20, 0.92)
	estilo_btn_normal.border_color = Color(0.56, 0.66, 0.82, 0.45)
	estilo_btn_normal.set_border_width_all(1)
	estilo_btn_normal.set_corner_radius_all(6)

	var estilo_btn_activo := StyleBoxFlat.new()
	estilo_btn_activo.bg_color = Color(0.20, 0.25, 0.36, 0.98)
	estilo_btn_activo.border_color = Color(0.90, 0.95, 1.0, 0.95)
	estilo_btn_activo.set_border_width_all(2)
	estilo_btn_activo.set_corner_radius_all(6)

	btn_volver.add_theme_stylebox_override("normal", estilo_btn_normal)
	btn_volver.add_theme_stylebox_override("hover", estilo_btn_activo)
	btn_volver.add_theme_stylebox_override("focus", estilo_btn_activo)
	btn_volver.add_theme_stylebox_override("pressed", estilo_btn_activo)
	btn_volver.add_theme_color_override("font_color", COLOR_TEXTO_NORMAL)
	btn_volver.add_theme_color_override("font_hover_color", COLOR_TEXTO_ACTIVO)
	btn_volver.add_theme_color_override("font_focus_color", COLOR_TEXTO_ACTIVO)
	btn_volver.add_theme_font_size_override("font_size", 16)

	guia_controles.add_theme_color_override("font_color", Color(0.68, 0.75, 0.86, 0.85))
	guia_controles.add_theme_font_size_override("font_size", 12)
