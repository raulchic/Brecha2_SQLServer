          ###    asdfjkljsdfd  sdfasdfasdfsadfsadfdfsadfsadsadfsadfsdfsadfrtg3fzrgvrfg
## 1. Objetivo

Comprobar que el esquema, constraints, índices, consultas, procedimiento y control transaccional funcionan en Microsoft SQL Server. Las pruebas usan datos de laboratorio; no conectes estos scripts a producción.

## 2. Preparación

1. Confirma SQL Server 2016 SP1 o superior y SSMS o `sqlcmd`.
2. Usa una base de datos de laboratorio vacía y desechable. `01_schema.sql` crea objetos faltantes; no migra ni corrige tablas existentes.
3. Si la base todavía no existe, créala previamente con el procedimiento aprobado por el DBA. Los archivos no crean bases de datos.
4. En SSMS, selecciona la base de datos correcta antes de ejecutar scripts. En PowerShell, ejecuta desde la carpeta que contiene `SQLServerBrecha2`.
5. Confirma conexión y versión:

   ```powershell
   sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -Q "SELECT @@VERSION;"
   ```

   Reemplaza el servidor/base por los del laboratorio. No incluyas contraseñas en archivos ni en el historial del terminal.

## 3. Instalación en orden

Ejecuta cada archivo por separado con SSMS o `sqlcmd`. `GO` separa lotes en SSMS/`sqlcmd`; no envíes los archivos directamente desde una aplicación que no interprete ese separador.

```powershell
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\01_schema.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\02_seed.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\02_demo_data.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\02_showcase_data.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\03_queries.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\04_procedures.sql
```

Después de cada comando, confirma que `sqlcmd` terminó sin errores antes de continuar. `02_demo_data.sql` agrega 500 clientes, 200 productos, 5000 pedidos y 15000 detalles para consultas con volumen; no altera los productos `LAB-001` y `LAB-002` y puede volver a ejecutarse sin duplicar la carga. `02_showcase_data.sql` agrega cinco clientes, seis productos y tres pedidos con totales conocidos para una presentacion corta; tambien es idempotente.

## 4. Casos de prueba

| ID | Prueba | Ejecución | Resultado esperado |
|---|---|---|---|
| T01 | Estructura | Consultar tablas, constraints e índices del esquema `sqlserverbrecha2`. | 5 tablas (`Customer`, `Product`, `CustomerOrder`, `OrderItem`, `ControlledError`), claves/checks e índices definidos en `01_schema.sql`. |
| T02 | Datos iniciales | Consultar `Customer` y `Product` después de ejecutar `02_seed.sql` y antes de `02_demo_data.sql`. | Cliente `laboratorio@example.test`; productos `LAB-001` con stock 20 y `LAB-002` con stock 0 en una base vacía. |
| T03 | Consultas | Ejecutar `03_queries.sql`. | `JOIN`, subconsulta y CTE terminan sin error; se obtienen métricas IO/tiempo. En SSMS activar Actual Execution Plan (Ctrl+M) antes de ejecutar. |
| T04 | Constraint | Intentar insertar un producto con stock negativo usando el bloque de abajo. | El bloque termina correctamente solo si SQL Server rechaza el dato con error 547. |
| T05 | Procedimiento | Ejecutar `04_procedures.sql`. | Se crea/reemplaza `sqlserverbrecha2.sp_CreateOrder`. |
| T06 | Éxito y COMMIT | Ejecutar `05_transaction_tests.sql`. | El pedido y descuento persisten después del `COMMIT` interno del procedimiento; el script los limpia al terminar esta prueba. |
| T07 | Error controlado | Incluida en `05_transaction_tests.sql`; intenta comprar `LAB-002` sin stock. | No se crea pedido ni cambia stock; el error se guarda en `ControlledError`. |
| T08 | ROLLBACK | Incluida en `05_transaction_tests.sql`; incrementa temporalmente el stock de `LAB-001` y ejecuta `ROLLBACK`. | Una comprobación confirma que se restauró el valor inicial. |
| T09 | Rendimiento | Revisar el plan real con el volumen de ejemplo y DBA. | Se documenta el plan y la decisión sobre índices. La carga de ejemplo sirve para observar resultados; para decisiones de producción se requiere volumen y distribución representativos. |
| D01 | Pedido correcto de demo | Ejecutar `07_demo_cases.sql`; usa un producto temporal y lo limpia al terminar. | `APROBADO`, total de `$50.00`, stock de 2 a 0 y pedido confirmado. |
| D02 | Stock agotado | Incluida en `07_demo_cases.sql`; solicita una unidad de `SHOW-002`. | `APROBADO`, error 51004, stock sigue en 0 y no se crea pedido. |
| D03 | Cliente inexistente | Incluida en `07_demo_cases.sql`; usa `no-existe@example.test`. | `APROBADO`, error 51002 y no se crea pedido. |
| D04 | Cantidad cero | Incluida en `07_demo_cases.sql`; solicita cero unidades. | `APROBADO`, error 51001 y no se crea pedido. |

### Presentacion corta

En SSMS ejecuta `08_showcase_queries.sql` para mostrar cuatro conjuntos pequeños:

