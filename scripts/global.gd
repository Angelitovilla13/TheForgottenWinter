extends Node

signal inventario_actualizado
signal objeto_recogido(objeto: Dictionary)
signal pensamiento_actualizado(nuevo_texto: String)

var punto_spawn: String = ""
var gato_revisado_cuartoprota: bool = false
var libros_revisados_cuartoprota: bool = false
var cajon_revisado_cuartoprota: bool = false
var carta_hermana_leida: bool = false
var nota_leida = false
var pensamiento_cocina = false
var regano_mama = false
var pasillo_completado: bool = false
var buscando_llave_hermana: bool = false
var pensamiento_nieve_pasillo: bool = false
var puerta_hermana_abierta: bool = false
var cajon_hermana_visto: bool = false
var cajon_hermana_abierto: bool = false
var baul_desbloqueado: bool = false
var baul_pistas_comentado: bool = false
var baul_folleto_visto: bool = false
var baul_carta_vista: bool = false
var baul_foto_revelada: bool = false
var baul_foto_vista: bool = false
var climax_baul_completado: bool = false
var nieve_exterior_activa: bool = false
var puede_salir_casa: bool = false
var espejo_mareo_visto: bool = false
var musica_inicio_activa: bool = false
var fase_tension_activa: bool = false
var ruido_arriba_reproducido: bool = false

var inventario: Array[Dictionary] = []
var pensamiento_actual: String = "Qué silencio hay en la casa... debería subir a mi cuarto."
var bloqueando_menu_inventario: bool = false
var en_secuencia_final: bool = false


func existe_partida_guardada() -> bool:
	return FileAccess.file_exists("user://savegame.cfg") or FileAccess.file_exists("user://save.dat")


func busqueda_deshabilitada() -> bool:
	return climax_baul_completado or puede_salir_casa


func agregar_objeto(id: String, nombre: String, descripcion: String, icono_ruta: String, imagen_lectura_ruta: String = "") -> void:
	if tiene_objeto(id):
		return
	var objeto: Dictionary = {
		"id": id,
		"nombre": nombre,
		"descripcion": descripcion,
		"icono_ruta": icono_ruta,
		"usado": false,
	}
	if imagen_lectura_ruta != "":
		objeto["imagen_lectura_ruta"] = imagen_lectura_ruta
	inventario.append(objeto)
	inventario_actualizado.emit()
	objeto_recogido.emit(objeto)


func tiene_objeto(id: String) -> bool:
	for objeto in inventario:
		if objeto.get("id", "") == id:
			return true
	return false


func marcar_objeto_usado(id: String, nueva_descripcion: String = "") -> void:
	for objeto in inventario:
		if objeto.get("id", "") == id:
			objeto["usado"] = true
			if nueva_descripcion != "":
				objeto["descripcion"] = nueva_descripcion
			inventario_actualizado.emit()
			return


func eliminar_objeto(id: String) -> void:
	for i in range(inventario.size()):
		if inventario[i].get("id", "") == id:
			inventario.remove_at(i)
			inventario_actualizado.emit()
			return


func cambiar_pensamiento(nuevo_texto: String) -> void:
	pensamiento_actual = nuevo_texto
	pensamiento_actualizado.emit(nuevo_texto)


func reiniciar_estado() -> void:
	punto_spawn = ""
	gato_revisado_cuartoprota = false
	libros_revisados_cuartoprota = false
	cajon_revisado_cuartoprota = false
	carta_hermana_leida = false
	nota_leida = false
	pensamiento_cocina = false
	regano_mama = false
	pasillo_completado = false
	buscando_llave_hermana = false
	pensamiento_nieve_pasillo = false
	puerta_hermana_abierta = false
	cajon_hermana_visto = false
	cajon_hermana_abierto = false
	baul_desbloqueado = false
	baul_pistas_comentado = false
	baul_folleto_visto = false
	baul_carta_vista = false
	baul_foto_revelada = false
	baul_foto_vista = false
	climax_baul_completado = false
	nieve_exterior_activa = false
	puede_salir_casa = false
	espejo_mareo_visto = false
	musica_inicio_activa = false
	fase_tension_activa = false
	ruido_arriba_reproducido = false
	bloqueando_menu_inventario = false
	en_secuencia_final = false
	inventario.clear()
	pensamiento_actual = "Qué silencio hay en la casa... debería subir a mi cuarto."
	inventario_actualizado.emit()
	pensamiento_actualizado.emit(pensamiento_actual)
