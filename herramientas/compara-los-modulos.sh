#!/usr/bin/env bash
# =============================================================================
# compara-los-modulos.sh — que modulos tiene cada nodo, y en que se diferencian.
#
# Responsabilidad: sacar la lista de modulos cargados de este nodo y la del
# otro, traerlas a la misma maquina y decir en que se diferencian.
#
# POR QUE EXISTE: la lista de modulos es lo UNICO que dice de que es capaz un
# servidor. Cuando algo funciona en una maquina y no en otra, y la configuracion
# es la misma, lo que hay que comparar son las listas de modulos y no la
# configuracion. A mano son cuatro ordenes, una copia entre maquinas y un diff;
# aqui es una orden.
#
# NO TOCA NADA EN NINGUNA DE LAS DOS MAQUINAS: las dos ordenes que ejecuta solo
# leen. No escribe configuracion, no activa ni desactiva ningun modulo y no
# recarga el servidor.
#
# NO HACE FALTA TENER CLAVES SSH. Pide la contrasena, que es lo normal en el
# laboratorio. Son dos: la de la conexion al otro nodo y la de sus privilegios,
# porque preguntar por los modulos lee la configuracion y eso necesita permisos.
#
# NO LO INSTALA EL GUION DEL PROYECTO, y es a proposito: no es configuracion del
# servidor, es una herramienta de consulta del capitulo del sistema de modulos.
#
# Uso:  ./compara-los-modulos.sh            (compara con el otro nodo)
#       ./compara-los-modulos.sh nodo-b     (compara con el que se diga)
# =============================================================================

set -euo pipefail

# ----------------------------- Configuracion ---------------------------------

# Donde se dejan las dos listas. Se quedan ahi a proposito: despues de ver el
# resumen suele querer mirarse una de las dos entera.
readonly CARPETA_DE_LISTAS="/tmp"

# La orden que saca la lista, identica en las dos maquinas. El 2>/dev/null se
# come el aviso sobre el nombre del servidor, que sale siempre y no es un fallo.
readonly ORDEN_DE_LA_LISTA="sudo apachectl -M 2>/dev/null | grep -o '^ [a-z0-9_]*_module' | tr -d ' ' | sort"

# ----------------------------- Utilidades ------------------------------------

# Deja un fichero ordenado de una manera que no dependa del idioma de la maquina.
#
# POR QUE HACE FALTA: las dos listas las ordena cada nodo por su cuenta, y el
# orden de «sort» depende del idioma configurado. Si los dos nodos no coinciden,
# «comm» se niega a comparar diciendo que la entrada no esta ordenada. Ordenando
# aqui las dos con el mismo criterio, de donde vengan da igual.
#
# Args:
#   $1: el fichero que se ordena, en su sitio.
ordena_igual() {
	LC_ALL=C sort -o "$1" "$1"
}

# LA SALIDA NORMAL DE ESTE GUION ES SU RESULTADO, asi que los avisos de marcha
# van a la salida de errores: la lista se puede encauzar a un fichero sin
# llevarse los mensajes. Se dice ANTES de cargar el modulo, que lo respeta.
SALIDA_DE_LOS_AVISOS=2

# Los avisos son del proyecto, no de este guion: viven en biblioteca/aviso.sh y
# los comparten los cuatro. Estaban escritos cuatro veces, una en cada uno.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../biblioteca" && pwd)/aviso.sh"

# Dice cual es el otro nodo, a partir del nombre de esta maquina.
#
# POR QUE SE DEDUCE Y NO SE ESCRIBE: asi el mismo fichero vale en los dos nodos
# sin cambiarle nada, y no hay ningun nombre dentro que haya que ajustar cuando
# el guion viaja de una maquina a la otra.
#
# Returns:
#   Escribe el nombre del otro nodo por la salida normal.
#
# Raises:
#   Termina el guion si esta maquina no es uno de los dos nodos del laboratorio.
el_otro_nodo() {
	case "$(hostname)" in
		nodo-a) printf 'nodo-b' ;;
		nodo-b) printf 'nodo-a' ;;
		*) aborta "esta maquina no es nodo-a ni nodo-b: dime con cual comparar" ;;
	esac
}

# ----------------------------- El trabajo ------------------------------------

