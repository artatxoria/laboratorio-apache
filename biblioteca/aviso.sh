#!/bin/bash
#
# aviso.sh — los dos modos que tiene el proyecto de dirigirse a quien lo
# ejecuta: contar un paso, o parar.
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
