#!/bin/bash
# R09F02 - Copia diferencial de los datos de srv-servicios a srv-backup (rsync por SSH)
# Se ejecuta como root en srv-servicios (sudo o cron de root).
# - actual  : copia exacta de los datos en la última ejecución
# - cambios : versiones anteriores de lo modificado o borrado, en una carpeta por fecha
# - Retención: las versiones anteriores con más de RETENCION días se borran

ORIGENES="/srv/samba /srv/nextcloud/html"   # datos de Samba y de Nextcloud (la BD va aparte)
SERVIDOR="admin1@10.10.99.20"               # srv-backup
DESTINO="/srv/copias/datos"
RETENCION=7
FECHA=$(date +%Y-%m-%d_%H%M)
LOG="/var/log/copias.log"

echo "$(date "+%F %T") INICIO copia de datos ($ORIGENES)" >> "$LOG"

# Nextcloud en modo mantenimiento durante la copia para que los datos sean coherentes
docker exec -u www-data nc-app php /var/www/html/occ maintenance:mode --on >> "$LOG" 2>&1

# --fake-super: srv-backup guarda propietarios y permisos originales aunque reciba como admin1
rsync -aR --delete --backup --backup-dir="../cambios/$FECHA" \
      --rsync-path="rsync --fake-super" \
      $ORIGENES "$SERVIDOR:$DESTINO/actual/" >> "$LOG" 2>&1
RESULTADO=$?

docker exec -u www-data nc-app php /var/www/html/occ maintenance:mode --off >> "$LOG" 2>&1

# Retención en srv-backup
ssh "$SERVIDOR" "mkdir -p $DESTINO/cambios && find $DESTINO/cambios -mindepth 1 -maxdepth 1 -type d -mtime +$RETENCION -exec rm -rf {} +" >> "$LOG" 2>&1

if [ $RESULTADO -eq 0 ]; then
    echo "$(date "+%F %T") OK copia de datos terminada" >> "$LOG"
else
    echo "$(date "+%F %T") ERROR en la copia de datos (codigo $RESULTADO)" >> "$LOG"
fi

# Copia del registro en srv-backup
rsync -a "$LOG" "$SERVIDOR:/srv/copias/logs/srv-servicios-copias.log"
exit $RESULTADO
