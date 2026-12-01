SET NOCOUNT ON;

IF (
    SELECT COUNT_BIG(*)
    FROM sys.tables AS t
    INNER JOIN sys.schemas AS s ON s.[schema_id] = t.[schema_id]
    WHERE s.[name] = N'sqlserverbrecha2'
) <> 5
    THROW 51201, 'Falló T01: se esperaban exactamente 5 tablas', 1;

IF NOT EXISTS (
    SELECT 1
    FROM [sqlserverbrecha2].[Customer]
    WHERE [Email] = N'laboratorio@example.test'
)
    THROW 51202, 'Falló T02: no existe el cliente de laboratorio', 1;

IF NOT EXISTS (
    SELECT 1
    FROM [sqlserverbrecha2].[Product]
    WHERE [SKU] = N'LAB-001' AND [StockQuantity] = 20
)
    THROW 51203, 'Falló T02: LAB-001 no tiene el stock esperado', 1;

IF NOT EXISTS (
    SELECT 1
    FROM [sqlserverbrecha2].[Product]
    WHERE [SKU] = N'LAB-002' AND [StockQuantity] = 0
)
    THROW 51205, 'Falló T02: LAB-002 no tiene el stock esperado', 1;

PRINT 'T01 y T02 aprobadas.';
GO
