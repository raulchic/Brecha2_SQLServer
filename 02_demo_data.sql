SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @CustomerCount int = 500;
DECLARE @ProductCount int = 200;
DECLARE @OrderCount int = 5000;
DECLARE @ExistingCustomerCount bigint;
DECLARE @ExistingProductCount bigint;
DECLARE @ExistingOrderCount bigint;
DECLARE @ExistingOrderItemCount bigint;

CREATE TABLE #Numbers (
    [Number] int NOT NULL PRIMARY KEY
);

;WITH Numbers AS (
    SELECT CONVERT(int, 1) AS [Number]
    UNION ALL
    SELECT [Number] + 1
    FROM Numbers
    WHERE [Number] < @OrderCount
)
INSERT INTO #Numbers ([Number])
SELECT [Number]
FROM Numbers
OPTION (MAXRECURSION 0);

SELECT @ExistingCustomerCount = COUNT_BIG(*)
FROM [sqlserverbrecha2].[Customer]
WHERE [Email] LIKE N'demo.customer.%@example.test';

SELECT @ExistingProductCount = COUNT_BIG(*)
FROM [sqlserverbrecha2].[Product]
WHERE [SKU] LIKE N'DEMO-P-%';

SELECT @ExistingOrderCount = COUNT_BIG(*)
FROM [sqlserverbrecha2].[CustomerOrder] AS o
INNER JOIN [sqlserverbrecha2].[Customer] AS c
    ON c.[CustomerId] = o.[CustomerId]
WHERE c.[Email] LIKE N'demo.customer.%@example.test';

SELECT @ExistingOrderItemCount = COUNT_BIG(*)
FROM [sqlserverbrecha2].[OrderItem] AS i
INNER JOIN [sqlserverbrecha2].[CustomerOrder] AS o
    ON o.[OrderId] = i.[OrderId]
INNER JOIN [sqlserverbrecha2].[Customer] AS c
    ON c.[CustomerId] = o.[CustomerId]
WHERE c.[Email] LIKE N'demo.customer.%@example.test';

IF @ExistingCustomerCount > 0 OR @ExistingProductCount > 0
   OR @ExistingOrderCount > 0 OR @ExistingOrderItemCount > 0
BEGIN
    IF @ExistingCustomerCount < @CustomerCount
       OR @ExistingProductCount < @ProductCount
       OR @ExistingOrderCount < @OrderCount
       OR @ExistingOrderItemCount < @OrderCount * 3
        THROW 51201, 'Hay datos DEMO parciales. Revisa la base de laboratorio antes de continuar.', 1;

    PRINT 'Los datos DEMO ya existen; no se agregaron duplicados.';
    RETURN;
