# SQLServerBrecha2

Laboratorio de SQL avanzado para Microsoft SQL Server. El ejemplo usa un proceso de pedidos e inventario para practicar integridad, rendimiento, transacciones y manejo de errores. Es un esquema didáctico; adapta entidades, reglas y datos al proceso real antes de usarlo en un entorno productivo.

## Requisitos

- SQL Server 2016 SP1 o superior (`CREATE OR ALTER PROCEDURE`).
- SQL Server Management Studio (SSMS) o `sqlcmd`.
- Una base de datos de laboratorio ya creada.

## Ejecución

Selecciona la base de datos de laboratorio en SSMS y ejecuta los archivos en orden. Los scripts usan `GO`, un separador de lotes reconocido por SSMS y `sqlcmd`.

Desde PowerShell, situado en la carpeta que contiene `SQLServerBrecha2`:

```powershell
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\01_schema.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\02_seed.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\02_demo_data.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\02_showcase_data.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\03_queries.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\04_procedures.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\05_transaction_tests.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\08_showcase_queries.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\07_demo_cases.sql
```

Reemplaza `localhost` y el nombre de la base por los valores de tu ambiente. `-E` usa autenticación integrada de Windows; usa el mecanismo de autenticación autorizado por tu DBA. `-b` devuelve un código de error si `sqlcmd` encuentra un error.

## Laboratorio con Docker

Requiere Docker Desktop con Docker Compose v2. Esta configuración levanta SQL Server 2022 Developer, accesible solo desde el equipo local en `localhost,1433`. La base de datos y los datos persisten en un volumen Docker.

Desde esta carpeta, en PowerShell:

```powershell
Copy-Item .env.example .env
# Edita .env y reemplaza MSSQL_SA_PASSWORD con una contraseña fuerte y única.
docker compose up -d sqlserver
docker compose run --rm tests
docker compose run --rm cleardb
```

El ejecutor crea `SQLServerBrecha2Lab` si no existe, aplica los scripts en orden, valida T01 y T02 antes de cargar los datos y luego ejecuta T03–T08 y D01–D04. `02_demo_data.sql` agrega 500 clientes, 200 productos, 5000 pedidos y 15000 detalles para consultas y rendimiento. `02_showcase_data.sql` agrega cinco clientes, seis productos y tres pedidos con totales conocidos; ambos scripts se pueden volver a ejecutar sin duplicar esos registros. `08_showcase_queries.sql` muestra resultados cortos y `07_demo_cases.sql` imprime una tabla con resultado esperado y real. T09 (plan de rendimiento con volumen representativo) sigue requiriendo revisión manual del DBA. Un error de SQL hace que la corrida termine con código distinto de cero. Para revisar el estado del servidor usa `docker compose ps`; para detenerlo, `docker compose down`. Los datos permanecen en el volumen al detener los contenedores. Para borrar también la base de datos del laboratorio, usa `docker compose down -v` (elimina permanentemente el volumen).

La conexión desde SSMS puede usar servidor `localhost,1433`, autenticación de SQL Server y el usuario `sa`; la contraseña es la configurada en `.env`. No reutilices esta contraseña ni expongas el puerto fuera de la máquina local.

## Contenido

1. `01_schema.sql`: esquema, tablas, claves, constraints e índices.
2. `02_seed.sql`: cliente y productos de ejemplo.
3. `02_demo_data.sql`: carga idempotente para consultas y pruebas con volumen de ejemplo.
4. `02_showcase_data.sql`: clientes, catalogo y pedidos pequeños con importes conocidos para presentar.
5. `03_queries.sql`: ejemplos de `JOIN`, subconsulta, CTE y medición con `STATISTICS IO/TIME`.
6. `04_procedures.sql`: procedimiento transaccional para registrar un pedido.
7. `05_transaction_tests.sql`: validación de pedido confirmado, error controlado, `COMMIT` y `ROLLBACK`.
8. `07_demo_cases.sql`: cuatro casos visibles: pedido correcto, stock insuficiente, cliente inexistente y cantidad cero.
9. `08_showcase_queries.sql`: consultas breves de pedidos, gasto confirmado, detalle y catalogo demo.
10. `06_proceso_pruebas.md`: proceso paso a paso, resultados esperados y registro para DBA.
11. `docker-compose.yml` y `docker/`: SQL Server de laboratorio y ejecución automatizada de pruebas y casos demo.

El procedimiento bloquea la fila del producto mientras verifica y descuenta existencias. Si falla, revierte su transacción, registra número/estado/mensaje de error en `ControlledError` y devuelve el resultado mediante parámetros `OUTPUT`. Invócalo sin una transacción externa: el procedimiento administra y confirma/revierte su propia transacción.

## Revisión quincenal con DBA

En cada revisión, validar y documentar:

- Correspondencia del modelo, reglas de negocio y nomenclatura con el proceso real.
- Integridad referencial y cobertura de constraints para entradas inválidas.
- Planes de ejecución y utilidad de los índices con volúmenes representativos.
- Bloqueos, concurrencia, límites de la transacción y resultados de `COMMIT`/`ROLLBACK`.
- Errores esperados en `ControlledError`; confirmar que no se guarden datos sensibles en el mensaje.
- Estándares SQL, permisos mínimos, respaldo y procedimiento de despliegue.

Registrar fecha, DBA/revisores, casos ejecutados, resultados, errores observados y acciones pendientes en el sistema de seguimiento del equipo.

## Adaptación al proceso real

Antes de usar estos ejemplos con datos reales, sustituye el dominio de pedidos por las entidades y reglas aprobadas por el DBA. Revisa tipos, unicidad, retención de errores, permisos, estrategia de migraciones e índices con datos y planes representativos. No ejecutes pruebas de laboratorio en producción.
