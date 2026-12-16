

--- En un ERP sin llaves foráneas estrictas, a veces aparecen movimientos de productos que fueron borrados o mal ingresados. Para encontrarlos, hacemos LEFT JOIN y filtramos donde la tabla derecha sea NULL:
USE MiniERP;
GO

-- INSERT INTO Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo) VALUES
-- INSERT INTO MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia) VALUES
-- movimientos con productos nulos
SELECT m.*
FROM MovimientosInventario m 
LEFT JOIN Productos p ON m.ProductoId = p.ProductoId
WHERE p.productoId IS NULL;

SELECT p.SKU, COUNT(*)
FROM Productos p 
GROUP BY p.SKU
HAVING COUNT(*) > 1;

-- Calcular Stock Disponible sin errores de NULL: Muestra el nombre de la bodega, el nombre del producto, StockActual, StockReservado y una columna calculada llamada StockDisponible (StockActual - StockReservado). Asegúrate de que si StockReservado es NULL, se trate como 0 para que el resultado no salga NULL. (Pista: ISNULL o COALESCE).
-- INSERT INTO Bodegas (BodegaId, Nombre, Ciudad) VALUES
-- INSERT INTO Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo) VALUES
-- INSERT INTO StockBodega (BodegaId, ProductoId, StockActual, StockReservado) VALUES
-- INSERT INTO MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia) VALUES
SELECT b.Nombre, p.Nombre, s.StockActual, s.StockReservado, s.StockActual - ISNULL(s.StockReservado, 0) AS StockDisponible
FROM Bodegas b
INNER JOIN StockBodega s ON b.BodegaId = s.BodegaId
INNER JOIN Productos p ON s.ProductoId = p.productoId;


-- La prueba de fuego (Cuadratura de Stock): Compara el StockActual de StockBodega contra el stock real calculado desde MovimientosInventario (sumando las 'ENTRADA' y restando las 'SALIDA'). Muestra solo los registros que no cuadran (donde la diferencia es distinta de 0). (Pista: usa SUM(CASE WHEN TipoMovimiento = 'ENTRADA' THEN Cantidad ELSE -Cantidad END) agrupado por bodega y producto).

SELECT s.ProductoId, s.BodegaId, s.StockActual, m.StockReal
FROM StockBodega s
INNER JOIN(
    -- Obtengo el Stock real de cada bodega y prodcuto de la tabla movimientos
    SELECT ProductoId, BodegaId,
        SUM( -- Case es como un if
            CASE
                WHEN TipoMovimiento = 'ENTRADA' THEN Cantidad
                ELSE -Cantidad
            END
        ) AS StockReal
    FROM MovimientosInventario
    GROUP BY ProductoId, BodegaId
    ) m ON m.ProductoId = s.ProductoId AND m.BodegaId = s.BodegaId
WHERE s.StockActual - m.StockReal <> 0; -- diferente a 0