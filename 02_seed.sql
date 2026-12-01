SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1
        FROM [sqlserverbrecha2].[Customer]
        WHERE [Email] = N'laboratorio@example.test'
    )
    BEGIN
        INSERT INTO [sqlserverbrecha2].[Customer] ([Email], [FullName])
        VALUES (N'laboratorio@example.test', N'Cliente de laboratorio');
    END;

    IF NOT EXISTS (
        SELECT 1 FROM [sqlserverbrecha2].[Product] WHERE [SKU] = N'LAB-001'
    )
    BEGIN
        INSERT INTO [sqlserverbrecha2].[Product]
            ([SKU], [ProductName], [UnitPrice], [StockQuantity])
        VALUES (N'LAB-001', N'Producto de laboratorio A', 25.00, 20);
    END;

    IF NOT EXISTS (
        SELECT 1 FROM [sqlserverbrecha2].[Product] WHERE [SKU] = N'LAB-002'
    )
    BEGIN
        INSERT INTO [sqlserverbrecha2].[Product]
            ([SKU], [ProductName], [UnitPrice], [StockQuantity])
        VALUES (N'LAB-002', N'Producto de laboratorio B', 8.50, 0);
    END;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
