#!/bin/bash
# R09F01 - Volcado de la base de datos de Nextcloud y envío a srv-backup
# Se ejecuta como root en srv-servicios. La contraseña no se escribe en el script:
# se usan las variables MYSQL_* que ya tiene el contenedor nc-db.

CONTENEDOR="nc-db"
SERVIDOR="admin1@10.10.99.20"               # srv-backup
DIR_LOCAL="/var/backups/nextcloud"
RETENCION=7
FECHA=$(date +%Y-%m-%d_%H%M)
FICHERO="$DIR_LOCAL/nextcloud_$FECHA.sql"
LOG="/var/log/copias.log"

mkdir -p "$DIR_LOCAL"
echo "$(date "+%F %T") INICIO volcado de la base de datos de Nextcloud" >> "$LOG"

# --single-transaction: copia coherente sin detener Nextcloud
docker exec "$CONTENEDOR" sh -c \
  'mariadb-dump --single-transaction -u"$MYSQL_USER" -p"$MYSQL_PASSWORD" "$MYSQL_DATABASE"' \
  > "$FICHERO" 2>> "$LOG"

# Comprobar que el volcado no está vacío
if [ ! -s "$FICHERO" ]; then
    echo "$(date "+%F %T") ERROR el volcado esta vacio" >> "$LOG"
    exit 1
fi
chmod 600 "$FICHERO"

rsync -a "$FICHERO" "$SERVIDOR:/srv/copias/bd/" >> "$LOG" 2>&1

# Retención: volcados antiguos en local y en srv-backup
find "$DIR_LOCAL" -name "nextcloud_*.sql" -mtime +$RETENCION -delete
ssh "$SERVIDOR" "find /srv/copias/bd -name 'nextcloud_*.sql' -mtime +$RETENCION -delete" >> "$LOG" 2>&1

echo "$(date "+%F %T") OK volcado $(basename "$FICHERO") ($(du -h "$FICHERO" | cut -f1)) enviado a srv-backup" >> "$LOG"
rsync -a "$LOG" "$SERVIDOR:/srv/copias/logs/srv-servicios-copias.log"
