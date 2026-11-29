#!/bin/bash
#
# cifrado.sh — el certificado del servidor y el fichero de claves de la zona
# privada.
#
# RESPONSABILIDAD: generar en la maquina lo que no puede viajar, ponerle los
# permisos y COMPROBAR QUE SE LOS HA PUESTO.
#
# ES EL MODULO MAS DELICADO DEL PROYECTO Y LO ES POR LO QUE NO HACE: no trae
# ninguna clave de ningun sitio. Quien tiene la clave privada no es que pueda
# leer el trafico, es que PUEDE SER EL SERVIDOR.
#
# AQUI NO SE ESCRIBE NINGUNA CONTRASENA. Una contrasena metida en un guion
# acaba en el repositorio, y un repositorio con una contrasena dentro es una
# contrasena comprometida aunque se borre despues, porque la historia la
# conserva. LO QUE SE VERSIONA ES COMO CONSTRUIR EL SERVIDOR, NO SUS SECRETOS.

[[ -n "${BIBLIOTECA_CIFRADO:-}" ]] && return 0
readonly BIBLIOTECA_CIFRADO="cargado"

# Genera el certificado de laboratorio y comprueba los permisos de la clave.
#
# EL CERTIFICADO ES DE LABORATORIO y el navegador avisara, porque no lo
# respalda nadie conocido. En una maquina de verdad se pide a una autoridad; el
# aviso no es un fallo del montaje, es la parte que acredita QUIEN ERES
# haciendo su trabajo.
prepara_el_certificado() {
	local clave="/etc/ssl/private/intranet.key"
	local certificado="/etc/ssl/certs/intranet.crt"

	if [[ -f "$clave" && -f "$certificado" ]]; then
		informa "el certificado de laboratorio ya existe"
	else
		informa "generando certificado de laboratorio..."
		openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
			-keyout "$clave" -out "$certificado" \
			-subj "/CN=intranet.test" >/dev/null 2>&1 \
			|| aborta "no he podido generar el certificado"
		informa "certificado generado"
	fi

	chown root:root "$clave"
	chmod 600 "$clave"

	# SE COMPRUEBA, NO SE SUPONE. Es la medida mas seria del bloque y la unica
	# que, si falla, no da ningun sintoma.
	local permisos
	permisos="$(stat -c '%a' "$clave")"
	if [[ "$permisos" != "600" ]]; then
		aborta "la clave privada tiene permisos $permisos y deberia tener 600"
	fi
	informa "clave privada con permisos correctos: solo el administrador"
}

# Prepara el fichero de claves de la zona privada.
#
# LO CREA VACIO, Y ESO ES LO IMPORTANTE.
#
# VA FUERA DE LO QUE EL SERVIDOR PUBLICA: dentro de la carpeta de un sitio se
# podria pedir por su direccion, y lo publicado seria la lista de usuarios con
# sus contrasenas cifradas.
#
# Y LOS PERMISOS SE COMPRUEBAN DESPUES DE PONERLOS, que es la costumbre del
# proyecto: lo que no se comprueba no esta hecho.
prepara_las_claves() {
	local fichero="$CARPETA_DE_CONFIGURACION/claves-intranet"
	local grupo permisos
	grupo="$(usuario_del_servidor)"

	if [[ -f "$fichero" ]]; then
		informa "el fichero de claves ya existe: $fichero"
	else
		: > "$fichero"
		informa "creado vacio: $fichero"
		informa "anade a quien tenga que entrar:  htpasswd $fichero <usuario>"
		if ! command -v htpasswd >/dev/null 2>&1; then
			if [[ "$FAMILIA" == "debian" ]]; then
				informa "AVISO: no tienes htpasswd; esta en el paquete apache2-utils"
			else
				informa "AVISO: no tienes htpasswd; esta en el paquete httpd-tools"
			fi
		fi
	fi

	# LO LEE EL SERVIDOR Y NADIE MAS: dueno el administrador, grupo el del
	# servidor, y nada para el resto del mundo.
	chown "root:$grupo" "$fichero" 2>/dev/null || chown root:root "$fichero"
	chmod 640 "$fichero"

	permisos="$(stat -c '%a' "$fichero")"
	if [[ "$permisos" != "640" ]]; then
		aborta "el fichero de claves tiene permisos $permisos y deberia tener 640"
	fi
	informa "fichero de claves con permisos correctos: lo lee el servidor y nadie mas"
}
