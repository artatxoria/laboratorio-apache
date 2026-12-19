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
#
# Y RETIRA LO QUE EL PROYECTO YA NO TRAE: ver retira_lo_que_ya_no_esta.
#
# $1 — el nodo, para saber donde apuntar lo instalado y donde dejar lo retirado.
instala_la_configuracion() {
	local nodo="$1"
	local origen="$CARPETA_DE_CONFIGURACION_PROPIA"
	local lista="$RAIZ_DEL_LABORATORIO/$nodo/instalada-la-configuracion.txt"
	local fichero nombre

	[[ -d "$origen" ]] || aborta "no encuentro $origen"
	mkdir -p "$CARPETA_DE_DISPONIBLES"

	retira_lo_que_ya_no_esta "$lista" "$CARPETA_DE_DISPONIBLES" "$origen" \
		a2disconf "$RAIZ_DEL_LABORATORIO/$nodo/copias"
	escribe_las_rutas_de_esta_maquina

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
	apunta_lo_instalado "$lista" "$origen"
	return 0
}

# Nombre del fichero con las rutas de esta maquina. EMPIEZA POR «00-» para
# leerse antes que cualquier otro del proyecto: en la familia Red Hat la
# configuracion y los sitios comparten carpeta y se leen por orden alfabetico,
# y el guion «-» ordena antes que «0», asi que va incluso antes de 000-omision.
readonly FICHERO_DE_RUTAS="00-rutas-de-esta-maquina.conf"

# Escribe las rutas que cambian de una familia a otra, para que la
# configuracion del proyecto las use sin escribirlas.
#
# POR QUE HACE FALTA: los ficheros .conf del proyecto son los mismos en todas
# las maquinas, y dos rutas no lo son. La carpeta de los registros la daba la
# variable APACHE_LOG_DIR, que solo existe en la familia Debian; y el fichero
# de claves estaba escrito con su ruta de Debian. En la familia Red Hat la
# configuracion no habria pasado la comprobacion de sintaxis.
#
# SE GENERA EN LA MAQUINA Y NO ESTA EN EL PROYECTO, como el certificado: lo
# que contiene es una respuesta de esta maquina, no una decision del proyecto.
# Por eso tampoco entra en la lista de lo instalado.
#
# EN LA FAMILIA DEBIAN NO SE DEFINE APACHE_LOG_DIR: ya la da su envoltorio de
# arranque, y redefinirla aqui seria tapar la de la distribucion.
escribe_las_rutas_de_esta_maquina() {
	local destino="$CARPETA_DE_DISPONIBLES/$FICHERO_DE_RUTAS"

	{
		printf '# Generado por el guion del laboratorio en cada pasada. No se edita:
'
		printf '# lo que se cambie aqui se pierde en la siguiente.
'
		printf 'Define CLAVES_DE_LA_INTRANET %s
' "$FICHERO_DE_CLAVES"
		if [[ "$FAMILIA" != "debian" ]]; then
			printf 'Define APACHE_LOG_DIR %s
' "$CARPETA_DE_REGISTROS"
		fi
	} > "$destino"

	if [[ "$FAMILIA" == "debian" ]]; then
		a2enconf "${FICHERO_DE_RUTAS%.conf}" >/dev/null 2>&1 || true
	fi
	informa "rutas de esta maquina escritas en $FICHERO_DE_RUTAS"
}

# Apunta que ficheros ha puesto el proyecto en la maquina.
#
# ES LO QUE PERMITE RETIRARLOS DESPUES CON SEGURIDAD: en la carpeta de destino
# hay tambien ficheros de la distribucion y de quien administre la maquina, y
# sin esta lista no hay manera de saber cuales puso el proyecto.
#
# $1 — el fichero de la lista.
# $2 — la carpeta del proyecto de la que salen los ficheros.
apunta_lo_instalado() {
	local lista="$1" origen="$2"
	local fichero

	mkdir -p "$(dirname "$lista")"
	for fichero in "$origen"/*.conf; do
		basename "$fichero"
	done > "$lista"
}

# Retira de la maquina los ficheros que el proyecto puso y que ya no trae.
#
# POR QUE HACE FALTA: copiar lo que hay en el proyecto no mira lo que sobra en
# el destino. Un fichero que se quitaba del proyecto se quedaba en la maquina,
# y activo, pasada tras pasada, y el guion anunciaba el nodo preparado sobre una
# configuracion que el proyecto ya no decia.
#
# SOLO TOCA LO QUE LA LISTA DICE QUE PUSO EL PROYECTO. Lo demas de la carpeta
# es de la distribucion o de la persona, y no se toca: es la misma linea que
# no se cruza con el fichero de equivalencias.
#
# NO BORRA: desactiva y MUEVE el fichero a la carpeta de copias del nodo, con
# la fecha en el nombre. Devolverlo es una orden.
#
# LA PRIMERA PASADA CON ESTA FUNCION NO RETIRA NADA, porque todavia no hay
# lista con la que comparar. Lo dice, para que no parezca una comprobacion
# pasada.
#
# $1 — la lista de lo instalado en la pasada anterior.
# $2 — la carpeta de la maquina donde estan los ficheros.
# $3 — la carpeta del proyecto de la que salen.
# $4 — la orden que los desactiva en la familia Debian (a2disconf, a2dissite).
# $5 — la carpeta donde dejar lo retirado.
retira_lo_que_ya_no_esta() {
	local lista="$1" destino="$2" origen="$3" desactiva="$4" copias="$5"
	local nombre guardado

	if [[ ! -f "$lista" ]]; then
		informa "sin lista de lo instalado antes en $destino: nada con que comparar todavia"
		return 0
	fi

	while IFS= read -r nombre; do
		[[ -z "$nombre" ]] && continue
		[[ -f "$origen/$nombre" ]] && continue
		[[ -f "$destino/$nombre" ]] || continue

		# PRIMERO SE DESACTIVA, despues se mueve: al reves quedaria en la
		# carpeta de activos un enlace a un fichero que ya no esta.
		if [[ "$FAMILIA" == "debian" ]]; then
			"$desactiva" "${nombre%.conf}" >/dev/null 2>&1 || true
		fi
		mkdir -p "$copias"
		guardado="$copias/$nombre.retirado-$(date +%Y%m%d-%H%M%S)"
		mv "$destino/$nombre" "$guardado" \
			|| aborta "no he podido retirar $destino/$nombre"
		informa "retirado, porque el proyecto ya no lo trae: $nombre"
		informa "    queda en $guardado"
	done < "$lista"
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
		advierte "no existe el usuario '$usuario': no puedo comprobar los permisos"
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
		advierte "no he podido comprobar del todo los permisos de $CARPETA_DE_CONFIGURACION" \
			"la busqueda como '$usuario' termino con estado $estado" \
			"no des esta comprobacion por pasada: repitela a mano"
		return 0
	fi

	informa "permisos correctos: $usuario no puede escribir en $CARPETA_DE_CONFIGURACION"
}
