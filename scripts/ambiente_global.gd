extends Node

const VOLUMEN_SILENCIO_DB: float = -40.0
const VOLUMEN_APAGADO_DB: float = -45.0
const VOLUMEN_MUSICA_INICIO_DB: float = -16.0
const VOLUMEN_MUSICA_FINAL_DB: float = -16.5
const VOLUMEN_VIENTO_DB: float = -22.0
const VOLUMEN_VIENTO_SALIDA_DB: float = -19.5
const VOLUMEN_VIENTO_VENTISCA_DB: float = -12.5
const VOLUMEN_VIENTO_NIEVE_FINAL_DB: float = -6.0
const VOLUMEN_CRUJIDO_DB: float = -18.0
const VOLUMEN_LATIDO_BASE_DB: float = -28.0
const VOLUMEN_LATIDO_QUIETA_DB: float = -18.0
const VOLUMEN_LATIDO_SALIDA_DB: float = -10.0
const VOLUMEN_LATIDO_GOLPE_DB: float = -8.0
const VOLUMEN_LATIDO_REPOSO_FOTO_DB: float = -34.0
const ATENUACION_BAUL_DB: float = -6.0

const TIEMPO_QUIETA_LATIDO: float = 1.5
const CRUJIDO_MIN_SEG: float = 16.0
const CRUJIDO_MAX_SEG: float = 30.0

const RUTA_AJUSTES: String = "user://settings.cfg"

# Atmósfera oscura fría idéntica a CuartoProta tras activar la nieve
const COLOR_CASA_OSCURA: Color = Color(0.15, 0.2, 0.35, 1.0)
const FACTOR_LUZ_INTERIOR_OSCURA: float = 0.70
const FACTOR_LUZ_EXTERIOR_OSCURA: float = 0.88

@onready var musica_inicio: AudioStreamPlayer = $MusicaInicio
@onready var musica_final: AudioStreamPlayer = $MusicaFinal
@onready var sonido_viento: AudioStreamPlayer = $SonidoViento
@onready var sonido_viento_final: AudioStreamPlayer = $SonidoVientoFinal
@onready var sonido_crujido: AudioStreamPlayer = $SonidoCrujido
@onready var sonido_latido: AudioStreamPlayer = $SonidoLatido
@onready var timer_crujido: Timer = $TimerCrujido
@onready var world_environment: WorldEnvironment = $WorldEnvironment

var volumen_musica: float = 0.8
var volumen_sfx: float = 0.8
var brillo: float = 1.0
var pantalla_completa: bool = false

var _tween_musica_inicio: Tween = null
var _tween_musica_final: Tween = null
var _tween_viento: Tween = null
var _tween_viento_final: Tween = null
var _tween_latido: Tween = null
var _tiempo_quieta: float = 0.0
var _latido_elevado: bool = false
var _musica_cortada_por_foto: bool = false
var _en_pulso_foto: bool = false
var _en_tension_salida: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	if musica_inicio.stream == null:
		musica_inicio.stream = _cargar_audio_por_nombre("cancionfondoinicionew")
	if musica_final.stream == null:
		musica_final.stream = _cargar_audio_por_nombre("cancionfondofinalnew")
	if sonido_viento.stream == null:
		sonido_viento.stream = _cargar_audio_por_nombre("vientoafuera")
	if sonido_viento_final.stream == null:
		sonido_viento_final.stream = _cargar_audio_por_nombre("vientonievefinal")
	if sonido_crujido.stream == null:
		sonido_crujido.stream = _cargar_audio_por_nombre("maderacrujiente")
	if sonido_latido.stream == null:
		sonido_latido.stream = _cargar_audio_por_nombre("ritmocardiaco")

	_asignar_buses_audio()

	asegurar_loop(musica_inicio.stream)
	asegurar_loop(musica_final.stream)
	asegurar_loop(sonido_viento.stream)
	asegurar_loop(sonido_viento_final.stream)
	asegurar_loop(sonido_latido.stream)
	_desactivar_loop(sonido_crujido.stream)

	timer_crujido.one_shot = true
	if not timer_crujido.timeout.is_connected(_on_timer_crujido_timeout):
		timer_crujido.timeout.connect(_on_timer_crujido_timeout)

	cargar_y_aplicar_ajustes()


