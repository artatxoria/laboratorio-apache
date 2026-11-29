#!/bin/bash
#
# servicio.sh — Apache como pieza del sistema: instalado, habilitado, en pie y
# contestando.
#
# RESPONSABILIDAD: el estado que NO vive en ningun fichero de configuracion.
# Que un paquete este instalado y que un servicio este habilitado son efectos
# de ordenes que alguien ejecuto una vez. Guardando solo la configuracion, al
# volver al punto de retorno falta la mitad del estado; guardando ademas este
# modulo, no falta nada.
#
# TODAS SUS FUNCIONES COMPRUEBAN LO QUE HACEN. Un guion que hace cosas y no
# verifica ninguna miente la primera vez que algo no sale.

[[ -n "${BIBLIOTECA_SERVICIO:-}" ]] && return 0
readonly BIBLIOTECA_SERVICIO="cargado"

# Dice si un paquete esta instalado en esta maquina.
#
# ES UNA PREGUNTA POR FAMILIA Y ESTA EN SU PROPIA FUNCION, porque la orden que
# la contesta no existe en la otra familia. Asi quien la llama pregunta lo que
# quiere saber y no se entera de en cual esta.
#
# EN LA FAMILIA DEBIAN NO BASTA CON QUE EL GESTOR CONOZCA EL PAQUETE. Un
# paquete desinstalado dejando atras sus ficheros de configuracion conserva su
# ficha, y preguntar por ella termina bien: mirando solo el codigo de salida,
# el guion anunciaria «ya instalado» de un Apache que no esta en la maquina.
# Lo que decide es el estado que trae la ficha, no que la ficha exista.
#
# SIN TUBERIA HACIA grep, y no es capricho: con «set -o pipefail» puesto —que
# lo esta—, grep cierra la tuberia en cuanto encuentra, el gestor muere de un
# SIGPIPE y la tuberia entera termina mal justo en el caso en que la respuesta
# era que si.
#
# $1 — el nombre del paquete.
#
# Devuelve:
#   0 si el paquete esta instalado; distinto de 0 si no lo esta o no se sabe.
paquete_instalado() {
	local estado

	if [[ "$FAMILIA" == "debian" ]]; then
		estado="$(dpkg-query --showformat='${Status}' --show "$1" 2>/dev/null || true)"
		[[ "$estado" == "install ok installed" ]]
	else
		rpm --query "$1" >/dev/null 2>&1
	fi
}

# Dice que version del paquete hay instalada en esta maquina.
#
# LAS DOS FAMILIAS NUMERAN DISTINTO y aqui no se intenta igualarlas: cada una
# devuelve lo que ella considera la version, que es lo que hay que comparar con
# lo anotado de esa misma maquina.
#
# $1 — el nombre del paquete.
#
# Devuelve:
#   Escribe la version por la salida normal, o «desconocida» si no la averigua.
version_del_paquete() {
	local version=""

	if [[ "$FAMILIA" == "debian" ]]; then
		version="$(dpkg-query --showformat='${Version}' --show "$1" 2>/dev/null || true)"
	else
		version="$(rpm --query --queryformat='%{VERSION}-%{RELEASE}' "$1" 2>/dev/null || true)"
	fi

	printf '%s' "${version:-desconocida}"
}

# Instala Apache por paquete si no esta ya instalado.
#
# NO SE FIJA LA VERSION. Se instala la que traiga la distribucion, que es la
# que recibe sus correcciones de seguridad. El numero que quede se compara con
# el anotado en documentacion/observaciones/version-anotada.txt, que es un dato
# del entorno y no una decision.
#
# CADA FAMILIA INSTALA CON SU ORDEN, y esta funcion arrastraba el fallo de no
# saberlo: preguntaba e instalaba con las ordenes de la familia Debian sin
# mirar en cual estaba. El modulo del entorno resolvia las rutas de las dos
# familias y los demas modulos ramificaban, asi que en una maquina de la
# familia Red Hat el proyecto averiguaba bien donde esta todo y luego se
# estrellaba en el primer paso que hace algo, por una orden que alli no existe.
#
# Y SE COMPRUEBA QUE HA QUEDADO INSTALADO, que es lo que pide la cabecera de
# este modulo para todas sus funciones. Que el gestor falle ya para el guion
# por su cuenta; lo que esta comprobacion cubre es el otro caso, el de un
# gestor que termina bien sin haber instalado el paquete.
instala_apache() {
	if paquete_instalado "$PAQUETE_DE_APACHE"; then
		informa "ya instalado: $PAQUETE_DE_APACHE"
	else
		informa "instalando $PAQUETE_DE_APACHE con $GESTOR_DE_PAQUETES..."

		if [[ "$FAMILIA" == "debian" ]]; then
			# EN ESTA FAMILIA HAY QUE REFRESCAR LA LISTA ANTES. La de una maquina
			# recien instalada esta vieja, y entonces la instalacion falla pidiendo
			# una version que ya no esta en el espejo.
			apt-get update -qq
			DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$PAQUETE_DE_APACHE"
		else
			# En esta familia no hay lista local que refrescar: el gestor consulta
			# los repositorios en la misma orden.
			"$GESTOR_DE_PAQUETES" install -y -q "$PAQUETE_DE_APACHE"
		fi

		if ! paquete_instalado "$PAQUETE_DE_APACHE"; then
			aborta "$GESTOR_DE_PAQUETES termino sin error y $PAQUETE_DE_APACHE no esta instalado: mira su salida, mas arriba"
		fi
		informa "instalado:   $PAQUETE_DE_APACHE"
	fi

	informa "version en este nodo: $(version_del_paquete "$PAQUETE_DE_APACHE")"
	informa "la anotada esta en documentacion/observaciones/version-anotada.txt; compara las dos"
}

