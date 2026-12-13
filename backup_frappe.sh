#!/bin/bash

# ===== CONFIG =====
SITE="gutmer.gutitravel.com.do"
CONTAINER="frappe-backend-1"
REMOTE="gutmer-backup:frappe-backups/$SITE"
LOCAL_DIR="$HOME/backups"
LOG_FILE="$HOME/backup_frappe.log"
DATE=$(date '+%Y-%m-%d %H:%M:%S')

echo "==============================" >> $LOG_FILE
echo "Inicio backup: $DATE" >> $LOG_FILE

# ===== 1. CREAR BACKUP EN DOCKER =====
echo "Creando backup..." >> $LOG_FILE

if docker exec $CONTAINER bench --site $SITE backup --with-files >> $LOG_FILE 2>&1; then
    echo "✅ Backup creado correctamente" >> $LOG_FILE
else
    echo "❌ Error creando backup" >> $LOG_FILE
    exit 1
fi

# ===== 2. LIMPIAR BACKUPS LOCALES =====
echo "Limpiando backups locales..." >> $LOG_FILE
rm -rf $LOCAL_DIR

# ===== 3. COPIAR BACKUPS DESDE DOCKER =====
echo "Copiando backups desde contenedor..." >> $LOG_FILE

if docker cp $CONTAINER:/home/frappe/frappe-bench/sites/$SITE/private/backups $LOCAL_DIR >> $LOG_FILE 2>&1; then
    echo "✅ Backups copiados" >> $LOG_FILE
else
    echo "❌ Error copiando backups" >> $LOG_FILE
    exit 1
fi

# ===== 4. SUBIR A GOOGLE DRIVE =====
echo "Subiendo a Google Drive..." >> $LOG_FILE

if rclone sync $LOCAL_DIR $REMOTE --progress >> $LOG_FILE 2>&1; then
    echo "✅ Subida completada" >> $LOG_FILE
else
    echo "❌ Error subiendo a Drive" >> $LOG_FILE
    exit 1
fi

# ===== 5. LIMPIAR BACKUPS VIEJOS =====
echo "Limpiando archivos >7 días..." >> $LOG_FILE
find $LOCAL_DIR -type f -mtime +7 -delete
docker exec $CONTAINER sh -c "find /home/frappe/frappe-bench/sites/$SITE/private/backups -type f -mtime +7 -delete"

#docker exec $CONTAINER sh -c 'find "$LOCAL_DIR" -type f -mtime +7 -delete'

echo "✅ Backup finalizado correctamente: $(date '+%Y-%m-%d %H:%M:%S')" >> $LOG_FILE
echo "==============================" >> $LOG_FILE

rclone delete --min-age 7d $REMOTE

if [ $? -eq 0 ]; then
    echo "✅ Todo OK" >> $LOG_FILE
else
    echo "❌ Error general en el proceso" >> $LOG_FILE
fi

rclone ls $REMOTE >> $LOG_FILE