# Saca la lista de modulos de esta maquina.
#
# Args:
#   $1: el fichero donde se deja la lista.
lista_de_aqui() {
	local fichero="$1"
	informa "lista de $(hostname): hacen falta privilegios"
	eval "$ORDEN_DE_LA_LISTA" > "$fichero"
	ordena_igual "$fichero"
	informa "$(wc -l < "$fichero") modulos en $(hostname)"
}

# Saca la lista de modulos del otro nodo y la trae a esta maquina.
#
# SE PIDE CON -t PORQUE AL OTRO LADO HAY QUE ESCRIBIR UNA CONTRASENA: sin
# terminal, la peticion de privilegios del otro nodo no tiene donde preguntar y
# la orden falla sin explicar por que.
#
# Args:
#   $1: el nodo con el que se compara.
#   $2: el fichero donde se deja la lista.
#
# Raises:
#   Termina el guion si el otro nodo no contesta o no deja ejecutar la orden.
lista_de_alla() {
	local destino="$1" fichero="$2"

	informa "lista de $destino: va a pedir la contrasena de la conexion y la de sus privilegios"
	if ! ssh -t "$destino" "$ORDEN_DE_LA_LISTA" > "$fichero" 2>/dev/null; then
		aborta "no he podido sacar la lista de $destino"
	fi

	# ssh con -t devuelve las lineas terminadas como las de un terminal, con un
	# retorno de carro de mas al final. Sin quitarlo, TODAS las lineas salen
	# distintas al comparar y parece que las dos maquinas no tienen nada en comun.
	sed -i 's/\r$//' "$fichero"
	ordena_igual "$fichero"

	[[ -s "$fichero" ]] || aborta "la lista de $destino ha venido vacia"
	informa "$(wc -l < "$fichero") modulos en $destino"
}

# Dice en que se diferencian las dos listas.
#
# Args:
#   $1: el nombre de este nodo.
#   $2: el nombre del otro.
#   $3: el fichero con la lista de este nodo.
#   $4: el fichero con la lista del otro.
compara_las_listas() {
	local aqui="$1" alla="$2" fichero_de_aqui="$3" fichero_de_alla="$4"
	local solo_aqui solo_alla

	solo_aqui="$(LC_ALL=C comm -23 "$fichero_de_aqui" "$fichero_de_alla")"
	solo_alla="$(LC_ALL=C comm -13 "$fichero_de_aqui" "$fichero_de_alla")"

	printf '\n'
	if [[ -z "$solo_aqui" && -z "$solo_alla" ]]; then
		printf '  Las dos maquinas tienen los mismos modulos.\n'
	else
		if [[ -n "$solo_aqui" ]]; then
			printf '  Solo en %s:\n' "$aqui"
			printf '    %s\n' $solo_aqui
		fi
		if [[ -n "$solo_alla" ]]; then
			printf '  Solo en %s:\n' "$alla"
			printf '    %s\n' $solo_alla
		fi
		printf '\n  Esa diferencia es lo que separa a las dos maquinas. Dos servidores de\n'
		printf '  la misma version con listas distintas NO pueden hacer lo mismo.\n'
	fi

	printf '\n  Las listas enteras: %s y %s\n\n' "$fichero_de_aqui" "$fichero_de_alla"
}

# ---------------------------------------------------------------------------
# Programa principal
# ---------------------------------------------------------------------------

main() {
	if [[ $# -gt 1 ]]; then
		aborta "uso: ./compara-los-modulos.sh [nodo]"
	fi

	local aqui alla fichero_de_aqui fichero_de_alla
	aqui="$(hostname)"
	alla="${1:-$(el_otro_nodo)}"

	[[ "$alla" != "$aqui" ]] || aborta "no tiene sentido comparar $aqui consigo misma"

	fichero_de_aqui="$CARPETA_DE_LISTAS/modulos-$aqui.txt"
	fichero_de_alla="$CARPETA_DE_LISTAS/modulos-$alla.txt"

	printf '\n  Modulos de %s y de %s\n\n' "$aqui" "$alla"

	lista_de_aqui "$fichero_de_aqui"
	lista_de_alla "$alla" "$fichero_de_alla"
	compara_las_listas "$aqui" "$alla" "$fichero_de_aqui" "$fichero_de_alla"
}

main "$@"