# Deja el servicio habilitado, para que el servidor vuelva solo tras un corte.
#
# ARRANCAR AHORA Y ARRANCAR SIEMPRE SON DOS COSAS, y confundirlas es un fallo
# silencioso: la maquina pasa todas las pruebas el dia que se monta y aparece
# caida semanas despues, sin que nadie lo relacione.
#
# SE COMPRUEBA EN LUGAR DE SUPONERLO. Cuesta una pregunta y cubre exactamente
# ese fallo.
habilita_el_servicio() {
	systemctl enable --now "$SERVICIO_DE_APACHE" >/dev/null 2>&1

	local estado
	estado="$(systemctl is-enabled "$SERVICIO_DE_APACHE" 2>/dev/null || echo 'desconocido')"
	if [[ "$estado" == "enabled" ]]; then
		informa "servicio habilitado: volvera solo al encender"
	else
		aborta "el servicio no ha quedado habilitado (dice '$estado'): este nodo no volveria solo"
	fi
}

# Aplica un cambio de configuracion al servidor, comprobando antes.
#
# LA COMPROBACION NO ES UN PASO QUE SE PUEDA SALTAR: es parte de la funcion.
# Un apunte de ordenes te recuerda el orden correcto y confia en que lo sigas;
# una funcion hace imposible el orden incorrecto, que es de lo que se trata.
#
# SE RECARGA EN CALIENTE Y NO SE REINICIA. Los procesos que estan sirviendo
# terminan lo suyo y los nuevos nacen con la configuracion nueva, asi que nadie
# de fuera se entera.
#
# CUIDADO AL CAMBIAR EL MULTIPROCESO: los ajustes de numero de procesos e hilos
# NO los aplica una recarga en caliente. Para esos hace falta reiniciar, y
# quien no lo sepa medira dos veces el mismo servidor.
recarga_el_servidor() {
	informa "comprobando la configuracion..."
	if ! apachectl configtest; then
		aborta "la configuracion no pasa la comprobacion; no se ha tocado el servidor"
	fi
	apachectl graceful
	informa "configuracion aplicada en caliente"
}

# Comprueba que el servidor esta en pie y contesta, antes de anunciar que el
# nodo esta listo.
#
# PORQUE «SYNTAX OK» NO ES «ARRANCA», y lo descubrio esta misma configuracion:
# a la comprobacion de sintaxis le parecia bien y el servidor se negaba a
# arrancar por un modulo que faltaba. El guion decia «nodo preparado, con
# Apache instalado y respondiendo» sobre un nodo donde no respondia nadie. Un
# guion que anuncia lo que no ha comprobado miente exactamente el dia que algo
# va mal.
comprueba_que_responde() {
	local estado
	estado="$(systemctl is-active "$SERVICIO_DE_APACHE" 2>/dev/null || true)"

	if [[ "$estado" != "active" ]]; then
		aborta "el servicio $SERVICIO_DE_APACHE no esta activo: $estado. Mira el registro: journalctl -u $SERVICIO_DE_APACHE -n 20"
	fi
	informa "servicio activo: $SERVICIO_DE_APACHE"

	# SE PIDE POR EL PUERTO, SIN HERRAMIENTAS DE FUERA. /dev/tcp es del propio
	# interprete, asi que esto funciona en un nodo recien instalado donde no
	# haya ni curl ni wget.
	if (exec 3<>/dev/tcp/127.0.0.1/80) 2>/dev/null; then
		informa "puerto 80:  contesta"
	else
		aborta "el puerto 80 no contesta en este nodo, aunque el servicio este activo"
	fi
}
