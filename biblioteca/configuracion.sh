#!/bin/bash
#
# configuracion.sh — llevar la configuracion propia a la maquina, y que mande
# ella.
#
# RESPONSABILIDAD: que lo que el servidor lee sea lo que el proyecto dice, y
# que quien atiende peticiones no pueda cambiarlo.
#
# NO SE ESCRIBE EN LOS FICHEROS DE LA DISTRIBUCION. Lo propio va en un fichero
# propio, en la carpeta de disponibles, y lo que lo trae es un enlace en la de
# activos. Asi el fichero principal queda exactamente como vino del paquete.

[[ -n "${BIBLIOTECA_CONFIGURACION:-}" ]] && return 0
readonly BIBLIOTECA_CONFIGURACION="cargado"

# Pone la configuracion propia del proyecto en la carpeta que la distribucion
# tiene para eso, y la activa con la orden de la distribucion.
#
# TODOS LOS FICHEROS .conf DEL PROYECTO, NO SOLO EL PRIMERO. Una funcion que
# instalase solo el primero dejaria los demas sin llegar nunca a la maquina
# mientras el guion anuncia un nodo preparado.
#
# ES IDEMPOTENTE: copiar encima y volver a activar no rompen nada, y a2enconf
# sobre algo ya activo no se queja.
instala_la_configuracion() {
	local origen="$CARPETA_DE_CONFIGURACION_PROPIA"
	local fichero nombre

	[[ -d "$origen" ]] || aborta "no encuentro $origen"
	mkdir -p "$CARPETA_DE_DISPONIBLES"

	for fichero in "$origen"/*.conf; do
		nombre="$(basename "$fichero")"
		cp "$fichero" "$CARPETA_DE_DISPONIBLES/$nombre"
		# EN LA FAMILIA DEBIAN SE ACTIVA CON SU ORDEN, que crea el enlace en la
		# carpeta de activos. En la familia Red Hat no hay que activar nada: lo
		# que esta en conf.d ya lo lee el servidor.
		if [[ "$FAMILIA" == "debian" ]]; then
			a2enconf "${nombre%.conf}" >/dev/null 2>&1 || true
		fi
		informa "configuracion instalada: $nombre"
	done

	[[ "$FAMILIA" == "debian" ]] && informa "configuraciones activadas con a2enconf"
	return 0
}

# Deja sin turno a la configuracion de seguridad de la distribucion.
#
# POR QUE HACE FALTA: conf-enabled SE LEE EN ORDEN ALFABETICO, asi que
# security.conf va DESPUES de intranet.conf y pisa lo que este escriba sobre lo
# mismo. MEDIDO: con security.conf activado, ServerTokens Prod escrito en la
# configuracion del proyecto NO CAMBIA LA CABECERA. Una medida de seguridad
# escrita en el sitio equivocado no es media medida: es ninguna.
#
# SE DESACTIVA, NO SE BORRA, y sus TRES decisiones —no solo las dos que
# queriamos cambiar— quedan reescritas en intranet.conf. La tercera,
# TraceEnable Off, es una proteccion que ya estaba puesta y que se perderia por
# descuido.
#
# ES IDEMPOTENTE: el segundo if mira SI EL ENLACE ESTA, no el codigo de salida
# de la orden.
retira_la_configuracion_de_seguridad() {
	if [[ "$FAMILIA" != "debian" ]]; then
		informa "en esta familia security.conf no existe: sus directivas van en httpd.conf"
		return 0
	fi

	if [[ ! -e "/etc/apache2/conf-enabled/security.conf" ]]; then
		informa "security.conf ya estaba desactivado"
		return 0
	fi

	a2disconf security >/dev/null 2>&1
	informa "security.conf desactivado: sus tres decisiones las escribe intranet.conf"
}

# Dice con que usuario corren los procesos que atienden peticiones.
#
# NO SE ESCRIBE A MANO, SE AVERIGUA: el nombre depende de la distribucion y de
# lo que haya en el envoltorio de arranque, y escribirlo aqui seria suponerlo.
# Si no se encuentra, se usa el habitual de cada familia como ultimo recurso.
#
# Devuelve:
#   Escribe el nombre del usuario por la salida normal.
usuario_del_servidor() {
	local usuario=""

	if [[ "$FAMILIA" == "debian" ]]; then
		usuario="$(awk -F= '/^export APACHE_RUN_USER/ {print $2}' \
			"$CARPETA_DE_CONFIGURACION/envvars" 2>/dev/null)"
		[[ -z "$usuario" ]] && usuario="www-data"
	else
		usuario="$(awk '$1 == "User" {print $2; exit}' \
			"$CARPETA_DE_CONFIGURACION/conf/httpd.conf" 2>/dev/null)"
		[[ -z "$usuario" ]] && usuario="apache"
	fi

	printf '%s' "$usuario"
}

# Comprueba que el usuario del servidor no pueda escribir en la configuracion.
#
# ES LA MEDIDA MAS IMPORTANTE DEL MODULO Y POR ESO SE COMPRUEBA EN LUGAR DE
# SUPONERSE. Si quien atiende peticiones puede escribir la configuracion, un
# fallo en cualquier cosa que corra como el servidor se convierte en control
# del servidor entero. Y ES LA UNICA QUE, CUANDO ESTA MAL, NO DA NINGUN
# SINTOMA: el servidor sirve igual.
#
# LA PREGUNTA SE LA HACE EL PROPIO USUARIO DEL SERVIDOR, que es quien tiene que
# contestarla: runuser ejecuta la busqueda con su identidad. El -print -quit la
# para en cuanto encuentra la primera cosa escribible, porque con una basta
# para que la respuesta sea que no.
comprueba_los_permisos_de_la_configuracion() {
	local usuario escribible estado

	usuario="$(usuario_del_servidor)"

	if ! id "$usuario" >/dev/null 2>&1; then
		informa "AVISO: no existe el usuario '$usuario': no puedo comprobar los permisos"
		return 0
	fi

	# LA BUSQUEDA SE LANZA DESDE LA RAIZ, y esa es la correccion de un falso
	# negativo que esta funcion arrastro: runuser NO cambia de directorio, asi
	# que find arrancaba en el directorio desde el que se habia llamado al
	# guion. Si el usuario del servidor no puede atravesar ese directorio —la
	# carpeta personal de quien administra, sin ir mas lejos— find abortaba
	# antes de mirar nada, el error se perdia, el resultado salia vacio y la
	# funcion anunciaba «permisos correctos» sin haber comprobado ninguno.
	escribible="$(cd / && runuser -u "$usuario" -- \
		find "$CARPETA_DE_CONFIGURACION" -writable -print -quit 2>/dev/null)" \
		&& estado=0 || estado=$?

	# UN HALLAZGO MANDA SOBRE TODO LO DEMAS: si ha encontrado algo escribible,
	# da igual con que estado terminase la busqueda. Lo encontrado es cierto.
	if [[ -n "$escribible" ]]; then
		aborta "el usuario $usuario puede escribir en $escribible: la configuracion esta a merced de lo que corra como el servidor"
	fi

	# TRES RESPUESTAS POSIBLES Y NO DOS, que es la otra mitad de la correccion:
	# «no puede escribir», «si puede» y «no he podido comprobarlo». Antes la
	# tercera se contaba como la primera, que es la peor manera de equivocarse
	# en una comprobacion de seguridad.
	if (( estado != 0 )); then
		informa "AVISO: no he podido comprobar del todo $CARPETA_DE_CONFIGURACION"
		informa "       la busqueda como '$usuario' termino con estado $estado"
		informa "       no des esta comprobacion por pasada: repitela a mano"
		return 0
	fi

	informa "permisos correctos: $usuario no puede escribir en $CARPETA_DE_CONFIGURACION"
}
