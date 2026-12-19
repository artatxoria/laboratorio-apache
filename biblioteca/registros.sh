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
# Lo correcto aqui no es anadir: es comprobar que la pieza que ya hay esta
# puesta y en marcha, decirlo, y dejarla en paz.

[[ -n "${BIBLIOTECA_REGISTROS:-}" ]] && return 0
readonly BIBLIOTECA_REGISTROS="cargado"

# Donde deja la distribucion las reglas de rotacion, y donde estaria la tarea
# diaria que lanza logrotate si no lo lanza un temporizador. Se pueden cambiar
# desde fuera SOLO PARA PROBAR la funcion sin depender de la maquina: es lo que
# hace pruebas/prueba_los_avisos.sh.
: "${CARPETA_DE_REGLAS_DE_ROTACION:=/etc/logrotate.d}"
: "${TAREA_DIARIA_DE_ROTACION:=/etc/cron.daily/logrotate}"

# Comprueba quien se esta ocupando de que los registros no crezcan sin fin.
#
# ANTES SOLO MIRABA QUE EXISTIERA LA REGLA, y con eso anunciaba que la
# rotacion la llevaba el sistema. Era decir mas de lo comprobado: esa regla la
# trae el paquete de Apache, no el de logrotate, asi que puede estar en una
# maquina donde no haya nadie para leerla. Ahora son las comprobaciones de
# documentacion/observaciones/quien-rota-los-registros.txt, en el guion:
#
#   1. que la regla exista;
#   2. que logrotate este instalado, que es quien la lee;
#   3. que logrotate la acepte en un ensayo en seco (-d), que dice lo que
#      haria SIN TOCAR NADA, ni los registros ni su fichero de estado;
#   4. que algo lo lance: el temporizador del sistema o la tarea diaria.
#
# LO QUE SIGUE SIN COMPROBAR, y se dice: que haya rotado ya. En una maquina
# recien instalada todavia no le ha tocado, asi que pedirlo seria un fallo
# falso cada vez que se monta un nodo nuevo.
#
# NO PARA EL GUION: AVISA. Resolver la rotacion no le toca a este proyecto, y
# montar otro mecanismo encima del que falta seria peor (ver la cabecera).
comprueba_la_rotacion() {
	local regla="$CARPETA_DE_REGLAS_DE_ROTACION/$PAQUETE_DE_APACHE"
	local lanzador=""

	if [[ ! -f "$regla" ]]; then
		# «No la encuentro» y no «no la hay»: lo comprobado es que no esta
		# donde la deja la distribucion, no que no exista en ningun sitio.
		advierte "no encuentro la regla de rotacion de los registros en $regla" \
			"hay que resolverla antes de poner esto a servir"
		return 0
	fi

	if ! command -v logrotate >/dev/null 2>&1; then
		advierte "la regla de rotacion esta, pero logrotate no esta instalado: nadie la lee"
		return 0
	fi

	if ! logrotate -d "$regla" >/dev/null 2>&1; then
		advierte "logrotate no acepta la regla $regla" \
			"repasala con: sudo logrotate -d $regla"
		return 0
	fi

	if [[ "$(systemctl is-enabled logrotate.timer 2>/dev/null || true)" == "enabled" ]]; then
		lanzador="el temporizador logrotate.timer"
	elif [[ -x "$TAREA_DIARIA_DE_ROTACION" ]]; then
		lanzador="la tarea diaria de cron"
	else
		advierte "la regla de rotacion es valida, pero no encuentro nada que lance logrotate"
		return 0
	fi

	informa "rotacion: regla en $regla, aceptada por logrotate y lanzada por $lanzador"
	informa "no se toca; que ya haya rotado no se comprueba, en un nodo nuevo aun no le toca"
}
