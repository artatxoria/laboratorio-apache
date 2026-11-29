#!/bin/bash
#
# carpetas.sh — las carpetas de trabajo del nodo.
#
# RESPONSABILIDAD: que exista el sitio donde el proyecto guarda lo suyo. Una
# sola funcion, y va aparte porque no tiene nada que ver con Apache: es terreno
# del laboratorio.
#
# AQUI NO SE CREAN LAS CARPETAS DE LOS SITIOS, y es deliberado: donde vive lo
# que sirve cada sitio es decision de la configuracion de los sitios, y
# adelantarla aqui dejaria el laboratorio con la estructura de los sitios ya
# resuelta antes de que nada explique por que es esa.

[[ -n "${BIBLIOTECA_CARPETAS:-}" ]] && return 0
readonly BIBLIOTECA_CARPETAS="cargado"

# Crea las carpetas de trabajo del nodo si no existen.
#
# NO TOCA LAS QUE YA ESTEN, ni sus permisos: esta funcion prepara el terreno y
# no decide quien es el dueno de que, que es materia de la configuracion de
# seguridad.
#
# $1 — el nodo para el que se preparan.
prepara_las_carpetas() {
	local nodo="$1"
	local carpeta
	local carpetas=(
		"$RAIZ_DEL_LABORATORIO/$nodo"           # trabajo de este nodo
		"$RAIZ_DEL_LABORATORIO/$nodo/copias"    # copias previas a cada cambio arriesgado
	)

	for carpeta in "${carpetas[@]}"; do
		if [[ -d "$carpeta" ]]; then
			informa "ya existe: $carpeta"
		else
			mkdir -p "$carpeta"
			informa "creada:    $carpeta"
		fi
	done
}
