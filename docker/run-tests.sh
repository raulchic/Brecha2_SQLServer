#!/bin/bash
set -euo pipefail

export SQLCMDPASSWORD="${MSSQL_SA_PASSWORD:?Set MSSQL_SA_PASSWORD}"

SQLCMD=(/opt/mssql-tools/bin/sqlcmd -S sqlserver -U sa -C -b)
DATABASE="SQLServerBrecha2Lab"

for attempt in $(seq 1 30); do
    if "${SQLCMD[@]}" -d master -Q "SELECT 1" >/dev/null 2>&1; then
        break
    fi
    if [ "${attempt}" -eq 30 ]; then
        echo "SQL Server did not accept connections after 60 seconds." >&2
        exit 1
    fi
    sleep 2
done

<<'EOF'
EOF
echo "Creacion de la base de datos si no existe..."
"${SQLCMD[@]}" -d master -Q \
    "IF DB_ID(N'${DATABASE}') IS NULL CREATE DATABASE [${DATABASE}];"

for script in 01_schema.sql 02_seed.sql; do
    echo "Running ${script}..."
    "${SQLCMD[@]}" -d "${DATABASE}" -i "/scripts/${script}"
done



echo "Pruebas T01 and T02 con datos iniciales"
"${SQLCMD[@]}" -d "${DATABASE}" -i /scripts/docker/test-baseline.sql



echo "Cargando datos de ejemplo..."
"${SQLCMD[@]}" -d "${DATABASE}" -i /scripts/02_demo_data.sql


echo "Agregar datos especificos para la demostración de la brecha"
"${SQLCMD[@]}" -d "${DATABASE}" -i /scripts/02_showcase_data.sql

    
for script in 03_queries.sql 04_procedures.sql; do
    echo "Running ${script}..."
    "${SQLCMD[@]}" -d "${DATABASE}" -i "/scripts/${script}"
done



echo "Running showcase queries..."
"${SQLCMD[@]}" -d "${DATABASE}" -i /scripts/08_showcase_queries.sql


echo "Running T04 constraint test..."
"${SQLCMD[@]}" -d "${DATABASE}" -i /scripts/docker/test-constraint.sql

echo "Running T06-T08 transaction tests..."
"${SQLCMD[@]}" -d "${DATABASE}" -i /scripts/05_transaction_tests.sql

echo "Running D01-D04 showcase cases..."
"${SQLCMD[@]}" -d "${DATABASE}" -i /scripts/07_demo_cases.sql

echo "Todas las pruebas de SQLServerBrecha2 terminaron correctamente."
<<'EOF'
EOF