func _asignar_buses_audio() -> void:
	var bus_music: StringName = &"Music" if AudioServer.get_bus_index("Music") != -1 else &"Master"
	var bus_sfx: StringName = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	musica_inicio.bus = bus_music
	musica_final.bus = bus_music
	sonido_viento.bus = bus_sfx
	sonido_viento_final.bus = bus_sfx
	sonido_crujido.bus = bus_sfx
	sonido_latido.bus = bus_sfx


func cargar_y_aplicar_ajustes() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(RUTA_AJUSTES)
	if err == OK:
		volumen_musica = clampf(float(cfg.get_value("audio", "music_volume", 0.8)), 0.0, 1.0)
		volumen_sfx = clampf(float(cfg.get_value("audio", "sfx_volume", 0.8)), 0.0, 1.0)
		brillo = clampf(float(cfg.get_value("video", "brightness", 1.0)), 0.6, 1.4)
		pantalla_completa = bool(cfg.get_value("video", "fullscreen", false))
	else:
		volumen_musica = 0.8
		volumen_sfx = 0.8
		brillo = 1.0
		pantalla_completa = false

	establecer_volumen_musica(volumen_musica, false)
	establecer_volumen_sfx(volumen_sfx, false)
	establecer_brillo(brillo, false)
	establecer_pantalla_completa(pantalla_completa, false)


func guardar_ajustes() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_volume", volumen_musica)
	cfg.set_value("audio", "sfx_volume", volumen_sfx)
	cfg.set_value("video", "brightness", brillo)
	cfg.set_value("video", "fullscreen", pantalla_completa)
	cfg.save(RUTA_AJUSTES)


func establecer_volumen_musica(valor: float, guardar: bool = true) -> void:
	volumen_musica = clampf(valor, 0.0, 1.0)
	_aplicar_volumen_bus("Music", volumen_musica)
	if guardar:
		guardar_ajustes()


func establecer_volumen_sfx(valor: float, guardar: bool = true) -> void:
	volumen_sfx = clampf(valor, 0.0, 1.0)
	_aplicar_volumen_bus("SFX", volumen_sfx)
	if guardar:
		guardar_ajustes()


func establecer_brillo(valor: float, guardar: bool = true) -> void:
	brillo = clampf(valor, 0.6, 1.4)
	if is_instance_valid(world_environment) and world_environment.environment != null:
		world_environment.environment.adjustment_enabled = true
		world_environment.environment.adjustment_brightness = brillo
	if guardar:
		guardar_ajustes()


func establecer_pantalla_completa(activo: bool, guardar: bool = true) -> void:
	pantalla_completa = activo
	if DisplayServer.get_name() != "headless":
		var modo_actual: int = DisplayServer.window_get_mode()
		var modo_objetivo: int = DisplayServer.WINDOW_MODE_FULLSCREEN if activo else DisplayServer.WINDOW_MODE_WINDOWED
		if modo_actual != modo_objetivo:
			DisplayServer.window_set_mode(modo_objetivo)
	if guardar:
		guardar_ajustes()


func _aplicar_volumen_bus(nombre_bus: String, valor_lineal: float) -> void:
	var idx: int = AudioServer.get_bus_index(nombre_bus)
	if idx == -1:
		return
	var silenciado: bool = valor_lineal <= 0.001
	AudioServer.set_bus_mute(idx, silenciado)
	if not silenciado:
		AudioServer.set_bus_volume_db(idx, linear_to_db(valor_lineal))
	else:
		AudioServer.set_bus_volume_db(idx, -80.0)


func _process(delta: float) -> void:
	if not Global.fase_tension_activa or not sonido_latido.playing or _en_pulso_foto or _musica_cortada_por_foto or _en_tension_salida:
		return

	if _esta_en_menu_o_pausa():
		_tiempo_quieta = 0.0
		if _latido_elevado:
			_latido_elevado = false
			_animar_latido(VOLUMEN_LATIDO_BASE_DB, 0.6)
		return

	var jugador: Node = _obtener_jugador()
	if jugador == null:
		_tiempo_quieta = 0.0
		if _latido_elevado:
			_latido_elevado = false
			_animar_latido(VOLUMEN_LATIDO_BASE_DB, 0.6)
		return

	var velocidad: Vector2 = jugador.velocity if "velocity" in jugador else Vector2.ZERO
	var esta_caminando: bool = jugador.is_physics_processing() and velocidad.length() > 10.0 and not CajaDialogo.visible

	if esta_caminando:
		_tiempo_quieta = 0.0
		if _latido_elevado:
			_latido_elevado = false
			_animar_latido(VOLUMEN_LATIDO_BASE_DB, 0.8)
	else:
		_tiempo_quieta += delta
		if _tiempo_quieta >= TIEMPO_QUIETA_LATIDO and not _latido_elevado:
			_latido_elevado = true
			_animar_latido(VOLUMEN_LATIDO_QUIETA_DB, 1.2)


