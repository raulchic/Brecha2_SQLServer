CREATE OR ALTER PROCEDURE [sqlserverbrecha2].[sp_CreateOrder]
    @CustomerEmail nvarchar(320),
    @SKU nvarchar(50),
    @Quantity int,
    @OrderId bigint OUTPUT,
    @Success bit OUTPUT,
    @Message nvarchar(4000) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    SET @OrderId = NULL;
    SET @Success = 0;
    SET @Message = NULL;

    BEGIN TRY
        IF @Quantity IS NULL OR @Quantity <= 0
            THROW 51001, 'La cantidad debe ser mayor que cero', 1;

        BEGIN TRANSACTION;

        DECLARE @CustomerId bigint;
        DECLARE @ProductId bigint;
        DECLARE @UnitPrice decimal(12,2);
        DECLARE @StockQuantity int;

        SELECT @CustomerId = c.[CustomerId]
        FROM [sqlserverbrecha2].[Customer] AS c
        WHERE c.[Email] = @CustomerEmail;

        IF @CustomerId IS NULL
            THROW 51002, 'No existe el cliente indicado', 1;

        SELECT
            @ProductId = p.[ProductId],
            @UnitPrice = p.[UnitPrice],
            @StockQuantity = p.[StockQuantity]
        FROM [sqlserverbrecha2].[Product] AS p WITH (UPDLOCK, ROWLOCK)
        WHERE p.[SKU] = @SKU;

        IF @ProductId IS NULL
            THROW 51003, 'No existe el producto indicado', 1;

        IF @StockQuantity < @Quantity
            THROW 51004, 'Existencias insuficientes para completar el pedido', 1;

        INSERT INTO [sqlserverbrecha2].[CustomerOrder] ([CustomerId])
        VALUES (@CustomerId);

        SET @OrderId = CONVERT(bigint, SCOPE_IDENTITY());

        UPDATE [sqlserverbrecha2].[Product]
        SET [StockQuantity] = [StockQuantity] - @Quantity
        WHERE [ProductId] = @ProductId;

        INSERT INTO [sqlserverbrecha2].[OrderItem]
            ([OrderId], [ProductId], [Quantity], [UnitPrice])
        VALUES (@OrderId, @ProductId, @Quantity, @UnitPrice);

        UPDATE [sqlserverbrecha2].[CustomerOrder]
        SET [TotalAmount] = @UnitPrice * @Quantity
        WHERE [OrderId] = @OrderId;

        COMMIT TRANSACTION;

        SET @Success = 1;
        SET @Message = N'Pedido confirmado';
    END TRY
    BEGIN CATCH
        DECLARE @ErrorNumber int = ERROR_NUMBER();
        DECLARE @ErrorState int = ERROR_STATE();
        DECLARE @ErrorMessage nvarchar(4000) = ERROR_MESSAGE();

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        SET @OrderId = NULL;
        SET @Success = 0;
        SET @Message = @ErrorMessage;

        INSERT INTO [sqlserverbrecha2].[ControlledError]
            ([ProcedureName], [ErrorNumber], [ErrorState], [ErrorMessage])
        VALUES
            (N'sqlserverbrecha2.sp_CreateOrder',
             @ErrorNumber, COALESCE(@ErrorState, 0), @ErrorMessage);
    END CATCH;
END;
GO
