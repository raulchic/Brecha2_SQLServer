SET NOCOUNT ON;

-- Resultado 1: tres pedidos historicos con totales faciles de explicar.
SELECT
    o.[OrderId],
    c.[FullName] AS [Cliente],
    o.[OrderStatus] AS [Estado],
    o.[TotalAmount] AS [Total],
    o.[CreatedAt] AS [Fecha]
FROM [sqlserverbrecha2].[CustomerOrder] AS o
INNER JOIN [sqlserverbrecha2].[Customer] AS c
    ON c.[CustomerId] = o.[CustomerId]
WHERE c.[Email] LIKE N'showcase.%@example.test'
  AND o.[CreatedAt] >= '2025-01-15T00:00:00.000'
  AND o.[CreatedAt] < '2025-01-18T00:00:00.000'
ORDER BY o.[CreatedAt];

-- Resultado 2: solo los pedidos confirmados cuentan para el gasto del cliente.
SELECT
    c.[FullName] AS [Cliente],
    COUNT(o.[OrderId]) AS [PedidosConfirmados],
    COALESCE(SUM(o.[TotalAmount]), 0.00) AS [GastoConfirmado]
FROM [sqlserverbrecha2].[Customer] AS c
LEFT JOIN [sqlserverbrecha2].[CustomerOrder] AS o
    ON o.[CustomerId] = c.[CustomerId]
   AND o.[OrderStatus] = 'confirmed'
WHERE c.[Email] LIKE N'showcase.%@example.test'
  AND c.[Email] IN (
      N'showcase.ana@example.test',
      N'showcase.bruno@example.test',
      N'showcase.carla@example.test'
  )
GROUP BY c.[FullName]
ORDER BY [GastoConfirmado] DESC, [Cliente];

-- Resultado 3: detalle por linea para explicar como se calcula un pedido.
SELECT
    c.[FullName] AS [Cliente],
    p.[ProductName] AS [Producto],
    i.[Quantity] AS [Cantidad],
    i.[UnitPrice] AS [PrecioUnitario],
    i.[Quantity] * i.[UnitPrice] AS [Subtotal]
FROM [sqlserverbrecha2].[OrderItem] AS i
INNER JOIN [sqlserverbrecha2].[CustomerOrder] AS o
    ON o.[OrderId] = i.[OrderId]
INNER JOIN [sqlserverbrecha2].[Customer] AS c
    ON c.[CustomerId] = o.[CustomerId]
INNER JOIN [sqlserverbrecha2].[Product] AS p
    ON p.[ProductId] = i.[ProductId]
WHERE c.[Email] LIKE N'showcase.%@example.test'
  AND o.[CreatedAt] >= '2025-01-15T00:00:00.000'
  AND o.[CreatedAt] < '2025-01-18T00:00:00.000'
ORDER BY o.[CreatedAt], p.[SKU];

-- Resultado 4: catalogo pequeno; SHOW-002 ilustra un producto agotado.
SELECT [SKU], [ProductName], [UnitPrice], [StockQuantity]
FROM [sqlserverbrecha2].[Product]
WHERE [SKU] LIKE N'SHOW-%'
ORDER BY [SKU];
GO
