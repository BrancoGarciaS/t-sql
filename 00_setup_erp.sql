-- Crear base de datos
IF DB_ID('MiniERP') IS NULL
    CREATE DATABASE MiniERP;
GO

USE MiniERP;
GO

-- Bodegas id, nombre, ciudad
CREATE TABLE Bodegas (
    BodegaId INT PRIMARY KEY,
    Nombre VARCHAR(100) NOT NULL,
    Ciudad VARCHAR(100) NOT NULL
);

-- Productos, SKU, nombre, costo unitario, activo
CREATE TABLE Productos (
    ProductoId INT PRIMARY KEY,
    SKU VARCHAR(20) NOT NULL,
    Nombre VARCHAR(100) not NULL,
    CostoUnitario DECIMAL(12,2) NOT NULL,
    Activo BIT NOT NULL DEFAULT 1
);

-- ERPs antiguos es común que falten llaves foráneas
-- Bodega id, productoId, stock actual, stock reservado
CREATE TABLE StockBodega (
    BodegaId INT NOT NULL,
    ProductoId INT NOT NULL,
    StockActual INT NOT NULL,
    StockReservado INT NULL
);

-- MovimientosInventario: movimientoId, bodegaId, productoId, TipoMovimiento, Cantidad, Fecha, Referencia

CREATE TABLE MovimientosInventario (
    MovimientoId INT IDENTITY(1,1) PRIMARY KEY, -- identity: genera automáticamente números desde el 1 sumando 1
    BodegaId INT NOT NULL,
    ProductoId INT NOT NULL,
    TipoMovimiento VARCHAR(10) NOT NULL, -- ENTRADA O SALIDA
    Cantidad INT NOT NULL,
    Fecha DATETIME NOT NULL,
    Referencia VARCHAR(50) NULL

);
GO
-- Insertar datos

INSERT INTO Bodegas (BodegaId, Nombre, Ciudad) VALUES
(1, 'Bodega Central', 'Santiago'),
(2, 'Bodega Norte', 'Antofagasta'),
(3, 'Bodega Sur', 'Concepción');

INSERT INTO Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo) VALUES
(1, 'SKU-100', 'Taladro Percutor 18V', 85000, 1),
(2, 'SKU-200', 'Esmeril Angular 4.5"', 42000, 1),
(3, 'SKU-300', 'Casco Seguridad Blanco', 8500, 1),
(4, 'SKU-400', 'Guantes Nitrilo (Par)', 2500, 1),
(5, 'SKU-500', 'Sierra Circular 7 1/4"', 110000, 0), -- Inactivo
(6, 'SKU-200', 'Esmeril Angular 4.5" (Duplicado)', 42000, 1); -- SKU duplicado!

INSERT INTO StockBodega (BodegaId, ProductoId, StockActual, StockReservado) VALUES
(1, 1, 85, 10),   -- OJO: Según movimientos debería ser 70 (descuadre!)
(1, 2, 50, NULL), -- OJO: StockReservado en NULL
(1, 3, 200, 20),
(2, 1, 30, 5),
(2, 4, 150, 0);
-- Producto 5 no tiene registro en StockBodega

INSERT INTO MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia) VALUES
-- Bodega 1, Producto 1: +100 - 30 = 70 (pero StockBodega dice 85)
(1, 1, 'ENTRADA', 100, '2026-11-01 09:00', 'OC-001'),
(1, 1, 'SALIDA',   30, '2026-11-05 14:30', 'NV-101'),
-- Bodega 1, Producto 2: +60 - 10 = 50 (cuadra)
(1, 2, 'ENTRADA',  60, '2026-11-02 10:00', 'OC-001'),
(1, 2, 'SALIDA',   10, '2026-11-06 11:15', 'NV-102'),
-- Bodega 1, Producto 3: +200 = 200 (cuadra)
(1, 3, 'ENTRADA', 200, '2026-11-03 08:45', 'OC-002'),
-- Bodega 2, Producto 1: +40 - 10 = 30 (cuadra)
(2, 1, 'ENTRADA',  40, '2026-11-04 16:00', 'OC-003'),
(2, 1, 'SALIDA',   10, '2026-11-10 12:00', 'NV-105'),
-- Bodega 2, Producto 4: +150 = 150 (cuadra)
(2, 4, 'ENTRADA', 150, '2026-11-04 16:10', 'OC-003'),
-- Movimiento huérfano: ProductoId 99 no existe en Productos!
(1, 99, 'ENTRADA', 25, '2026-11-08 17:00', 'AJUSTE-ERR');
GO