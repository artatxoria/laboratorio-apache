#!/bin/bash
#
# nodo.sh — quien ejecuta, donde ejecuta, y si eso cuadra.
#
# RESPONSABILIDAD: todo lo que hay que comprobar ANTES de tocar la maquina.
# Ninguna funcion de este modulo cambia nada: preguntan, confirman y, si algo
# no cuadra, paran.
#
# POR QUE VA SEPARADO: es la unica parte del proyecto que se ejecuta siempre,
# sea lo que sea lo que se vaya a hacer despues. Cualquier guion nuevo que
# actue sobre un nodo deberia empezar cargando esto.

[[ -n "${BIBLIOTECA_NODO:-}" ]] && return 0
readonly BIBLIOTECA_NODO="cargado"

# Comprueba que se esta ejecutando con privilegios de administrador.
#
# Aborta si no, porque todo lo que viene despues los necesita y fallar a mitad
# deja el nodo a medio preparar.
#
# $1 — el nodo que se iba a preparar, solo para repetirlo en el mensaje.
exige_privilegios() {
	if [[ "$(id -u)" -ne 0 ]]; then
		aborta "hay que ejecutarlo con privilegios: sudo ./inicio.sh $1"
	fi
}

# Comprueba que el nombre recibido es uno de los dos nodos del laboratorio.
#
# $1 — el nombre a comprobar.
exige_nodo_valido() {
	local candidato="$1"
	local nodo
	for nodo in "${NODOS_VALIDOS[@]}"; do
		[[ "$candidato" == "$nodo" ]] && return 0
	done
	aborta "'$candidato' no es un nodo del laboratorio. Son: ${NODOS_VALIDOS[*]}"
}

# Comprueba que el nodo es el que dice ser, comparando con el nombre del
# sistema.
#
# NO ABORTA: AVISA. En algunas vias de montaje el nombre del sistema no se
# cambia, y eso no impide trabajar; lo que si importa es que quien ejecuta el
# guion sepa sobre que maquina lo esta ejecutando.
#
# $1 — el nodo que se dice ser.
comprueba_la_identidad() {
	local declarado="$1"
	local real
	real="$(hostname --short)"

	if [[ "$real" == "$declarado" ]]; then
		informa "identidad confirmada: este nodo es '$declarado'"
	else
		informa "AVISO: dices '$declarado' y el sistema se llama '$real'"
		informa "       si la via elegida no cambia el nombre del sistema, es normal"
	fi
}

# Recuerda las equivalencias de nombres que hay que tener escritas, y en que
# tres sitios.
#
# NO LAS ESCRIBE, y es deliberado: el fichero de equivalencias del sistema es
# de la maquina, no del proyecto, y un guion que lo modifique por su cuenta
# puede romper la red de quien lo ejecuta. Se recuerda y lo hace la persona.
recuerda_las_equivalencias() {
	informa "recuerda tener escritas las equivalencias de nombres:"
	printf '\n'
	sed -n '/^# --- Laboratorio/,$p' "$FICHERO_DE_EQUIVALENCIAS" | sed 's/^/      /'
	printf '\n'
	informa "en los DOS nodos y en el equipo del navegador, que puede ser un tercero"
}