func asegurar_loop(stream: AudioStream) -> void:
	if stream == null:
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD


func _desactivar_loop(stream: AudioStream) -> void:
	if stream == null:
		return
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED


func _cargar_audio_por_nombre(nombre_base: String) -> AudioStream:
	for ext in [".ogg", ".wav", ".mp3"]:
		var ruta: String = "res://assets/sonidos/%s%s" % [nombre_base, ext]
		if ResourceLoader.exists(ruta):
			var recurso: Resource = ResourceLoader.load(ruta)
			if recurso is AudioStream:
				return recurso as AudioStream
	return null


func iniciar_musica_base() -> void:
	if Global.musica_inicio_activa or Global.fase_tension_activa or _musica_cortada_por_foto or Global.baul_foto_vista or Global.climax_baul_completado:
		return
	Global.musica_inicio_activa = true

	if musica_inicio.stream == null:
		musica_inicio.stream = _cargar_audio_por_nombre("cancionfondoinicionew")
	if musica_inicio.stream == null:
		push_warning("AmbienteGlobal: no se pudo cargar 'cancionfondoinicionew' (verifica que sea un archivo MP3/OGG/WAV válido).")
		return

	asegurar_loop(musica_inicio.stream)
	_matar_tween(_tween_musica_inicio)
	musica_inicio.volume_db = VOLUMEN_SILENCIO_DB
	musica_inicio.play()
	_tween_musica_inicio = create_tween()
	_tween_musica_inicio.tween_property(musica_inicio, "volume_db", VOLUMEN_MUSICA_INICIO_DB, 2.0)


func activar_fase_tension() -> void:
	if Global.fase_tension_activa or _musica_cortada_por_foto or Global.baul_foto_vista or Global.climax_baul_completado:
		return
	Global.fase_tension_activa = true

	# 1. Crossfade de música (2.5s)
	_matar_tween(_tween_musica_inicio)
	if musica_inicio.playing:
		_tween_musica_inicio = create_tween()
		_tween_musica_inicio.tween_property(musica_inicio, "volume_db", VOLUMEN_APAGADO_DB, 2.5)
		_tween_musica_inicio.tween_callback(func():
			if is_instance_valid(musica_inicio):
				musica_inicio.stop()
		)

	if musica_final.stream == null:
		musica_final.stream = _cargar_audio_por_nombre("cancionfondofinalnew")
	if musica_final.stream != null:
		asegurar_loop(musica_final.stream)
		_matar_tween(_tween_musica_final)
		musica_final.volume_db = VOLUMEN_SILENCIO_DB
		musica_final.play()
		_tween_musica_final = create_tween()
		_tween_musica_final.tween_property(musica_final, "volume_db", VOLUMEN_MUSICA_FINAL_DB, 2.5)
	else:
		push_warning("AmbienteGlobal: no se pudo cargar 'cancionfondofinalnew' (verifica que sea un archivo MP3/OGG/WAV válido).")

	# 2. Viento invernal en bucle con fade-in leve
	if sonido_viento.stream == null:
		sonido_viento.stream = _cargar_audio_por_nombre("vientoafuera")
	if sonido_viento.stream != null:
		asegurar_loop(sonido_viento.stream)
		_matar_tween(_tween_viento)
		sonido_viento.volume_db = VOLUMEN_SILENCIO_DB
		sonido_viento.play()
		_tween_viento = create_tween()
		_tween_viento.tween_property(sonido_viento, "volume_db", VOLUMEN_VIENTO_DB, 2.5)

	# 3. Crujidos de madera periódicos
	if sonido_crujido.stream == null:
		sonido_crujido.stream = _cargar_audio_por_nombre("maderacrujiente")
		_desactivar_loop(sonido_crujido.stream)
	timer_crujido.start(randf_range(CRUJIDO_MIN_SEG, CRUJIDO_MAX_SEG))

	# 4. Latido del corazón sutil en bucle
	if sonido_latido.stream == null:
		sonido_latido.stream = _cargar_audio_por_nombre("ritmocardiaco")
	if sonido_latido.stream != null:
		asegurar_loop(sonido_latido.stream)
		_matar_tween(_tween_latido)
		_tiempo_quieta = 0.0
		_latido_elevado = false
		sonido_latido.volume_db = VOLUMEN_LATIDO_BASE_DB
		sonido_latido.play()


