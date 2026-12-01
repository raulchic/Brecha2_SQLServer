SET NOCOUNT ON;
SET XACT_ABORT ON;

CREATE TABLE #CommitTestFixture (
    [ProductId] bigint NOT NULL PRIMARY KEY,
    [OrderId] bigint NOT NULL,
    [SKU] nvarchar(50) NOT NULL
);

DECLARE @TestSKU nvarchar(50) =
    N'LAB-COMMIT-' + REPLACE(CONVERT(nvarchar(36), NEWID()), N'-', N'');
DECLARE @TestProductId bigint;
DECLARE @OrderId bigint;
DECLARE @Success bit;
DECLARE @Message nvarchar(4000);
DECLARE @StockBefore int;
DECLARE @StockAfter int;
DECLARE @OrderCountBefore bigint;
DECLARE @OrderCountAfter bigint;
DECLARE @ErrorCountBefore bigint;
DECLARE @ErrorCountAfter bigint;

-- T06: crear pedido y producto de prueba; el procedimiento confirma la
-- transacción y el caso verifica que los datos persistieron.
INSERT INTO [sqlserverbrecha2].[Product]
    ([SKU], [ProductName], [UnitPrice], [StockQuantity])
VALUES (@TestSKU, N'Producto temporal de prueba', 25.00, 2);

SET @TestProductId = CONVERT(bigint, SCOPE_IDENTITY());
SET @StockBefore = (
    SELECT [StockQuantity]
    FROM [sqlserverbrecha2].[Product]
    WHERE [ProductId] = @TestProductId
);

EXEC [sqlserverbrecha2].[sp_CreateOrder]
    @CustomerEmail = N'laboratorio@example.test',
    @SKU = @TestSKU,
    @Quantity = 2,
    @OrderId = @OrderId OUTPUT,
    @Success = @Success OUTPUT,
    @Message = @Message OUTPUT;

IF @Success <> 1 OR @OrderId IS NULL
    THROW 51101, 'T06 falló: se esperaba un pedido confirmado', 1;

SET @StockAfter = (
    SELECT [StockQuantity]
    FROM [sqlserverbrecha2].[Product]
    WHERE [ProductId] = @TestProductId
);

IF @StockAfter <> @StockBefore - 2
    THROW 51102, 'T06 falló: el stock no se descontó como se esperaba', 1;

INSERT INTO #CommitTestFixture ([ProductId], [OrderId], [SKU])
VALUES (@TestProductId, @OrderId, @TestSKU);

IF NOT EXISTS (
    SELECT 1
    FROM #CommitTestFixture AS f
    INNER JOIN [sqlserverbrecha2].[Product] AS p
        ON p.[ProductId] = f.[ProductId]
    INNER JOIN [sqlserverbrecha2].[CustomerOrder] AS o
        ON o.[OrderId] = f.[OrderId]
    INNER JOIN [sqlserverbrecha2].[OrderItem] AS i
        ON i.[OrderId] = o.[OrderId]
       AND i.[ProductId] = p.[ProductId]
    WHERE p.[StockQuantity] = 0
      AND o.[TotalAmount] = 50.00
      AND i.[Quantity] = 2
)
    THROW 51103, 'T06 falló: los cambios no persistieron después del COMMIT', 1;

-- Limpiar los datos confirmados por T06 después de verificar el COMMIT.
BEGIN TRANSACTION;

DELETE o
FROM [sqlserverbrecha2].[CustomerOrder] AS o
INNER JOIN #CommitTestFixture AS f
    ON f.[OrderId] = o.[OrderId];

DELETE p
FROM [sqlserverbrecha2].[Product] AS p
INNER JOIN #CommitTestFixture AS f
    ON f.[ProductId] = p.[ProductId];

COMMIT TRANSACTION;

-- T07: el producto LAB-002 tiene stock cero; el procedimiento debe capturar
-- el error y guardar el detalle sin crear un pedido ni cambiar existencias.
SET @OrderId = NULL;
SET @Success = 1;
SET @Message = NULL;

SELECT @StockBefore = [StockQuantity]
FROM [sqlserverbrecha2].[Product]
WHERE [SKU] = N'LAB-002';

SELECT @OrderCountBefore = COUNT_BIG(*)
FROM [sqlserverbrecha2].[CustomerOrder];

SELECT @ErrorCountBefore = COUNT_BIG(*)
FROM [sqlserverbrecha2].[ControlledError];

EXEC [sqlserverbrecha2].[sp_CreateOrder]
    @CustomerEmail = N'laboratorio@example.test',
    @SKU = N'LAB-002',
    @Quantity = 1,
    @OrderId = @OrderId OUTPUT,
    @Success = @Success OUTPUT,
    @Message = @Message OUTPUT;

IF @Success <> 0 OR @OrderId IS NOT NULL OR @Message IS NULL
    THROW 51104, 'T07 falló: se esperaba un error controlado por stock insuficiente', 1;

SELECT @StockAfter = [StockQuantity]
FROM [sqlserverbrecha2].[Product]
WHERE [SKU] = N'LAB-002';

SELECT @OrderCountAfter = COUNT_BIG(*)
FROM [sqlserverbrecha2].[CustomerOrder];

SELECT @ErrorCountAfter = COUNT_BIG(*)
FROM [sqlserverbrecha2].[ControlledError];

IF @StockAfter <> @StockBefore
    THROW 51105, 'T07 falló: el stock cambió pese al error controlado', 1;

IF @OrderCountAfter <> @OrderCountBefore
    THROW 51106, 'T07 falló: se creó un pedido pese al error controlado', 1;

IF @ErrorCountAfter <> @ErrorCountBefore + 1
    THROW 51107, 'T07 falló: no se registró el error controlado', 1;

-- T08: comprobar que ROLLBACK restaura exactamente el stock anterior.
SELECT @StockBefore = [StockQuantity]
FROM [sqlserverbrecha2].[Product]
WHERE [SKU] = N'LAB-001';

BEGIN TRANSACTION;

UPDATE [sqlserverbrecha2].[Product]
SET [StockQuantity] = [StockQuantity] + 100
WHERE [SKU] = N'LAB-001';

ROLLBACK TRANSACTION;

SELECT @StockAfter = [StockQuantity]
FROM [sqlserverbrecha2].[Product]
WHERE [SKU] = N'LAB-001';

IF @StockAfter <> @StockBefore
    THROW 51108, 'T08 falló: ROLLBACK no restauró el stock inicial', 1;

DROP TABLE #CommitTestFixture;

PRINT 'T06, T07 y T08 aprobadas.';
GO
