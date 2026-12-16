
-- Obtener el último movimiento de cada producto por bodega
-- INSERT INTO Bodegas (BodegaId, Nombre, Ciudad) VALUES
-- INSERT INTO Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo) VALUES
-- INSERT INTO StockBodega (BodegaId, ProductoId, StockActual, StockReservado) VALUES
-- INSERT INTO MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia) VALUES


USE MiniERP;
GO

--- Ordenamos los movimientos por fecha
SELECT *, ROW_NUMBER() OVER (
        PARTITION BY BodegaId, ProductoId -- queremos el movimiento de CADA UNO de los productos en cada bodega
        ORDER BY Fecha DESC, MovimientoId DESC -- queremos dejar como 1 los más recientes
    ) AS N_movimiento
FROM MovimientosInventario;

WITH MovimientosEnumerados AS (
    SELECT *, ROW_NUMBER() OVER (
        PARTITION BY BodegaId, ProductoId -- queremos el movimiento de CADA UNO de los productos en cada bodega
        ORDER BY Fecha DESC, MovimientoId DESC -- queremos dejar como 1 los más recientes
    ) AS N_movimiento
    FROM MovimientosInventario
) 
SELECT *
FROM MovimientosEnumerados
WHERE N_movimiento = 1; -- para solo quedarnos con el movimiento más reciente




