SET NOCOUNT ON;

-- JOIN: pedidos, cliente e importe total por pedido.
SELECT
    o.[OrderId],
    c.[Email],
    c.[FullName],
    o.[OrderStatus],
    o.[TotalAmount],
    o.[CreatedAt]
FROM [sqlserverbrecha2].[CustomerOrder] AS o
INNER JOIN [sqlserverbrecha2].[Customer] AS c
    ON c.[CustomerId] = o.[CustomerId]
ORDER BY o.[CreatedAt] DESC;

-- Subconsulta: productos con stock bajo el promedio general.
SELECT p.[SKU], p.[ProductName], p.[StockQuantity]
FROM [sqlserverbrecha2].[Product] AS p
WHERE p.[StockQuantity] < (
    SELECT AVG(CONVERT(decimal(18,2), p2.[StockQuantity]))
    FROM [sqlserverbrecha2].[Product] AS p2
);

-- CTE: importe acumulado por cliente.
;WITH CustomerTotals AS (
    SELECT
        o.[CustomerId],
        COUNT_BIG(*) AS [OrderCount],
        SUM(o.[TotalAmount]) AS [LifetimeAmount]
    FROM [sqlserverbrecha2].[CustomerOrder] AS o
    WHERE o.[OrderStatus] = 'confirmed'
    GROUP BY o.[CustomerId]
)
SELECT c.[Email], c.[FullName], t.[OrderCount], t.[LifetimeAmount]
FROM CustomerTotals AS t
INNER JOIN [sqlserverbrecha2].[Customer] AS c
    ON c.[CustomerId] = t.[CustomerId]
ORDER BY t.[LifetimeAmount] DESC;

-- Revisar el plan real en SSMS (Ctrl+M) y métricas con datos representativos.
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

SELECT o.[OrderId], o.[TotalAmount], o.[CreatedAt]
FROM [sqlserverbrecha2].[CustomerOrder] AS o
WHERE o.[CustomerId] = (
    SELECT c.[CustomerId]
    FROM [sqlserverbrecha2].[Customer] AS c
    WHERE c.[Email] = N'laboratorio@example.test'
)
ORDER BY o.[CreatedAt] DESC;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

-- Errores controlados recientes para documentar resultados de las pruebas.
SELECT TOP (100)
    [ErrorId], [ProcedureName], [ErrorNumber], [ErrorState],
    [ErrorMessage], [OccurredAt]
FROM [sqlserverbrecha2].[ControlledError]
ORDER BY [OccurredAt] DESC;
GO
