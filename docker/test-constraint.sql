SET NOCOUNT ON;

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
GO
