/* =====================================================================
   MiniERP - SCRIPT DE EXTENSIÓN
   Ejecutar DESPUÉS de tu script original (no borra ni modifica tus datos).
   Se puede ejecutar más de una vez: crea y puebla solo lo que falta.
   ===================================================================== */
USE MiniERP;
GO
SET NOCOUNT ON;
GO

/* ---------------------------------------------------------------------
   1. TABLAS NUEVAS (sin llaves foráneas a propósito: ERP legado)
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.Proveedores') IS NULL
CREATE TABLE dbo.Proveedores (
    ProveedorId INT PRIMARY KEY,
    Nombre      VARCHAR(100) NOT NULL,
    Pais        VARCHAR(50)  NOT NULL,
    Activo      BIT          NOT NULL DEFAULT 1
);
GO

IF OBJECT_ID('dbo.OrdenesCompra') IS NULL
CREATE TABLE dbo.OrdenesCompra (
    OrdenCompraId INT PRIMARY KEY,
    NumeroOC      VARCHAR(20) NOT NULL,   -- es el valor que aparece en MovimientosInventario.Referencia
    ProveedorId   INT         NOT NULL,
    BodegaId      INT         NOT NULL,
    Fecha         DATE        NOT NULL,
    Estado        VARCHAR(15) NOT NULL    -- PENDIENTE, PARCIAL, RECIBIDA, ANULADA
);
GO

IF OBJECT_ID('dbo.OrdenesCompraDetalle') IS NULL
CREATE TABLE dbo.OrdenesCompraDetalle (
    OrdenCompraId    INT           NOT NULL,
    Linea            INT           NOT NULL,
    ProductoId       INT           NOT NULL,
    CantidadPedida   INT           NOT NULL,
    CantidadRecibida INT           NOT NULL DEFAULT 0,
    CostoUnitario    DECIMAL(12,2) NOT NULL,
    CONSTRAINT PK_OCDetalle PRIMARY KEY (OrdenCompraId, Linea)
);
GO

-- Vacía: la llenará el trigger que escribirás en el Módulo 6a
IF OBJECT_ID('dbo.AuditoriaCostos') IS NULL
CREATE TABLE dbo.AuditoriaCostos (
    AuditoriaId   INT IDENTITY(1,1) PRIMARY KEY,
    ProductoId    INT           NOT NULL,
    CostoAnterior DECIMAL(12,2) NOT NULL,
    CostoNuevo    DECIMAL(12,2) NOT NULL,
    Usuario       VARCHAR(128)  NOT NULL,
    Fecha         DATETIME      NOT NULL DEFAULT GETDATE()
);
GO

/* ---------------------------------------------------------------------
   2. PRODUCTOS NUEVOS
   --------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM dbo.Productos WHERE ProductoId = 7)
    INSERT INTO dbo.Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo) VALUES
    (7, 'SKU-700', 'Disco de Corte 7"',     1800, 1),
    (8, 'SKU-800', 'Lentes de Seguridad',   3200, 1);
GO

/* ---------------------------------------------------------------------
   3. PROVEEDORES Y ÓRDENES DE COMPRA
   --------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM dbo.Proveedores)
INSERT INTO dbo.Proveedores (ProveedorId, Nombre, Pais, Activo) VALUES
(1, 'Ferretería Industrial Ltda', 'Chile', 1),
(2, 'ToolMax Import',             'China', 1),
(3, 'Seguridad Total SpA',        'Chile', 0),  -- inactivo
(4, 'Distribuidora Andes',        'Chile', 1);  -- nunca ha tenido órdenes
GO

IF NOT EXISTS (SELECT 1 FROM dbo.OrdenesCompra)
INSERT INTO dbo.OrdenesCompra (OrdenCompraId, NumeroOC, ProveedorId, BodegaId, Fecha, Estado) VALUES
(1,  'OC-001', 1, 1, '2026-10-28', 'RECIBIDA'),
(2,  'OC-002', 3, 1, '2026-10-30', 'RECIBIDA'),
(3,  'OC-003', 2, 2, '2026-11-01', 'RECIBIDA'),
(4,  'OC-004', 1, 1, '2026-12-02', 'PENDIENTE'),  -- sin recepción: es normal
(5,  'OC-005', 2, 2, '2026-11-20', 'RECIBIDA'),   -- OJO: dice RECIBIDA pero no hay movimientos
(6,  'OC-006', 1, 1, '2026-11-08', 'RECIBIDA'),
(7,  'OC-007', 1, 1, '2026-11-20', 'PARCIAL'),
(8,  'OC-008', 2, 3, '2026-11-12', 'RECIBIDA'),
-- Históricas: anteriores al corte de inventario del 01-nov (sus movimientos no están en la tabla)
(9,  'OC-900', 1, 1, '2026-08-15', 'RECIBIDA'),
(10, 'OC-901', 2, 1, '2026-09-20', 'RECIBIDA'),
(11, 'OC-902', 1, 1, '2026-10-05', 'RECIBIDA');
GO

IF NOT EXISTS (SELECT 1 FROM dbo.OrdenesCompraDetalle)
INSERT INTO dbo.OrdenesCompraDetalle (OrdenCompraId, Linea, ProductoId, CantidadPedida, CantidadRecibida, CostoUnitario) VALUES
(1,  1, 1, 100, 100, 85000),
(1,  2, 2,  60,  60, 42000),
(2,  1, 3, 200, 200,  8500),
(3,  1, 1,  40,  40, 85000),
(3,  2, 4, 150, 150,  2500),
(4,  1, 2,  30,   0, 42000),
(4,  2, 3,  50,   0,  8500),
(5,  1, 4,  80,  80,  2500),   -- recibida en el papel, sin movimiento
(6,  1, 7, 500, 500,  1800),
(6,  2, 8, 100, 100,  3200),
(7,  1, 7, 600, 300,  1850),   -- parcial: faltan 300
(8,  1, 7, 200, 200,  1750),
(9,  1, 1,  50,  50, 80000),   -- historial de costos del producto 1: 80000 -> 82500 -> 85000
(10, 1, 1,  30,  30, 82500),
(10, 2, 2,  20,  20, 40000),
(11, 1, 2,  40,  40, 41000);
GO

/* ---------------------------------------------------------------------
   4. MÁS MOVIMIENTOS Y STOCK (para kardex y nuevos descuadres)
   --------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM dbo.MovimientosInventario WHERE ProductoId = 7)
BEGIN
    INSERT INTO dbo.MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia) VALUES
    -- Bodega 1, Producto 7: 500-120-80-80+300-150 = 370 (cuadra con StockBodega,
    -- PERO NV-109 está duplicado: mismo documento, misma fecha, registrado dos veces)
    (1, 7, 'ENTRADA', 500, '2026-11-10 08:00', 'OC-006'),
    (1, 7, 'SALIDA',  120, '2026-11-12 10:30', 'NV-108'),
    (1, 7, 'SALIDA',   80, '2026-11-14 15:00', 'NV-109'),
    (1, 7, 'SALIDA',   80, '2026-11-14 15:00', 'NV-109'),
    (1, 7, 'ENTRADA', 300, '2026-11-25 09:15', 'OC-007'),
    (1, 7, 'SALIDA',  150, '2026-11-28 13:40', 'NV-115'),
    -- Bodega 3, Producto 7: 200-50 = 150 (cuadra)
    (3, 7, 'ENTRADA', 200, '2026-11-13 09:00', 'OC-008'),
    (3, 7, 'SALIDA',   50, '2026-11-20 11:00', 'NV-120'),
    -- Bodega 1, Producto 8: 100-40-70 = -10 (¡saldo negativo! y StockBodega dice 0)
    (1, 8, 'ENTRADA', 100, '2026-11-10 08:00', 'OC-006'),
    (1, 8, 'SALIDA',   40, '2026-11-15 10:00', 'NV-111'),
    (1, 8, 'SALIDA',   70, '2026-11-18 16:20', 'NV-112');
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.StockBodega WHERE ProductoId IN (7, 8))
INSERT INTO dbo.StockBodega (BodegaId, ProductoId, StockActual, StockReservado) VALUES
(1, 7, 370, 50),
(3, 7, 150,  0),
(1, 8,   0,  0),   -- movimientos dicen -10
(3, 3,  40,  0);   -- OJO: stock sin ningún movimiento que lo respalde
GO

/* ---------------------------------------------------------------------
   5. TABLA GRANDE PARA OPTIMIZACIÓN (500.000 filas, sin índices a propósito)
   --------------------------------------------------------------------- */