func atenuar_musica_baul(activar: bool) -> void:
	if _musica_cortada_por_foto or Global.baul_foto_vista or Global.climax_baul_completado:
		return
	if not Global.fase_tension_activa or not musica_final.playing:
		return
	var objetivo_db: float = (VOLUMEN_MUSICA_FINAL_DB + ATENUACION_BAUL_DB) if activar else VOLUMEN_MUSICA_FINAL_DB
	_matar_tween(_tween_musica_final)
	_tween_musica_final = create_tween()
	_tween_musica_final.tween_property(musica_final, "volume_db", objetivo_db, 0.6)


func ejecutar_corte_foto() -> void:
	_musica_cortada_por_foto = true
	_matar_tween(_tween_musica_inicio)
	_matar_tween(_tween_musica_final)
	if is_instance_valid(musica_inicio) and musica_inicio.playing:
		musica_inicio.stop()
	if is_instance_valid(musica_final):
		musica_final.stop()

	# Mantener activo el viento invernal
	if sonido_viento.stream == null:
		sonido_viento.stream = _cargar_audio_por_nombre("vientoafuera")
	if sonido_viento.stream != null and not sonido_viento.playing:
		asegurar_loop(sonido_viento.stream)
		sonido_viento.volume_db = VOLUMEN_VIENTO_DB
		sonido_viento.play()

	# Único golpe grave y claro de latido (~1.2s), luego queda muy tenue en reposo
	if sonido_latido.stream == null:
		sonido_latido.stream = _cargar_audio_por_nombre("ritmocardiaco")
	if sonido_latido.stream != null:
		asegurar_loop(sonido_latido.stream)
		_matar_tween(_tween_latido)
		_en_pulso_foto = true
		_tiempo_quieta = 0.0
		_latido_elevado = false
		sonido_latido.volume_db = VOLUMEN_LATIDO_GOLPE_DB
		sonido_latido.play(0.0)
		_tween_latido = create_tween()
		_tween_latido.tween_interval(0.55)
		_tween_latido.tween_property(sonido_latido, "volume_db", VOLUMEN_LATIDO_REPOSO_FOTO_DB, 0.65)
		_tween_latido.tween_callback(func():
			_en_pulso_foto = false
		)


func activar_tension_salida() -> void:
	_musica_cortada_por_foto = true
	_en_tension_salida = true
	_en_pulso_foto = false

	_matar_tween(_tween_musica_inicio)
	_matar_tween(_tween_musica_final)
	if is_instance_valid(musica_inicio) and musica_inicio.playing:
		musica_inicio.stop()
	if is_instance_valid(musica_final) and musica_final.playing:
		musica_final.stop()

	# Viento ligeramente más presente (+2.5 dB con Tween de 1.0s)
	if sonido_viento.stream == null:
		sonido_viento.stream = _cargar_audio_por_nombre("vientoafuera")
	if sonido_viento.stream != null:
		asegurar_loop(sonido_viento.stream)
		_matar_tween(_tween_viento)
		if not sonido_viento.playing:
			sonido_viento.volume_db = VOLUMEN_VIENTO_DB
			sonido_viento.play()
		_tween_viento = create_tween()
		_tween_viento.tween_property(sonido_viento, "volume_db", VOLUMEN_VIENTO_SALIDA_DB, 1.0)

	# Latido continuo y notorio (-10 dB) durante el monólogo y el recorrido a la salida
	if sonido_latido.stream == null:
		sonido_latido.stream = _cargar_audio_por_nombre("ritmocardiaco")
	if sonido_latido.stream != null:
		asegurar_loop(sonido_latido.stream)
		_matar_tween(_tween_latido)
		if not sonido_latido.playing:
			sonido_latido.volume_db = VOLUMEN_LATIDO_BASE_DB
			sonido_latido.play()
		_tween_latido = create_tween()
		_tween_latido.tween_property(sonido_latido, "volume_db", VOLUMEN_LATIDO_SALIDA_DB, 0.8)


