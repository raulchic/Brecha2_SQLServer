SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Results TABLE (
    [CaseId] varchar(10) NOT NULL,
    [Scenario] nvarchar(100) NOT NULL,
    [Expected] nvarchar(200) NOT NULL,
    [Actual] nvarchar(400) NOT NULL,
    [Result] varchar(10) NOT NULL
);

DECLARE @CustomerId bigint;
DECLARE @TestProductId bigint;
DECLARE @TestSKU nvarchar(50) =
    N'SHOW-TEST-' + REPLACE(CONVERT(nvarchar(36), NEWID()), N'-', N'');
DECLARE @OrderId bigint;
DECLARE @Success bit;
DECLARE @Message nvarchar(4000);
DECLARE @StockBefore int;
DECLARE @StockAfter int;
DECLARE @OrderCountBefore bigint;
DECLARE @OrderCountAfter bigint;
DECLARE @ErrorIdBefore bigint;

SELECT @CustomerId = [CustomerId]
FROM [sqlserverbrecha2].[Customer]
WHERE [Email] = N'showcase.ana@example.test';

IF @CustomerId IS NULL
    THROW 51301, 'Faltan los datos SHOWCASE. Ejecuta 02_showcase_data.sql.', 1;

-- D01: pedido correcto, total esperado de $50.00 y stock consumido.
INSERT INTO [sqlserverbrecha2].[Product]
    ([SKU], [ProductName], [UnitPrice], [StockQuantity])
VALUES (@TestSKU, N'Producto temporal D01', 25.00, 2);

SET @TestProductId = CONVERT(bigint, SCOPE_IDENTITY());
SET @StockBefore = 2;
SET @OrderId = NULL;
SET @Success = 0;
SET @Message = NULL;

EXEC [sqlserverbrecha2].[sp_CreateOrder]
    @CustomerEmail = N'showcase.ana@example.test',
    @SKU = @TestSKU,
    @Quantity = 2,
    @OrderId = @OrderId OUTPUT,
    @Success = @Success OUTPUT,
    @Message = @Message OUTPUT;

SELECT @StockAfter = [StockQuantity]
FROM [sqlserverbrecha2].[Product]
WHERE [ProductId] = @TestProductId;

IF @Success <> 1 OR @OrderId IS NULL OR @StockAfter <> 0
   OR NOT EXISTS (
        SELECT 1
        FROM [sqlserverbrecha2].[CustomerOrder] AS o
        INNER JOIN [sqlserverbrecha2].[OrderItem] AS i
            ON i.[OrderId] = o.[OrderId]
        WHERE o.[OrderId] = @OrderId
          AND o.[TotalAmount] = 50.00
          AND i.[Quantity] = 2
          AND i.[UnitPrice] = 25.00
   )
    THROW 51302, 'D01 fallo: pedido, total o descuento de stock inesperado.', 1;

INSERT INTO @Results ([CaseId], [Scenario], [Expected], [Actual], [Result])
VALUES (
    'D01',
    N'Pedido confirmado',
    N'Total $50.00; stock 2 -> 0',
    N'Pedido ' + CONVERT(nvarchar(20), @OrderId)
        + N'; total $50.00; stock ' + CONVERT(nvarchar(20), @StockBefore)
        + N' -> ' + CONVERT(nvarchar(20), @StockAfter),
    'APROBADO'
);

BEGIN TRANSACTION;
DELETE FROM [sqlserverbrecha2].[CustomerOrder] WHERE [OrderId] = @OrderId;
DELETE FROM [sqlserverbrecha2].[Product] WHERE [ProductId] = @TestProductId;
COMMIT TRANSACTION;

-- D02: el producto SHOW-002 parte de stock cero.
SELECT @StockBefore = [StockQuantity]
FROM [sqlserverbrecha2].[Product]
WHERE [SKU] = N'SHOW-002';

SELECT @OrderCountBefore = COUNT_BIG(*)
FROM [sqlserverbrecha2].[CustomerOrder]
WHERE [CustomerId] = @CustomerId;

SELECT @ErrorIdBefore = COALESCE(MAX([ErrorId]), 0)
FROM [sqlserverbrecha2].[ControlledError];

SET @OrderId = NULL;
SET @Success = 1;
SET @Message = NULL;

EXEC [sqlserverbrecha2].[sp_CreateOrder]
    @CustomerEmail = N'showcase.ana@example.test',
    @SKU = N'SHOW-002',
    @Quantity = 1,
    @OrderId = @OrderId OUTPUT,
    @Success = @Success OUTPUT,
    @Message = @Message OUTPUT;

SELECT @StockAfter = [StockQuantity]
FROM [sqlserverbrecha2].[Product]
WHERE [SKU] = N'SHOW-002';

SELECT @OrderCountAfter = COUNT_BIG(*)
FROM [sqlserverbrecha2].[CustomerOrder]
WHERE [CustomerId] = @CustomerId;

IF @Success IS NULL OR @Success <> 0 OR @OrderId IS NOT NULL
   OR @Message IS NULL
   OR @Message <> N'Existencias insuficientes para completar el pedido'
   OR @StockAfter <> @StockBefore
   OR @OrderCountAfter <> @OrderCountBefore
   OR NOT EXISTS (
        SELECT 1
        FROM [sqlserverbrecha2].[ControlledError]
        WHERE [ErrorId] > @ErrorIdBefore AND [ErrorNumber] = 51004
   )
    THROW 51303, 'D02 fallo: se esperaba error 51004 sin pedido ni cambio de stock.', 1;

