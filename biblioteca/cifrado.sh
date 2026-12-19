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
#
# ANTES BASTABA CON QUE EXISTIERA para darlo por bueno, y pasado un año el guion
# seguia diciendo «ya existe» de un certificado caducado. Ahora se mira su
# fecha: se genera otro si falta, si ha caducado o si caduca en menos de
# MARGEN_DEL_CERTIFICADO dias, y no se toca si vale. Regenerarlo en cada pasada
# seria peor: cambiaria el certificado cada vez que alguien pasara el guion.
prepara_el_certificado() {
	local clave="/etc/ssl/private/intranet.key"
	local certificado="/etc/ssl/certs/intranet.crt"
	local estado="falta"

	[[ -f "$clave" ]] && estado="$(estado_del_certificado "$certificado")"

	case "$estado" in
		vale)
			informa "el certificado de laboratorio ya existe y vale mas de $MARGEN_DEL_CERTIFICADO dias"
			;;
		ilegible)
			# TRES RESPUESTAS: no poder leerlo no es saber que caduca. No se
			# pisa un fichero que no se entiende; se avisa.
			advierte "no puedo leer la fecha de $certificado: no lo toco" \
				"miralo con: openssl x509 -noout -enddate -in $certificado"
			;;
		caduca)
			informa "el certificado ha caducado o caduca en menos de $MARGEN_DEL_CERTIFICADO dias"
			genera_el_certificado "$clave" "$certificado"
			;;
		*)
			genera_el_certificado "$clave" "$certificado"
			;;
	esac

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

# Dias de validez del certificado de laboratorio, y con cuantos de antelacion
# se renueva. El margen evita que caduque entre dos pasadas del guion.
readonly DIAS_DEL_CERTIFICADO=365
readonly MARGEN_DEL_CERTIFICADO=30

# Dice en que estado esta un certificado.
#
# $1 — la ruta del certificado.
# Devuelve:
#   Escribe por la salida normal «falta», «ilegible», «caduca» (ha caducado o
#   caduca dentro del margen) o «vale».
estado_del_certificado() {
	local certificado="$1"

	if [[ ! -f "$certificado" ]]; then
		echo "falta"
	# SE LEE ANTES DE PREGUNTAR LA FECHA porque la orden que la pregunta
	# devuelve lo mismo si caduca que si no ha podido leer el fichero.
	elif ! openssl x509 -noout -in "$certificado" >/dev/null 2>&1; then
		echo "ilegible"
	elif openssl x509 -noout -checkend $((MARGEN_DEL_CERTIFICADO * 86400)) \
			-in "$certificado" >/dev/null 2>&1; then
		echo "vale"
	else
		echo "caduca"
	fi
}

# Genera el certificado de laboratorio y su clave.
#
# $1 — la ruta de la clave privada.
# $2 — la ruta del certificado.
genera_el_certificado() {
	local clave="$1" certificado="$2"

	informa "generando certificado de laboratorio..."
	openssl req -x509 -nodes -days "$DIAS_DEL_CERTIFICADO" -newkey rsa:2048 \
		-keyout "$clave" -out "$certificado" \
		-subj "/CN=intranet.test" >/dev/null 2>&1 \
		|| aborta "no he podido generar el certificado"
	informa "certificado generado, valido $DIAS_DEL_CERTIFICADO dias"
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
#
# HAY UN FICHERO EN CADA NODO, y es el precio de no versionarlo: detras del
# reparto, los dos sirven la zona privada, y un usuario dado de alta solo en
# uno no entra cuando el reparto lo manda al otro. El guion no puede llevarlo
# de un nodo a otro sin pedir una contrasena por la conexion, asi que lo
# recuerda en cada pasada con el numero de usuarios, que es lo que se puede
# comparar a simple vista entre los dos.
prepara_las_claves() {
	local fichero="$FICHERO_DE_CLAVES"
	local grupo permisos
	grupo="$(usuario_del_servidor)"

	if [[ -f "$fichero" ]]; then
		informa "el fichero de claves ya existe: $fichero"
	else
		: > "$fichero"
		informa "creado vacio: $fichero"
		if ! command -v htpasswd >/dev/null 2>&1; then
			if [[ "$FAMILIA" == "debian" ]]; then
				advierte "no tienes htpasswd; esta en el paquete apache2-utils"
			else
				advierte "no tienes htpasswd; esta en el paquete httpd-tools"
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

	revisa_las_claves "$fichero"
}

# Cuenta los usuarios del fichero de claves y mira con que estan cifrados.
#
# POR QUE SE MIRA EL CIFRADO: htpasswd, sin opciones, usa una variante de MD5,
# que es su valor por omision desde la version 2.2.18. Con -B usa bcrypt, que
# es lo que el manual de Apache da por seguro. Las instrucciones del proyecto
# decian la orden sin -B, asi que puede haber usuarios dados de alta con MD5,
# y eso no lo arregla cambiar la instruccion: hay que volver a darlos de alta.
#
# SOLO SE LEE EL PRINCIPIO DE CADA LINEA, que es lo que dice el metodo. El
# resto no se escribe en ningun sitio.
#
# $1 — el fichero de claves.
revisa_las_claves() {
	local fichero="$1"
	local usuarios con_md5

	usuarios="$(grep -c ':' "$fichero" || true)"
	con_md5="$(grep -c ':\$apr1\$' "$fichero" || true)"

	if (( usuarios == 0 )); then
		informa "la zona privada no deja entrar a nadie todavia; para dar de alta:"
		informa "    sudo htpasswd -B $fichero <usuario>     EN LOS DOS NODOS"
	else
		informa "usuarios en la zona privada: $usuarios; tienen que ser los mismos en los dos nodos"
	fi

	if (( con_md5 > 0 )); then
		advierte "$con_md5 usuarios de la zona privada estan cifrados con MD5" \
			"vuelve a darlos de alta con: sudo htpasswd -B $fichero <usuario>"
	fi
}