END;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO [sqlserverbrecha2].[Customer] ([Email], [FullName])
    SELECT
        N'demo.customer.' + RIGHT(N'0000' + CONVERT(nvarchar(10), n.[Number]), 4)
            + N'@example.test',
        N'Cliente de ejemplo ' + RIGHT(N'0000' + CONVERT(nvarchar(10), n.[Number]), 4)
    FROM #Numbers AS n
    WHERE n.[Number] <= @CustomerCount;

    INSERT INTO [sqlserverbrecha2].[Product]
        ([SKU], [ProductName], [UnitPrice], [StockQuantity])
    SELECT
        N'DEMO-P-' + RIGHT(N'0000' + CONVERT(nvarchar(10), n.[Number]), 4),
        N'Producto de ejemplo ' + RIGHT(N'0000' + CONVERT(nvarchar(10), n.[Number]), 4),
        CONVERT(decimal(12,2), 5 + ((n.[Number] * 7919) % 50000) / 100.0),
        (n.[Number] * 29) % 200
    FROM #Numbers AS n
    WHERE n.[Number] <= @ProductCount;

    CREATE TABLE #DemoCustomers (
        [CustomerNumber] int NOT NULL PRIMARY KEY,
        [CustomerId] bigint NOT NULL UNIQUE
    );

    INSERT INTO #DemoCustomers ([CustomerNumber], [CustomerId])
    SELECT
        n.[Number],
        c.[CustomerId]
    FROM #Numbers AS n
    INNER JOIN [sqlserverbrecha2].[Customer] AS c
        ON c.[Email] = N'demo.customer.'
            + RIGHT(N'0000' + CONVERT(nvarchar(10), n.[Number]), 4)
            + N'@example.test'
    WHERE n.[Number] <= @CustomerCount;

    CREATE TABLE #DemoProducts (
        [ProductNumber] int NOT NULL PRIMARY KEY,
        [ProductId] bigint NOT NULL UNIQUE,
        [UnitPrice] decimal(12,2) NOT NULL
    );

    INSERT INTO #DemoProducts ([ProductNumber], [ProductId], [UnitPrice])
    SELECT
        n.[Number],
        p.[ProductId],
        p.[UnitPrice]
    FROM #Numbers AS n
    INNER JOIN [sqlserverbrecha2].[Product] AS p
        ON p.[SKU] = N'DEMO-P-'
            + RIGHT(N'0000' + CONVERT(nvarchar(10), n.[Number]), 4)
    WHERE n.[Number] <= @ProductCount;

    INSERT INTO [sqlserverbrecha2].[CustomerOrder]
        ([CustomerId], [OrderStatus], [TotalAmount], [CreatedAt])
    SELECT
        c.[CustomerId],
        CASE WHEN n.[Number] % 10 = 0 THEN 'cancelled' ELSE 'confirmed' END,
        0,
        DATEADD(minute, n.[Number] * 287, CONVERT(datetime2(3), '2024-01-01T00:00:00'))
    FROM #Numbers AS n
    INNER JOIN #DemoCustomers AS c
        ON c.[CustomerNumber] = ((n.[Number] * 37 - 1) % @CustomerCount) + 1;

    CREATE TABLE #DemoOrders (
        [OrderNumber] int NOT NULL PRIMARY KEY,
        [OrderId] bigint NOT NULL UNIQUE
    );

    INSERT INTO #DemoOrders ([OrderNumber], [OrderId])
    SELECT n.[Number], o.[OrderId]
    FROM #Numbers AS n
    INNER JOIN #DemoCustomers AS c
        ON c.[CustomerNumber] = ((n.[Number] * 37 - 1) % @CustomerCount) + 1
    INNER JOIN [sqlserverbrecha2].[CustomerOrder] AS o
        ON o.[CustomerId] = c.[CustomerId]
       AND o.[CreatedAt] = DATEADD(
            minute,
            n.[Number] * 287,
            CONVERT(datetime2(3), '2024-01-01T00:00:00')
       );

    IF (SELECT COUNT(*) FROM #DemoOrders) <> @OrderCount
        THROW 51202, 'No se pudieron identificar todos los pedidos DEMO generados.', 1;

    INSERT INTO [sqlserverbrecha2].[OrderItem]
        ([OrderId], [ProductId], [Quantity], [UnitPrice])
    SELECT
        o.[OrderId],
        p.[ProductId],
        (o.[OrderNumber] + line.[LineNumber]) % 5 + 1,
        p.[UnitPrice]
    FROM #DemoOrders AS o
    CROSS JOIN (VALUES (1), (2), (3)) AS line ([LineNumber])
    INNER JOIN #DemoProducts AS p
        ON p.[ProductNumber] =
            ((o.[OrderNumber] * 17 + line.[LineNumber] * 53 - 1) % @ProductCount) + 1;

    UPDATE target
    SET target.[TotalAmount] = totals.[TotalAmount]
    FROM [sqlserverbrecha2].[CustomerOrder] AS target
    INNER JOIN (
        SELECT i.[OrderId], SUM(i.[Quantity] * i.[UnitPrice]) AS [TotalAmount]
        FROM [sqlserverbrecha2].[OrderItem] AS i
        INNER JOIN #DemoOrders AS o ON o.[OrderId] = i.[OrderId]
        GROUP BY i.[OrderId]
    ) AS totals ON totals.[OrderId] = target.[OrderId];

    COMMIT TRANSACTION;

    PRINT 'Datos DEMO creados: 500 clientes, 200 productos, 5000 pedidos y 15000 detalles.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