func activar_ventisca_final() -> void:
	_musica_cortada_por_foto = true
	_en_tension_salida = true
	_en_pulso_foto = false

	_matar_tween(_tween_musica_inicio)
	_matar_tween(_tween_musica_final)
	if is_instance_valid(musica_inicio) and musica_inicio.playing:
		musica_inicio.stop()
	if is_instance_valid(musica_final) and musica_final.playing:
		musica_final.stop()
	if is_instance_valid(timer_crujido):
		timer_crujido.stop()

	# Transición suave: viento interior (vientoafuera) se retira mientras entra vientonievefinal
	_matar_tween(_tween_viento)
	if is_instance_valid(sonido_viento) and sonido_viento.playing:
		_tween_viento = create_tween()
		_tween_viento.tween_property(sonido_viento, "volume_db", VOLUMEN_APAGADO_DB, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tween_viento.tween_callback(func():
			if is_instance_valid(sonido_viento):
				sonido_viento.stop()
		)

	# Nuevo audio vientonievefinal protagonista y envolvente (fade-in gradual de 2.0s)
	if sonido_viento_final.stream == null:
		sonido_viento_final.stream = _cargar_audio_por_nombre("vientonievefinal")
	if sonido_viento_final.stream != null:
		asegurar_loop(sonido_viento_final.stream)
		_matar_tween(_tween_viento_final)
		sonido_viento_final.volume_db = VOLUMEN_SILENCIO_DB
		if not sonido_viento_final.playing:
			sonido_viento_final.play()
		_tween_viento_final = create_tween()
		_tween_viento_final.tween_property(sonido_viento_final, "volume_db", VOLUMEN_VIENTO_NIEVE_FINAL_DB, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Atenuación suave del latido hasta detenerlo (fade-out 2.0s)
	_matar_tween(_tween_latido)
	if is_instance_valid(sonido_latido) and sonido_latido.playing:
		_tween_latido = create_tween()
		_tween_latido.tween_property(sonido_latido, "volume_db", VOLUMEN_APAGADO_DB, 2.0)
		_tween_latido.tween_callback(func():
			if is_instance_valid(sonido_latido):
				sonido_latido.stop()
		)


func detener_ventisca_final() -> void:
	_matar_tween(_tween_musica_inicio)
	_matar_tween(_tween_musica_final)
	_matar_tween(_tween_viento)
	_matar_tween(_tween_viento_final)
	_matar_tween(_tween_latido)

	if is_instance_valid(timer_crujido):
		timer_crujido.stop()
	if is_instance_valid(musica_inicio) and musica_inicio.playing:
		musica_inicio.stop()
	if is_instance_valid(musica_final) and musica_final.playing:
		musica_final.stop()

	if is_instance_valid(sonido_viento_final) and sonido_viento_final.playing:
		_tween_viento_final = create_tween()
		_tween_viento_final.tween_property(sonido_viento_final, "volume_db", VOLUMEN_APAGADO_DB, 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tween_viento_final.tween_callback(func():
			if is_instance_valid(sonido_viento_final):
				sonido_viento_final.stop()
		)

	if is_instance_valid(sonido_viento) and sonido_viento.playing:
		_tween_viento = create_tween()
		_tween_viento.tween_property(sonido_viento, "volume_db", VOLUMEN_APAGADO_DB, 2.5)
		_tween_viento.tween_callback(func():
			if is_instance_valid(sonido_viento):
				sonido_viento.stop()
		)

	if is_instance_valid(sonido_latido) and sonido_latido.playing:
		_tween_latido = create_tween()
		_tween_latido.tween_property(sonido_latido, "volume_db", VOLUMEN_APAGADO_DB, 2.0)
		_tween_latido.tween_callback(func():
			if is_instance_valid(sonido_latido):
				sonido_latido.stop()
		)

	if is_instance_valid(sonido_crujido) and sonido_crujido.playing:
		sonido_crujido.stop()


func aplicar_oscuridad_escena(escena: Node, duracion_tween: float = 0.0) -> void:
	if escena == null or not Global.nieve_exterior_activa:
		return

	var modulacion: CanvasModulate = escena.get_node_or_null("ModulacionNoche") as CanvasModulate
	if modulacion == null:
		for hijo in escena.get_children():
			if hijo is CanvasModulate:
				modulacion = hijo as CanvasModulate
				break

	var luces: Array[PointLight2D] = []
	_recoger_luces_puntuales(escena, luces)

	if duracion_tween <= 0.0:
		if modulacion != null:
			modulacion.color = COLOR_CASA_OSCURA
		for luz in luces:
			luz.energy = _calcular_energia_oscura(luz)
		return

	var tw: Tween = escena.create_tween()
	tw.set_parallel(true)
	if modulacion != null:
		tw.tween_property(modulacion, "color", COLOR_CASA_OSCURA, duracion_tween).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for luz in luces:
		var energia_obj: float = _calcular_energia_oscura(luz)
		tw.tween_property(luz, "energy", energia_obj, duracion_tween).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _recoger_luces_puntuales(nodo: Node, salida: Array[PointLight2D]) -> void:
	for hijo in nodo.get_children():
		if hijo is CanvasLayer:
			continue
		if hijo is PointLight2D:
			salida.append(hijo as PointLight2D)
		_recoger_luces_puntuales(hijo, salida)


func _calcular_energia_oscura(luz: PointLight2D) -> float:
	if not luz.has_meta("_energia_base_escena"):
		luz.set_meta("_energia_base_escena", luz.energy)
	var base: float = float(luz.get_meta("_energia_base_escena"))
	var es_exterior: bool = luz.name.contains("Luna") or luz.name.contains("Ventana")
	var factor: float = FACTOR_LUZ_EXTERIOR_OSCURA if es_exterior else FACTOR_LUZ_INTERIOR_OSCURA
	return base * factor


func detener_todo() -> void:
	_matar_tween(_tween_musica_inicio)
	_matar_tween(_tween_musica_final)
	_matar_tween(_tween_viento)
	_matar_tween(_tween_viento_final)
	_matar_tween(_tween_latido)
	_tween_musica_inicio = null
	_tween_musica_final = null
	_tween_viento = null
	_tween_viento_final = null
	_tween_latido = null

	if is_instance_valid(timer_crujido):
		timer_crujido.stop()
	if is_instance_valid(musica_inicio):
		musica_inicio.stop()
	if is_instance_valid(musica_final):
		musica_final.stop()
	if is_instance_valid(sonido_viento):
		sonido_viento.stop()
	if is_instance_valid(sonido_viento_final):
		sonido_viento_final.stop()
	if is_instance_valid(sonido_crujido):
		sonido_crujido.stop()
	if is_instance_valid(sonido_latido):
		sonido_latido.stop()

	_tiempo_quieta = 0.0
	_latido_elevado = false
	_musica_cortada_por_foto = false
	_en_pulso_foto = false
	_en_tension_salida = false
	Global.musica_inicio_activa = false
	Global.fase_tension_activa = false
	Global.ruido_arriba_reproducido = false


func _on_timer_crujido_timeout() -> void:
	if not Global.fase_tension_activa:
		return
	if sonido_crujido.stream != null and not _esta_en_menu_o_pausa():
		sonido_crujido.volume_db = VOLUMEN_CRUJIDO_DB
		sonido_crujido.pitch_scale = randf_range(0.92, 1.08)
		sonido_crujido.play()
	timer_crujido.start(randf_range(CRUJIDO_MIN_SEG, CRUJIDO_MAX_SEG))


func _animar_latido(volumen_objetivo: float, duracion: float) -> void:
	_matar_tween(_tween_latido)
	_tween_latido = create_tween()
	_tween_latido.tween_property(sonido_latido, "volume_db", volumen_objetivo, duracion)


func _esta_en_menu_o_pausa() -> bool:
	if get_tree().paused:
		return true
	if is_instance_valid(InventarioUI):
		if InventarioUI.contenedor_menu.visible or InventarioUI.visor_nota.visible:
			return true
	var escena_actual: Node = get_tree().current_scene
	if escena_actual == null:
		return true
	var ruta: String = escena_actual.scene_file_path
	if ruta.ends_with("main.tscn") or ruta.ends_with("cinematica.tscn"):
		return true
	return false


func _obtener_jugador() -> Node:
	var jugador: Node = get_tree().get_first_node_in_group("jugador")
	if jugador != null:
		return jugador
	var escena_actual: Node = get_tree().current_scene
	if escena_actual != null:
		return escena_actual.find_child("Jugador", true, false)
	return null


func _matar_tween(tween: Tween) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