IF OBJECT_ID('dbo.MovimientosHistoricos') IS NULL
BEGIN
    CREATE TABLE dbo.MovimientosHistoricos (
        MovimientoId   INT          NOT NULL,
        BodegaId       INT          NOT NULL,
        ProductoId     INT          NOT NULL,
        TipoMovimiento VARCHAR(10)  NOT NULL,
        Cantidad       INT          NOT NULL,
        Fecha          DATETIME     NOT NULL,
        Referencia     VARCHAR(50)  NULL
    );

    INSERT INTO dbo.MovimientosHistoricos
        (MovimientoId, BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia)
    SELECT
        t.n,
        1 + ABS(CHECKSUM(NEWID())) % 3,
        1 + ABS(CHECKSUM(NEWID())) % 8,
        CASE WHEN ABS(CHECKSUM(NEWID())) % 3 = 0 THEN 'ENTRADA' ELSE 'SALIDA' END,
        1 + ABS(CHECKSUM(NEWID())) % 100,
        DATEADD(MINUTE, -(ABS(CHECKSUM(NEWID())) % 1051200), '2026-11-01'),  -- ~2 años hacia atrás
        'NV-' + CAST(t.n AS VARCHAR(10))
    FROM (
        SELECT TOP (500000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
        FROM sys.all_objects a CROSS JOIN sys.all_objects b
    ) t;
END
GO

/* ---------------------------------------------------------------------
   6. VERIFICACIÓN: deberías ver estos conteos
   --------------------------------------------------------------------- */
SELECT 'Bodegas' AS Tabla, COUNT(*) AS Filas, 3 AS Esperado FROM dbo.Bodegas
UNION ALL SELECT 'Productos',               COUNT(*),  8 FROM dbo.Productos
UNION ALL SELECT 'StockBodega',             COUNT(*),  9 FROM dbo.StockBodega
UNION ALL SELECT 'MovimientosInventario',   COUNT(*), 20 FROM dbo.MovimientosInventario
UNION ALL SELECT 'Proveedores',             COUNT(*),  4 FROM dbo.Proveedores
UNION ALL SELECT 'OrdenesCompra',           COUNT(*), 11 FROM dbo.OrdenesCompra
UNION ALL SELECT 'OrdenesCompraDetalle',    COUNT(*), 16 FROM dbo.OrdenesCompraDetalle
UNION ALL SELECT 'AuditoriaCostos',         COUNT(*),  0 FROM dbo.AuditoriaCostos
UNION ALL SELECT 'MovimientosHistoricos',   COUNT(*), 500000 FROM dbo.MovimientosHistoricos;
GO