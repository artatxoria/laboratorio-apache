#!/bin/bash
#
# registros.sh — que las trazas no crezcan hasta llenar el disco.
#
# RESPONSABILIDAD: una sola, y consiste en NO MONTAR NADA.
#
# POR QUE ESTE MODULO NO ANADE UNA PIEZA: la distribucion ya trae la rotacion
# configurada para los registros de Apache, y montar el otro mecanismo encima
# es peor que no montar ninguno: uno mueve el fichero mientras el otro sigue
# escribiendo en el, el servidor no se entera, no da ningun error, y las trazas
# desaparecen en silencio.
#
# Lo correcto aqui no es anadir: es comprobar que la pieza que ya hay funciona,
# decirlo, y dejarla en paz.

[[ -n "${BIBLIOTECA_REGISTROS:-}" ]] && return 0
readonly BIBLIOTECA_REGISTROS="cargado"

# Comprueba quien se esta ocupando de que los registros no crezcan sin fin.
comprueba_la_rotacion() {
	if [[ -f /etc/logrotate.d/apache2 ]] || [[ -f /etc/logrotate.d/httpd ]]; then
		informa "la rotacion ya la lleva el mecanismo del sistema: no se toca"
	else
		informa "AVISO: no encuentro la rotacion del sistema para los registros"
		informa "       hay que resolverla antes de poner esto a servir"
	fi
}
