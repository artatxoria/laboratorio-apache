#!/bin/bash
#
# inicio.sh — deja un nodo del laboratorio en el estado que el proyecto
# necesita, partiendo de un Linux recien instalado.
#
# ESTE FICHERO NO HACE NADA POR SI MISMO, y es a proposito: carga los modulos
# de biblioteca/ y ordena los pasos. Todo lo que ocurre de verdad esta en un
# modulo, y este guion se lee como el indice de lo que le pasa a la maquina.
#
# POR QUE EXISTE EL PROYECTO, que es la pieza que mas cuesta entender: buena
# parte del estado de un servidor NO vive en ficheros de configuracion. Que un
# paquete este instalado, que un servicio este habilitado, que un certificado
# exista o que una carpeta tenga tal dueno son efectos de ordenes que alguien
# ejecuto una vez. Guardando solo la configuracion, al volver al punto de
# retorno falta la mitad del estado; guardando ademas esto, no falta nada.
#
# ES IDEMPOTENTE: se puede volver a ejecutar sobre un nodo ya preparado sin que
# rompa nada. Un guion de puesta en marcha que solo se puede ejecutar una vez
# no sirve de red de seguridad, que es para lo que esta.
#
# Uso:    sudo ./inicio.sh <nodo-a|nodo-b>

set -euo pipefail

# ---------------------------------------------------------------------------
# Carga de la biblioteca
# ---------------------------------------------------------------------------
#
# EL ORDEN DE LAS DOS PRIMERAS LINEAS NO ES INDIFERENTE: «aviso» no depende de
# nada y todos dependen de el, y «entorno» resuelve donde esta cada cosa en
# esta maquina, que es lo que los demas dan por hecho. Los ocho restantes van
# en el orden en que se usan.
#
# NO SON INDEPENDIENTES ENTRE SI, aunque este comentario lo dijo hasta el
# 19/12/2026. Hay dos dependencias, y las dos van hacia configuracion.sh:
# cifrado.sh le pide el usuario del servidor, y sitios.sh, las dos funciones
# que retiran lo que el proyecto ya no trae. Funciona en cualquier orden de
# carga porque bash busca una funcion cuando se la llama, no cuando se carga
# el modulo, y para entonces estan cargados todos. Pero quien pruebe uno de
# esos dos modulos por separado tiene que cargar tambien configuracion.sh.

readonly BIBLIOTECA="$(cd "$(dirname "${BASH_SOURCE[0]}")/biblioteca" && pwd)"

source "$BIBLIOTECA/aviso.sh"
source "$BIBLIOTECA/entorno.sh"
source "$BIBLIOTECA/nodo.sh"
source "$BIBLIOTECA/carpetas.sh"
source "$BIBLIOTECA/servicio.sh"
source "$BIBLIOTECA/extensiones.sh"
source "$BIBLIOTECA/cifrado.sh"
source "$BIBLIOTECA/configuracion.sh"
source "$BIBLIOTECA/sitios.sh"
source "$BIBLIOTECA/registros.sh"

# ---------------------------------------------------------------------------
# Programa principal
# ---------------------------------------------------------------------------

# Prepara el nodo entero, en el orden en que cada paso necesita al anterior.
#
# EL ORDEN ES PARTE DEL CONTENIDO: el contenido de los sitios va antes de la
# configuracion que los publica, la comprobacion de permisos va despues de que
# la configuracion este puesta, y la recarga va al final de todo lo que cambia
# ficheros. Lo ultimo de todo es comprobar que el servidor contesta, porque
# anunciar un nodo listo sin preguntarselo es la unica forma que tiene este
# guion de mentir.
#
# $1 — el nodo a preparar.
main() {
	if [[ $# -ne 1 ]]; then
		aborta "uso: sudo ./inicio.sh <${NODOS_VALIDOS[0]}|${NODOS_VALIDOS[1]}>"
	fi

	local nodo="$1"

	printf '\n  Preparando el nodo «%s» del laboratorio (familia %s)\n\n' "$nodo" "$FAMILIA"

	exige_nodo_valido "$nodo"
	exige_privilegios "$nodo"

	[[ -f "$FICHERO_DE_NODOS" ]] || aborta "no encuentro $FICHERO_DE_NODOS"

	comprueba_la_identidad "$nodo"
	prepara_las_carpetas "$nodo"
	instala_apache
	habilita_el_servicio
	activa_los_modulos
	prepara_el_certificado
	prepara_las_claves
	instala_la_configuracion "$nodo"
	retira_la_configuracion_de_seguridad
	prepara_los_sitios
	retira_el_sitio_de_la_distribucion
	instala_los_sitios "$nodo"
	comprueba_los_permisos_de_la_configuracion
	comprueba_la_rotacion
	recarga_el_servidor
	comprueba_que_responde
	recuerda_las_equivalencias

	# EL MENSAJE DICE LO QUE SE HA COMPROBADO, NI UNA PALABRA MAS. Antes decia
	# «respondiendo», y lo comprobado es que el servicio esta activo y que el
	# puerto 80 acepta conexiones en esta maquina: nadie ha pedido una pagina,
	# ni mirado el 443 o el 8080, ni probado desde fuera. Eso es lo que pide la
	# linea siguiente, y por eso va despues.
	# LOS AVISOS SE REPITEN AQUI, que es donde se mira. Y si los hay, el mensaje
	# lo dice: un nodo con una comprobacion de seguridad sin hacer no se anuncia
	# con la misma frase que uno al que no le falta nada.
	if repite_los_avisos; then
		printf '\n  Nodo «%s» preparado: Apache instalado, servicio activo y puerto 80 aceptando conexiones.\n' "$nodo"
	else
		printf '\n  Nodo «%s» preparado, CON AVISOS PENDIENTES: Apache instalado, servicio activo y puerto 80 aceptando conexiones.\n' "$nodo"
	fi
	printf '  Compruebalo desde el navegador: http://%s\n\n' "$nodo"
}

main "$@"