- Tres pedidos historicos: Ana (`$65.00`, confirmado), Bruno (`$280.00`, confirmado) y Carla (`$75.00`, cancelado).
- Gasto confirmado por cliente: Bruno `$280.00`, Ana `$65.00` y Carla `$0.00` porque su pedido esta cancelado.
- Cinco lineas de detalle que explican los totales y un catalogo de seis productos; `SHOW-002` tiene stock cero.

Luego ejecuta `07_demo_cases.sql`. El resultado final es una tabla D01-D04 con escenario, resultado esperado, resultado real y `APROBADO`. El caso exitoso crea y elimina un pedido temporal para que se pueda repetir sin consumir datos del catalogo. Los tres rechazos esperados permanecen registrados en `ControlledError` como evidencia.

### Ejecución de T01

```sql
SELECT t.[name] AS [TableName]
FROM sys.tables AS t
INNER JOIN sys.schemas AS s ON s.[schema_id] = t.[schema_id]
WHERE s.[name] = N'sqlserverbrecha2'
ORDER BY t.[name];

SELECT
    OBJECT_NAME(i.[object_id]) AS [TableName],
    i.[name] AS [IndexName],
    i.[type_desc],
    i.[is_unique]
FROM sys.indexes AS i
WHERE i.[object_id] IN (
    SELECT t.[object_id]
    FROM sys.tables AS t
    INNER JOIN sys.schemas AS s ON s.[schema_id] = t.[schema_id]
    WHERE s.[name] = N'sqlserverbrecha2'
)
AND i.[index_id] > 0
ORDER BY [TableName], [IndexName];

SELECT
    OBJECT_NAME(c.[parent_object_id]) AS [TableName],
    c.[name] AS [ConstraintName],
    c.[type_desc]
FROM sys.objects AS c
INNER JOIN sys.schemas AS s ON s.[schema_id] = c.[schema_id]
WHERE s.[name] = N'sqlserverbrecha2'
  AND c.[type] IN ('PK', 'UQ', 'F', 'C')
ORDER BY [TableName], [ConstraintName];
```

### Ejecución de T04

```sql
BEGIN TRY
    INSERT INTO [sqlserverbrecha2].[Product]
        ([SKU], [ProductName], [UnitPrice], [StockQuantity])
    VALUES
        (N'INVALID-' + CONVERT(nvarchar(36), NEWID()),
         N'Dato de prueba inválido', 1.00, -1);

    THROW 51204, 'Falló T04: se permitió stock negativo', 1;
END TRY
BEGIN CATCH
    IF ERROR_NUMBER() = 547
        PRINT 'T04 OK: el constraint rechazó el stock negativo';
    ELSE
        THROW;
END CATCH;
```

### Ejecución de T06–T08 y demo

```powershell
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\05_transaction_tests.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\08_showcase_queries.sql
sqlcmd -S localhost -d SQLServerBrecha2Lab -E -b -i .\SQLServerBrecha2\07_demo_cases.sql
```

Si T06–T08 fallan, el script lanza un error `511xx`; D01–D04 usan errores de validación `513xx`. `sqlcmd -b` permite detectar un fallo en automatización. T07 agrega un registro a `ControlledError` por ejecución, y D02–D04 agregan uno cada uno; consérvalos como evidencia.

Consulta los errores recientes:

```sql
SELECT TOP (100)
    [ErrorId], [ProcedureName], [ErrorNumber], [ErrorState],
    [ErrorMessage], [OccurredAt]
FROM [sqlserverbrecha2].[ControlledError]
ORDER BY [OccurredAt] DESC;
```

## 5. Criterios de aprobación

- T01–T08 y D01–D04 pasan sin excepciones inesperadas; T09 queda documentada con la revisión del DBA.
- T07 produce un error controlado, sin pedido y sin modificación del stock.
- T08 restaura exactamente el stock capturado antes de la prueba.
- Los errores quedan consultables y no contienen datos personales o secretos.
- El DBA revisa el plan y la justificación de índices con volumen representativo; no se aprueba un índice solo porque exista.

Si un caso falla, detén la ejecución, conserva el número/estado/mensaje de error y el caso afectado, registra el estado de la base y analiza la causa antes de volver a ejecutar. No ocultes el error con reintentos o cambios de datos manuales.

## 6. Registro de resultados y revisión quincenal

Completa un registro por corrida en el sistema de seguimiento del equipo:

- Fecha/hora, ambiente y versión SQL Server.
- Responsable de ejecución y DBA revisor.
- Versión de los scripts o referencia del cambio.
- Caso (T01–T09), resultado (`APROBADO`/`FALLIDO`) y evidencia.
- Número/estado/mensaje para cada error; distinguir errores esperados de inesperados.
- Decisión de diseño/rendimiento, acción correctiva, responsable y fecha objetivo.

En la revisión quincenal, el DBA valida modelo y nomenclatura, constraints, índices y planes, concurrencia/bloqueos, límites transaccionales, manejo/retención de errores y estándares SQL. Repite los casos afectados después de cualquier corrección y conserva el resultado anterior para trazabilidad.

## 7. Limpieza

`05_transaction_tests.sql` limpia el producto y pedido temporal de T06. Conserva el registro esperado de T07. La base de laboratorio puede conservar los datos semilla y el log para revisión; reiníciala solo con el procedimiento autorizado para bases desechables.