INSERT INTO @Results ([CaseId], [Scenario], [Expected], [Actual], [Result])
VALUES (
    'D02',
    N'Compra sin existencias',
    N'Error 51004; stock permanece en 0',
    N'Error 51004: ' + @Message + N'; stock ' + CONVERT(nvarchar(20), @StockAfter),
    'APROBADO'
);

-- D03: un cliente inexistente debe rechazarse antes de crear el pedido.
SELECT @StockBefore = [StockQuantity]
FROM [sqlserverbrecha2].[Product]
WHERE [SKU] = N'SHOW-001';

SELECT @OrderCountBefore = COUNT_BIG(*)
FROM [sqlserverbrecha2].[CustomerOrder]
WHERE [CustomerId] = @CustomerId;

SELECT @ErrorIdBefore = COALESCE(MAX([ErrorId]), 0)
FROM [sqlserverbrecha2].[ControlledError];

SET @OrderId = NULL;
SET @Success = 1;
SET @Message = NULL;

EXEC [sqlserverbrecha2].[sp_CreateOrder]
    @CustomerEmail = N'no-existe@example.test',
    @SKU = N'SHOW-001',
    @Quantity = 1,
    @OrderId = @OrderId OUTPUT,
    @Success = @Success OUTPUT,
    @Message = @Message OUTPUT;

SELECT @StockAfter = [StockQuantity]
FROM [sqlserverbrecha2].[Product]
WHERE [SKU] = N'SHOW-001';

SELECT @OrderCountAfter = COUNT_BIG(*)
FROM [sqlserverbrecha2].[CustomerOrder]
WHERE [CustomerId] = @CustomerId;

IF @Success IS NULL OR @Success <> 0 OR @OrderId IS NOT NULL
   OR @Message IS NULL
   OR @Message <> N'No existe el cliente indicado'
   OR @OrderCountAfter <> @OrderCountBefore
   OR @StockAfter <> @StockBefore
   OR NOT EXISTS (
        SELECT 1
        FROM [sqlserverbrecha2].[ControlledError]
        WHERE [ErrorId] > @ErrorIdBefore AND [ErrorNumber] = 51002
   )
    THROW 51304, 'D03 fallo: se esperaba error 51002 sin crear un pedido.', 1;

INSERT INTO @Results ([CaseId], [Scenario], [Expected], [Actual], [Result])
VALUES (
    'D03',
    N'Cliente inexistente',
    N'Error 51002; sin pedido',
    N'Error 51002: ' + @Message,
    'APROBADO'
);

-- D04: cantidades cero o negativas se rechazan con error 51001.
SELECT @StockBefore = [StockQuantity]
FROM [sqlserverbrecha2].[Product]
WHERE [SKU] = N'SHOW-001';

SELECT @OrderCountBefore = COUNT_BIG(*)
FROM [sqlserverbrecha2].[CustomerOrder]
WHERE [CustomerId] = @CustomerId;

SELECT @ErrorIdBefore = COALESCE(MAX([ErrorId]), 0)
FROM [sqlserverbrecha2].[ControlledError];

SET @OrderId = NULL;
SET @Success = 1;
SET @Message = NULL;

EXEC [sqlserverbrecha2].[sp_CreateOrder]
    @CustomerEmail = N'showcase.ana@example.test',
    @SKU = N'SHOW-001',
    @Quantity = 0,
    @OrderId = @OrderId OUTPUT,
    @Success = @Success OUTPUT,
    @Message = @Message OUTPUT;

SELECT @StockAfter = [StockQuantity]
FROM [sqlserverbrecha2].[Product]
WHERE [SKU] = N'SHOW-001';

SELECT @OrderCountAfter = COUNT_BIG(*)
FROM [sqlserverbrecha2].[CustomerOrder]
WHERE [CustomerId] = @CustomerId;

IF @Success IS NULL OR @Success <> 0 OR @OrderId IS NOT NULL
   OR @Message IS NULL
   OR @Message <> N'La cantidad debe ser mayor que cero'
   OR @StockAfter <> @StockBefore
   OR @OrderCountAfter <> @OrderCountBefore
   OR NOT EXISTS (
        SELECT 1
        FROM [sqlserverbrecha2].[ControlledError]
        WHERE [ErrorId] > @ErrorIdBefore AND [ErrorNumber] = 51001
   )
    THROW 51305, 'D04 fallo: se esperaba error 51001 para cantidad cero.', 1;

INSERT INTO @Results ([CaseId], [Scenario], [Expected], [Actual], [Result])
VALUES (
    'D04',
    N'Cantidad igual a cero',
    N'Error 51001; sin pedido',
    N'Error 51001: ' + @Message,
    'APROBADO'
);

SELECT [CaseId], [Scenario], [Expected], [Actual], [Result]
FROM @Results
ORDER BY [CaseId];

PRINT 'D01-D04 aprobados. Los errores esperados quedaron en ControlledError.';
GO
