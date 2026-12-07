#!/bin/bash
# R09F04 - Restauración desde srv-backup. Se ejecuta como root en srv-servicios.
# Uso:
#   restore.sh archivo <ruta completa>   ej: restore.sh archivo /srv/samba/arte/boceto.txt
#   restore.sh bd <volcado.sql>          ej: restore.sh bd nextcloud_2026-11-30_1000.sql

SERVIDOR="admin1@10.10.99.20"               # srv-backup
LOG="/var/log/copias.log"
OCC="php /var/www/html/occ"

case "$1" in
  archivo)
    RUTA="$2"
    mkdir -p "$(dirname "$RUTA")"
    # --fake-super en srv-backup: se recuperan también propietario y permisos originales
    rsync -av --rsync-path="rsync --fake-super" \
          "$SERVIDOR:/srv/copias/datos/actual$RUTA" "$RUTA" || exit 1
    # Si es un archivo de Nextcloud, se actualiza su índice para que vuelva a aparecer
    case "$RUTA" in
      /srv/nextcloud/html/data/*) docker exec -u www-data nc-app $OCC files:scan --all >> "$LOG" 2>&1 ;;
    esac
    echo "$(date "+%F %T") RESTAURADO archivo $RUTA" >> "$LOG"
    ;;
  bd)
    VOLCADO="$2"
    rsync -av "$SERVIDOR:/srv/copias/bd/$VOLCADO" "/tmp/$VOLCADO" || exit 1
    docker exec -u www-data nc-app $OCC maintenance:mode --on >> "$LOG" 2>&1
    docker exec -i nc-db sh -c \
      'mariadb -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DATABASE"' < "/tmp/$VOLCADO"
    RESULTADO=$?
    docker exec -u www-data nc-app $OCC maintenance:mode --off >> "$LOG" 2>&1
    rm -f "/tmp/$VOLCADO"
    if [ $RESULTADO -eq 0 ]; then
        echo "$(date "+%F %T") RESTAURADA base de datos desde $VOLCADO" >> "$LOG"
    else
        echo "$(date "+%F %T") ERROR al restaurar la base de datos desde $VOLCADO" >> "$LOG"
        exit 1
    fi
    ;;
  *)
    echo "Uso: $0 archivo <ruta completa>  |  $0 bd <volcado.sql>"
    exit 1
    ;;
esac
