#!/usr/bin/env bash
set -euo pipefail

BACKEND="frappe-test-backend-1"
SITE="ecf.gutitravel.com.do"
LOG="$HOME/frappe_docker/frappe-db-monitor.log"
LOCK="/tmp/frappe-db-monitor-test.lock"

exec 9>"$LOCK"
flock -n 9 || exit 0

verificar() {
docker exec -i "$BACKEND" bash -c \
'cd /home/frappe/frappe-bench && ./env/bin/python -' <<'PY'
import frappe
import pymysql
import sys

try:
    frappe.init(
        site="ecf.gutitravel.com.do",
        sites_path="/home/frappe/frappe-bench/sites"
    )

    config = frappe.conf

    conexion = pymysql.connect(
        host=config.get("db_host") or "db",
        port=int(config.get("db_port") or 3306),
        user=config.db_name,
        password=config.db_password,
        database=config.db_name,
        connect_timeout=5,
        read_timeout=5,
        write_timeout=5
    )

    conexion.close()
    sys.exit(0)

except pymysql.err.OperationalError as error:
    if error.args[0] == 1045:
        sys.exit(10)
    sys.exit(20)

except Exception:
    sys.exit(30)
PY
}

registrar() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') | $SITE | $1" >> "$LOG"
}

if verificar; then
    registrar "AUTENTICACION CORRECTA"
    echo "OK: Credenciales correctas"
    exit 0
else
    RESULTADO=$?
fi

if [ "$RESULTADO" -ne 10 ]; then
    registrar "ERROR NO RELACIONADO CON PASSWORD: $RESULTADO"
    echo "Error de conexión o configuración. No se ejecuta recuperación."
    exit 0
fi

registrar "ERROR 1045 DETECTADO"
echo "Posible problema de autenticación. Repitiendo en 10 segundos..."

sleep 10

if verificar; then
    registrar "CONEXION RESTABLECIDA"
    echo "Conexión restablecida."
    exit 0
else
    RESULTADO=$?
fi

if [ "$RESULTADO" -eq 10 ]; then
    registrar "ERROR 1045 CONFIRMADO - RECUPERACION PENDIENTE"
    echo "ALERTA: Error 1045 confirmado."
    echo "El monitor todavía no ejecuta reparaciones."
else
    registrar "SEGUNDA COMPROBACION: ERROR $RESULTADO"
    echo "La segunda comprobación no confirmó el error 1045."
fi
