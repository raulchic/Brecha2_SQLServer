IF SCHEMA_ID(N'sqlserverbrecha2') IS NULL
    EXEC(N'CREATE SCHEMA [sqlserverbrecha2] AUTHORIZATION [dbo];');
GO

IF OBJECT_ID(N'[sqlserverbrecha2].[Customer]', N'U') IS NULL
BEGIN
    CREATE TABLE [sqlserverbrecha2].[Customer] (
        [CustomerId] bigint IDENTITY(1,1) NOT NULL,
        [Email] nvarchar(320) NOT NULL,
        [FullName] nvarchar(200) NOT NULL,
        [CreatedAt] datetime2(3) NOT NULL
            CONSTRAINT [DF_Customer_CreatedAt] DEFAULT (sysdatetime()),
        CONSTRAINT [PK_Customer] PRIMARY KEY ([CustomerId]),
        CONSTRAINT [UQ_Customer_Email] UNIQUE ([Email]),
        CONSTRAINT [CK_Customer_Email_NotBlank]
            CHECK (LEN(LTRIM(RTRIM([Email]))) > 0),
        CONSTRAINT [CK_Customer_FullName_NotBlank]
            CHECK (LEN(LTRIM(RTRIM([FullName]))) > 0)
    );
END;
GO

IF OBJECT_ID(N'[sqlserverbrecha2].[Product]', N'U') IS NULL
BEGIN
    CREATE TABLE [sqlserverbrecha2].[Product] (
        [ProductId] bigint IDENTITY(1,1) NOT NULL,
        [SKU] nvarchar(50) NOT NULL,
        [ProductName] nvarchar(200) NOT NULL,
        [UnitPrice] decimal(12,2) NOT NULL,
        [StockQuantity] int NOT NULL
            CONSTRAINT [DF_Product_StockQuantity] DEFAULT (0),
        CONSTRAINT [PK_Product] PRIMARY KEY ([ProductId]),
        CONSTRAINT [UQ_Product_SKU] UNIQUE ([SKU]),
        CONSTRAINT [CK_Product_SKU_NotBlank]
            CHECK (LEN(LTRIM(RTRIM([SKU]))) > 0),
        CONSTRAINT [CK_Product_Name_NotBlank]
            CHECK (LEN(LTRIM(RTRIM([ProductName]))) > 0),
        CONSTRAINT [CK_Product_UnitPrice_Positive] CHECK ([UnitPrice] > 0),
        CONSTRAINT [CK_Product_Stock_Nonnegative] CHECK ([StockQuantity] >= 0)
    );
END;
GO

IF OBJECT_ID(N'[sqlserverbrecha2].[CustomerOrder]', N'U') IS NULL
BEGIN
    CREATE TABLE [sqlserverbrecha2].[CustomerOrder] (
        [OrderId] bigint IDENTITY(1,1) NOT NULL,
        [CustomerId] bigint NOT NULL,
        [OrderStatus] varchar(20) NOT NULL
            CONSTRAINT [DF_CustomerOrder_Status] DEFAULT ('confirmed'),
        [TotalAmount] decimal(14,2) NOT NULL
            CONSTRAINT [DF_CustomerOrder_Total] DEFAULT (0),
        [CreatedAt] datetime2(3) NOT NULL
            CONSTRAINT [DF_CustomerOrder_CreatedAt] DEFAULT (sysdatetime()),
        CONSTRAINT [PK_CustomerOrder] PRIMARY KEY ([OrderId]),
        CONSTRAINT [FK_CustomerOrder_Customer]
            FOREIGN KEY ([CustomerId])
            REFERENCES [sqlserverbrecha2].[Customer] ([CustomerId]),
        CONSTRAINT [CK_CustomerOrder_Status]
            CHECK ([OrderStatus] IN ('confirmed', 'cancelled')),
        CONSTRAINT [CK_CustomerOrder_Total_Nonnegative]
            CHECK ([TotalAmount] >= 0)
    );
END;
GO

IF OBJECT_ID(N'[sqlserverbrecha2].[OrderItem]', N'U') IS NULL
BEGIN
    CREATE TABLE [sqlserverbrecha2].[OrderItem] (
        [OrderItemId] bigint IDENTITY(1,1) NOT NULL,
        [OrderId] bigint NOT NULL,
        [ProductId] bigint NOT NULL,
        [Quantity] int NOT NULL,
        [UnitPrice] decimal(12,2) NOT NULL,
        CONSTRAINT [PK_OrderItem] PRIMARY KEY ([OrderItemId]),
        CONSTRAINT [FK_OrderItem_CustomerOrder]
            FOREIGN KEY ([OrderId])
            REFERENCES [sqlserverbrecha2].[CustomerOrder] ([OrderId])
            ON DELETE CASCADE,
        CONSTRAINT [FK_OrderItem_Product]
            FOREIGN KEY ([ProductId])
            REFERENCES [sqlserverbrecha2].[Product] ([ProductId]),
        CONSTRAINT [CK_OrderItem_Quantity_Positive] CHECK ([Quantity] > 0),
        CONSTRAINT [CK_OrderItem_UnitPrice_Positive] CHECK ([UnitPrice] > 0),
        CONSTRAINT [UQ_OrderItem_Order_Product] UNIQUE ([OrderId], [ProductId])
    );
END;
GO

IF OBJECT_ID(N'[sqlserverbrecha2].[ControlledError]', N'U') IS NULL
BEGIN
    CREATE TABLE [sqlserverbrecha2].[ControlledError] (
        [ErrorId] bigint IDENTITY(1,1) NOT NULL,
        [ProcedureName] nvarchar(256) NOT NULL,
        [ErrorNumber] int NOT NULL,
        [ErrorState] int NOT NULL,
        [ErrorMessage] nvarchar(4000) NOT NULL,
        [OccurredAt] datetime2(3) NOT NULL
            CONSTRAINT [DF_ControlledError_OccurredAt] DEFAULT (sysdatetime()),
        CONSTRAINT [PK_ControlledError] PRIMARY KEY ([ErrorId])
    );
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE [object_id] = OBJECT_ID(N'[sqlserverbrecha2].[CustomerOrder]')
      AND [name] = N'IX_CustomerOrder_Customer_CreatedAt'
)
BEGIN
    CREATE INDEX [IX_CustomerOrder_Customer_CreatedAt]
        ON [sqlserverbrecha2].[CustomerOrder] ([CustomerId], [CreatedAt] DESC)
        INCLUDE ([OrderStatus], [TotalAmount]);
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE [object_id] = OBJECT_ID(N'[sqlserverbrecha2].[CustomerOrder]')
      AND [name] = N'IX_CustomerOrder_Status_CreatedAt'
)
BEGIN
    CREATE INDEX [IX_CustomerOrder_Status_CreatedAt]
        ON [sqlserverbrecha2].[CustomerOrder] ([OrderStatus], [CreatedAt] DESC)
        INCLUDE ([CustomerId], [TotalAmount]);
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE [object_id] = OBJECT_ID(N'[sqlserverbrecha2].[OrderItem]')
      AND [name] = N'IX_OrderItem_ProductId'
)
BEGIN
    CREATE INDEX [IX_OrderItem_ProductId]
        ON [sqlserverbrecha2].[OrderItem] ([ProductId]);
END;
GO

IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE [object_id] = OBJECT_ID(N'[sqlserverbrecha2].[ControlledError]')
      AND [name] = N'IX_ControlledError_OccurredAt'
)
BEGIN
    CREATE INDEX [IX_ControlledError_OccurredAt]
        ON [sqlserverbrecha2].[ControlledError] ([OccurredAt] DESC);
END;
GO
