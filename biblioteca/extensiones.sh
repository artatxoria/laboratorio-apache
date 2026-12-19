#!/bin/bash
#
# extensiones.sh — los modulos de Apache que el proyecto necesita activados.
#
# POR QUE SE LLAMA «EXTENSIONES» Y NO «MODULOS»: porque este fichero es un
# modulo del proyecto y lo que gestiona son modulos de Apache. Dos cosas
# distintas con el mismo nombre en la misma carpeta son una confusion
# garantizada para quien llegue de fuera, asi que aqui se les llama
# extensiones y en los mensajes se les sigue llamando modulos, que es como
# los nombra Apache.
#
# RESPONSABILIDAD: activar exactamente los que usan las directivas escritas en
# la carpeta de configuracion, y ni uno mas.

[[ -n "${BIBLIOTECA_EXTENSIONES:-}" ]] && return 0
readonly BIBLIOTECA_EXTENSIONES="cargado"

# Activa los modulos que necesitan las directivas de la configuracion propia.
#
# LOS QUE HAY Y NI UNO MAS: son exactamente los que usan las directivas que el
# proyecto tiene escritas. Cargar «por si acaso» es lo contrario del criterio
# de carga minima, y cada modulo de mas anade consumo y cosas que pueden fallar.
#
# ALGUNOS YA VIENEN ACTIVOS en esta distribucion, y la funcion LO DICE en lugar
# de fingir que los ha activado ella.
#
# POR QUE EL PRIMER if MIRA EL ENLACE Y NO EL RESULTADO DE LA ORDEN: a2enmod
# sobre un modulo que ya esta activo TERMINA BIEN, con el mismo codigo de salida
# que si lo hubiera activado, y lo unico que cambia es el texto que imprime.
# Preguntando solo por el codigo de salida, el guion diria «activado» de todos
# y en varios seria mentira.
activa_los_modulos() {
	local modulo
	# lbmethod_byrequests ESTA AQUI AUNQUE EL REPARTO USE EL OTRO METODO, y no
	# es un descuido: es el metodo por omision, el grupo se crea con el antes
	# de que el ProxySet lo cambie, y sin su modulo EL SERVIDOR NO ARRANCA. La
	# comprobacion de sintaxis, ademas, dice que todo esta bien.
	#
	# remoteip ES EL QUE HACE QUE LA ZONA PRIVADA SEPA QUIEN PIDE: detras del
	# reparto, sin el, toda peticion parece venir del nodo que reparte. Ver
	# 030-backend.conf.
	local modulos=(headers deflate expires status ssl proxy proxy_http
		proxy_balancer lbmethod_byrequests lbmethod_bybusyness remoteip)

	if [[ "$FAMILIA" != "debian" ]]; then
		informa "en esta familia los modulos se cargan desde conf.modules.d"
		return 0
	fi

	for modulo in "${modulos[@]}"; do
		if [[ -e "/etc/apache2/mods-enabled/$modulo.load" ]]; then
			informa "modulo ya estaba activo: $modulo"
		elif a2enmod "$modulo" >/dev/null 2>&1; then
			informa "modulo activado: $modulo"
		else
			informa "modulo no disponible en esta maquina: $modulo"
		fi
	done
}
