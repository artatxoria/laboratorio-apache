#!/bin/bash
#
# aviso.sh — los tres modos que tiene el proyecto de dirigirse a quien lo
# ejecuta: contar un paso, avisar de algo que queda pendiente, o parar.
#
# POR QUE ES UN MODULO Y NO DOS LINEAS EN CADA GUION: estaba escrito cuatro
# veces, una en cada guion del proyecto, y cuatro copias de lo mismo son cuatro
# sitios donde corregir la misma cosa. Es la pieza que mas se gana al separar.
#
# Y LAS CUATRO COPIAS NO ERAN IGUALES, que es lo que obligo a que este modulo
# tenga una opcion: tres mandaban los avisos a la salida normal y una a la de
# errores, a proposito. Unificarlas a ciegas habria roto la que estaba bien.
#
# NO DEPENDE DE NADA. Es el unico modulo del que eso se puede decir, y por eso
# es el primero que se carga.

# Evita que una segunda carga vuelva a declarar lo que ya esta declarado: las
# constantes del proyecto son de solo lectura y la segunda declaracion seria un
# error que abortaria el guion.
[[ -n "${BIBLIOTECA_AVISO:-}" ]] && return 0
readonly BIBLIOTECA_AVISO="cargado"

# Por donde salen los avisos de marcha: 1 la salida normal, 2 la de errores.
#
# UN GUION CUYA SALIDA NORMAL ES SU RESULTADO lo pone a 2 ANTES de cargar este
# modulo. Es el caso del que compara los modulos de dos nodos: su salida es una
# lista que se encauza a un fichero, y los avisos ahi dentro la estropearian.
#
# SE RESPETA LO QUE YA VENGA PUESTO, que es lo que hace la expansion con
# dos puntos e igual: si quien carga el modulo no dice nada, van a la normal.
: "${SALIDA_DE_LOS_AVISOS:=1}"

# Escribe un mensaje de paso.
#
# $* — el texto del mensaje.
informa() {
	printf '  · %s\n' "$*" >&"$SALIDA_DE_LOS_AVISOS"
}

# Los avisos de esta ejecucion, para repetirlos al final.
#
# NO ES DE SOLO LECTURA, a diferencia del resto de lo que declaran los modulos:
# se va llenando mientras el guion avanza.
AVISOS_PENDIENTES=()

# Escribe un aviso y lo apunta para repetirlo al final.
#
# UN AVISO ES ALGO QUE QUEDA PENDIENTE Y NO PARA EL GUION: una comprobacion que
# no ha podido hacerse, una pieza que falta y que no le toca poner al proyecto.
# Antes se escribia con «informa» y salia a mitad de un recorrido largo de
# mensajes; el guion terminaba igual anunciando el nodo preparado, y quien
# leyera solo el final —que es lo que se hace con un guion que acaba sin
# error— no se enteraba. Apuntarlo es lo que permite repetirlo donde se mira.
#
# $1 — la linea principal, que es la que se repite al final.
# $2… — lineas de detalle, que solo salen aqui.
advierte() {
	local linea

	AVISOS_PENDIENTES+=("$1")
	printf '  · AVISO: %s\n' "$1" >&"$SALIDA_DE_LOS_AVISOS"
	shift
	for linea in "$@"; do
		printf '           %s\n' "$linea" >&"$SALIDA_DE_LOS_AVISOS"
	done
}

# Repite los avisos de esta ejecucion, si los hay.
#
# VA JUSTO ANTES DEL MENSAJE FINAL, y es la razon de que los avisos se apunten.
#
# Devuelve:
#   0 si no hubo ningun aviso; 1 si los hubo, para que quien llama ajuste lo
#   que anuncia.
repite_los_avisos() {
	local aviso

	(( ${#AVISOS_PENDIENTES[@]} == 0 )) && return 0

	printf '\n  Quedan %s avisos pendientes:\n' "${#AVISOS_PENDIENTES[@]}" >&"$SALIDA_DE_LOS_AVISOS"
	for aviso in "${AVISOS_PENDIENTES[@]}"; do
		printf '    - %s\n' "$aviso" >&"$SALIDA_DE_LOS_AVISOS"
	done
	return 1
}

# Escribe un mensaje de error y aborta.
#
# VA SIEMPRE A LA SALIDA DE ERROR, sin opcion, para que quien encadene este
# guion con otro pueda separar lo que cuenta de lo que falla.
#
# $* — el texto del error.
aborta() {
	printf '\n  ERROR: %s\n\n' "$*" >&2
	exit 1
}
