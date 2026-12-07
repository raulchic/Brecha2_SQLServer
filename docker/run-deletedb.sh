#!/bin/bash
set -euo pipefail

export SQLCMDPASSWORD="${MSSQL_SA_PASSWORD:?Set MSSQL_SA_PASSWORD}"

SQLCMD=(/opt/mssql-tools/bin/sqlcmd -S sqlserver -U sa -C -b)
DATABASE="master"

for attempt in $(seq 1 30); do
    if "${SQLCMD[@]}" -d "${DATABASE}" -Q "SELECT 1" >/dev/null 2>&1; then
        break
    fi
    if [ "${attempt}" -eq 30 ]; then
        echo "SQL Server did not accept connections after 60 seconds." >&2
        exit 1
    fi
    sleep 2
done

echo "Borrando base de datos SQLServerBrecha2Lab"
"${SQLCMD[@]}" -d "${DATABASE}" -i /scripts/delete_database.sql
