SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO [sqlserverbrecha2].[Customer] ([Email], [FullName])
    SELECT fixture.[Email], fixture.[FullName]
    FROM (VALUES
        (N'showcase.ana@example.test', N'Ana Torres'),
        (N'showcase.bruno@example.test', N'Bruno Diaz'),
        (N'showcase.carla@example.test', N'Carla Ruiz'),
        (N'showcase.diego@example.test', N'Diego Luna'),
        (N'showcase.elena@example.test', N'Elena Soto')
    ) AS fixture ([Email], [FullName])
    WHERE NOT EXISTS (
        SELECT 1
        FROM [sqlserverbrecha2].[Customer] AS c
        WHERE c.[Email] = fixture.[Email]
    );

    INSERT INTO [sqlserverbrecha2].[Product]
        ([SKU], [ProductName], [UnitPrice], [StockQuantity])
    SELECT fixture.[SKU], fixture.[ProductName], fixture.[UnitPrice], fixture.[StockQuantity]
    FROM (VALUES
        (N'SHOW-001', N'Teclado', CONVERT(decimal(12,2), 25.00), 12),
        (N'SHOW-002', N'Mouse', CONVERT(decimal(12,2), 10.00), 0),
        (N'SHOW-003', N'Monitor', CONVERT(decimal(12,2), 200.00), 5),
        (N'SHOW-004', N'Dock USB-C', CONVERT(decimal(12,2), 75.00), 3),
        (N'SHOW-005', N'Cable HDMI', CONVERT(decimal(12,2), 15.00), 40),
        (N'SHOW-006', N'Webcam', CONVERT(decimal(12,2), 40.00), 8)
    ) AS fixture ([SKU], [ProductName], [UnitPrice], [StockQuantity])
    WHERE NOT EXISTS (
        SELECT 1
        FROM [sqlserverbrecha2].[Product] AS p
        WHERE p.[SKU] = fixture.[SKU]
    );

    DECLARE @OrderFixtures TABLE (
        [Email] nvarchar(320) NOT NULL,
        [CreatedAt] datetime2(3) NOT NULL,
        [OrderStatus] varchar(20) NOT NULL,
        PRIMARY KEY ([Email], [CreatedAt])
    );

    INSERT INTO @OrderFixtures ([Email], [CreatedAt], [OrderStatus])
    VALUES
        (N'showcase.ana@example.test', '2025-01-15T10:00:00.000', 'confirmed'),
        (N'showcase.bruno@example.test', '2025-01-16T11:00:00.000', 'confirmed'),
        (N'showcase.carla@example.test', '2025-01-17T12:00:00.000', 'cancelled');

    INSERT INTO [sqlserverbrecha2].[CustomerOrder]
        ([CustomerId], [OrderStatus], [TotalAmount], [CreatedAt])
    SELECT c.[CustomerId], fixture.[OrderStatus], 0, fixture.[CreatedAt]
    FROM @OrderFixtures AS fixture
    INNER JOIN [sqlserverbrecha2].[Customer] AS c
        ON c.[Email] = fixture.[Email]
    WHERE NOT EXISTS (
        SELECT 1
        FROM [sqlserverbrecha2].[CustomerOrder] AS o
        WHERE o.[CustomerId] = c.[CustomerId]
          AND o.[CreatedAt] = fixture.[CreatedAt]
    );

    DECLARE @LineFixtures TABLE (
        [Email] nvarchar(320) NOT NULL,
        [CreatedAt] datetime2(3) NOT NULL,
        [SKU] nvarchar(50) NOT NULL,
        [Quantity] int NOT NULL,
        PRIMARY KEY ([Email], [CreatedAt], [SKU])
    );

    INSERT INTO @LineFixtures ([Email], [CreatedAt], [SKU], [Quantity])
    VALUES
        (N'showcase.ana@example.test', '2025-01-15T10:00:00.000', N'SHOW-001', 2),
        (N'showcase.ana@example.test', '2025-01-15T10:00:00.000', N'SHOW-005', 1),
        (N'showcase.bruno@example.test', '2025-01-16T11:00:00.000', N'SHOW-003', 1),
        (N'showcase.bruno@example.test', '2025-01-16T11:00:00.000', N'SHOW-006', 2),
        (N'showcase.carla@example.test', '2025-01-17T12:00:00.000', N'SHOW-004', 1);

    INSERT INTO [sqlserverbrecha2].[OrderItem]
        ([OrderId], [ProductId], [Quantity], [UnitPrice])
    SELECT o.[OrderId], p.[ProductId], fixture.[Quantity], p.[UnitPrice]
    FROM @LineFixtures AS fixture
    INNER JOIN [sqlserverbrecha2].[Customer] AS c
        ON c.[Email] = fixture.[Email]
    INNER JOIN [sqlserverbrecha2].[CustomerOrder] AS o
        ON o.[CustomerId] = c.[CustomerId]
       AND o.[CreatedAt] = fixture.[CreatedAt]
    INNER JOIN [sqlserverbrecha2].[Product] AS p
        ON p.[SKU] = fixture.[SKU]
    WHERE NOT EXISTS (
        SELECT 1
        FROM [sqlserverbrecha2].[OrderItem] AS existing
        WHERE existing.[OrderId] = o.[OrderId]
          AND existing.[ProductId] = p.[ProductId]
    );

    UPDATE target
    SET target.[TotalAmount] = totals.[TotalAmount]
    FROM [sqlserverbrecha2].[CustomerOrder] AS target
    INNER JOIN (
        SELECT i.[OrderId], SUM(i.[Quantity] * i.[UnitPrice]) AS [TotalAmount]
        FROM [sqlserverbrecha2].[OrderItem] AS i
        INNER JOIN [sqlserverbrecha2].[CustomerOrder] AS o
            ON o.[OrderId] = i.[OrderId]
        INNER JOIN [sqlserverbrecha2].[Customer] AS c
            ON c.[CustomerId] = o.[CustomerId]
        WHERE c.[Email] LIKE N'showcase.%@example.test'
          AND o.[CreatedAt] >= '2025-01-15T00:00:00.000'
          AND o.[CreatedAt] < '2025-01-18T00:00:00.000'
        GROUP BY i.[OrderId]
    ) AS totals ON totals.[OrderId] = target.[OrderId];

    COMMIT TRANSACTION;

    PRINT 'Datos SHOWCASE listos: 5 clientes, 6 productos y 3 pedidos historicos.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
