-- 1) Encuentra los SKU que aparecen en más de un producto y muestra, para cada uno, cuántos productos lo repiten. Luego haz una segunda consulta que muestre el detalle completo (ProductoId, SKU, Nombre) de los productos involucrados. Conceptos: GROUP BY + HAVING, y usar esa consulta como filtro de otra (subconsulta o CTE). Chequeo: 1 SKU repetido, 2 productos en el detalle.
-- Proveedores (ProveedorId, Nombre, Pais, Activo)
-- Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo)
-- OrdenesCompra (OrdenCompraId, NumeroOC, ProveedorId, BodegaId, Fecha, Estado)
-- OrdenesCompraDetalle (OrdenCompraId, Linea, ProductoId, CantidadPedida, CantidadRecibida, CostoUnitario)
-- MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia)
-- StockBodega (BodegaId, ProductoId, StockActual, StockReservado)

USE MiniERP;
GO

SELECT SKU, COUNT(*) AS Repeticiones
FROM Productos
GROUP BY SKU
HAVING COUNT(*) > 1;

SELECT p.ProductoId, p.SKU, p.Nombre
FROM Productos p
INNER JOIN (SELECT SKU, COUNT(*) AS Repeticiones
    FROM Productos
    GROUP BY SKU
    HAVING COUNT(*) > 1) r ON r.SKU = p.SKU;

-- 2) Lista los movimientos de inventario cuyo ProductoId no existe en Productos. Resuélvelo de dos formas: con LEFT JOIN ... IS NULL y con NOT EXISTS.
-- MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia)
-- Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo)
SELECT m.*
FROM MovimientosInventario m
LEFT JOIN Productos p ON p.ProductoId = m.ProductoId
WHERE p.ProductoId IS NULL;

-- not exits devuelve true si no encuentra un producto con el mismo id


SELECT m.*
FROM MovimientosInventario m  -- Contrasta los id de productos de movimientos que no están en la tabla de abajo
WHERE NOT EXISTS (-- Tabla para los productos id de movimientos que si están en productos
    SELECT m.ProductoId
    FROM Productos p
    WHERE m.ProductoId = p.ProductoId
);

-- 3) Lista los productos que no tienen ninguna fila en StockBodega. Muestra SKU, nombre y si está activo, y agrega una columna con CASE que diga 'INACTIVO' o 'REVISAR' según corresponda.
-- Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo)
-- StockBodega (BodegaId, ProductoId, StockActual, StockReservado)

SELECT p.SKU, p.Nombre, p.Activo, (CASE WHEN p.Activo = 0 THEN 'Inactivo' ELSE 'Revisar' END) AS Caso
FROM Productos p
LEFT JOIN StockBodega s ON p.ProductoId = s.ProductoId
WHERE s.ProductoId IS NULL;

-- 4) Para cada fila de StockBodega, calcula StockDisponible = StockActual - StockReservado y clasifícalo con CASE:
-- 'SIN STOCK' si el disponible es 0 o menos
-- 'BAJO' si es de 1 a 49
-- 'NORMAL' si es 50 o más
-- Muestra bodega (con su nombre), SKU, actual, reservado, disponible y clasificación.
-- Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo)
-- StockBodega (BodegaId, ProductoId, StockActual, StockReservado)
-- INSERT INTO Bodegas (BodegaId, Nombre, Ciudad) VALUES

SELECT *, (CASE WHEN d.StockDisponible < 1 THEN 'SIN STOCK' WHEN d.StockDisponible < 50 THEN 'BAJO' ELSE 'NORMAL' END) AS clasificacion
FROM (
    SELECT b.Nombre, p.SKU, s.StockActual, s.StockReservado, s.StockActual - ISNULL(s.StockReservado, 0) AS StockDisponible
    FROM StockBodega s
    INNER JOIN Productos p ON p.ProductoId = s.ProductoId
    INNER JOIN Bodegas b ON b.BodegaId = s.BodegaId
) d;

-- 5) Para cada fila de StockBodega, calcula el stock según movimientos (ENTRADA suma, SALIDA resta) y compáralo con StockActual. Muestra bodega, producto, stock registrado, stock calculado, diferencia (registrado - calculado) y un estado 'CUADRA' o 'DESCUADRE'. 
-- Pistas: usa un CASE dentro del SUM. Y cuidado con las filas de StockBodega que no tienen movimientos: ¿qué devuelve un SUM sobre nada? ¿Cómo evitas que ese NULL te oculte un descuadre?
-- StockBodega (BodegaId, ProductoId, StockActual, StockReservado)
-- MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia)
-- PARA CADA FILA DE STOCK BODEGA ES DECIR QUE STOCK BODEGA VA A LA IZQUIERDA, asi que pueden haber stock calculados null

SELECT b.Nombre AS Bodega, p.SKU AS Producto, s.StockActual AS StockRegistrado, ISNULL(m.StockCalculado,0) AS StockCalculado,
    (s.StockActual - ISNULL(m.StockCalculado, 0)) AS Diferencia, 
    (CASE WHEN s.StockActual = ISNULL(m.StockCalculado, 0) THEN 'CUADRA' ELSE 'DESCUADRE' END) AS Estado
FROM StockBodega s 
LEFT JOIN (
    -- Quiero sumar los movimientos de cada bodega y producto segun entrada y salida
    SELECT BodegaId, ProductoId, SUM(CASE WHEN TipoMovimiento = 'SALIDA' THEN - Cantidad ELSE Cantidad END) AS StockCalculado
    FROM MovimientosInventario
    GROUP BY BodegaId, ProductoId
) m ON s.BodegaId = m.BodegaId AND s.ProductoId = m.ProductoId
LEFT JOIN Bodegas b ON b.BodegaId = s.BodegaId
LEFT JOIN Productos p ON p.ProductoId = s.ProductoId

--- practicas (no contar)
SELECT b.Nombre AS Bodega, p.SKU,
       s.StockActual                                     AS StockRegistrado,
       COALESCE(r.StockCalculado, 0)                     AS StockCalculado,
       s.StockActual - COALESCE(r.StockCalculado, 0)     AS Diferencia,
       CASE WHEN s.StockActual = COALESCE(r.StockCalculado, 0)
            THEN 'CUADRA' ELSE 'DESCUADRE' END           AS Estado
FROM StockBodega s
LEFT JOIN (
    SELECT BodegaId, ProductoId,
           SUM(CASE TipoMovimiento WHEN 'ENTRADA' THEN  Cantidad
                                   WHEN 'SALIDA'  THEN -Cantidad
                                   ELSE 0 END) AS StockCalculado
    FROM MovimientosInventario
    GROUP BY BodegaId, ProductoId
) r ON r.BodegaId = s.BodegaId AND r.ProductoId = s.ProductoId
LEFT JOIN Bodegas   b ON b.BodegaId   = s.BodegaId
LEFT JOIN Productos p ON p.ProductoId = s.ProductoId;

SELECT b.BodegaId, b.Nombre, p.ProductoId, p.SKU, s.StockActual, r.StockCalculado, s.StockActual - r.StockCalculado AS diferencia,
    (CASE WHEN s.StockActual = r.StockCalculado THEN 'CUADRA' ELSE 'DESCUADRE' END) AS Estado
FROM (
    -- Quiero sumar  los movimientos, entrada suma, salida resta, para cada producto y bodega
    SELECT ProductoId, BodegaId, SUM(CASE WHEN TipoMovimiento = 'SALIDA' THEN - ISNULL(Cantidad,0) ELSE ISNULL(Cantidad,0) END) AS StockCalculado
    FROM MovimientosInventario
    GROUP BY ProductoId, BodegaId
) r 
INNER JOIN Bodegas b ON b.BodegaId = r.BodegaId
INNER JOIN Productos p ON p.ProductoId = r.ProductoId
INNER JOIN StockBodega s ON s.BodegaId = r.BodegaId AND s.ProductoId = r.ProductoId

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

--------------

-- Ejercicio 6: El ejercicio 5 solo mira lo que existe en StockBodega. Pero un descuadre también puede ser un movimiento sin fila de stock. Reescribe la consulta para que revise todas las combinaciones bodega-producto que existan en cualquiera de las dos tablas, con un estado más fino:
-- 'OK', 'DESCUADRE', 'SOLO EN STOCK' (hay saldo pero ningún movimiento), 'SOLO EN MOVIMIENTOS' (hay movimientos pero ninguna fila de stock)
-- Conceptos: agregar primero (CTE) y después hacer FULL OUTER JOIN por la llave compuesta (BodegaId, ProductoId), con COALESCE en las llaves.
-- Chequeo: 10 filas, y deberías ver los cuatro estados.
-- StockBodega (BodegaId, ProductoId, StockActual, StockReservado)
-- MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia)

--Pueden haber movimientos 

SELECT COALESCE(s.ProductoId, m.ProductoId) AS Producto, COALESCE(s.BodegaId, m.BodegaId) AS Bodega, 
    s.StockActual, m.StockCalculado, ISNULL(s.StockActual,0) - ISNULL(m.StockCalculado,0) AS Diferencia,
    (CASE WHEN s.StockActual IS NULL THEN 'SOLO EN MOVIMIENTOS'
        WHEN m.StockCalculado IS NULL THEN 'SOLO EN STOCK'
        WHEN s.StockActual = m.StockCalculado THEN 'CUADRA'
        ELSE 'DESCUADRE' END) AS Estado
FROM (
    -- Quiero ver los movimientos de cada BodegaId y ProductoId
    SELECT BodegaId, ProductoId, SUM(CASE WHEN TipoMovimiento = 'SALIDA' THEN -Cantidad ELSE Cantidad END) AS StockCalculado
    FROM MovimientosInventario
    GROUP BY BodegaId, ProductoId
) as m 
FULL OUTER JOIN StockBodega s ON m.ProductoId = s.ProductoId AND m.BodegaId = s.BodegaId
ORDER BY COALESCE(s.BodegaId, m.BodegaId), COALESCE(s.ProductoId, m.ProductoId);


WITH Mov AS (
    SELECT BodegaId, ProductoId,
           SUM(CASE TipoMovimiento WHEN 'ENTRADA' THEN  Cantidad
                                   WHEN 'SALIDA'  THEN -Cantidad
                                   ELSE 0 END) AS StockCalculado
    FROM MovimientosInventario
    GROUP BY BodegaId, ProductoId
)
SELECT COALESCE(s.BodegaId,   m.BodegaId)   AS BodegaId,
       COALESCE(s.ProductoId, m.ProductoId) AS ProductoId,
       s.StockActual                        AS StockRegistrado,
       m.StockCalculado,
       COALESCE(s.StockActual, 0) - COALESCE(m.StockCalculado, 0) AS Diferencia,
       CASE
           WHEN m.BodegaId IS NULL                 THEN 'SOLO EN STOCK'
           WHEN s.BodegaId IS NULL                 THEN 'SOLO EN MOVIMIENTOS'
           WHEN s.StockActual = m.StockCalculado   THEN 'OK'
           ELSE 'DESCUADRE'
       END AS Estado
FROM StockBodega s
FULL OUTER JOIN Mov m
       ON m.BodegaId = s.BodegaId AND m.ProductoId = s.ProductoId
ORDER BY BodegaId, ProductoId;

--
-- Ejercicio 7: a) Encuentra los movimientos duplicados (mismos valores de bodega, producto, tipo, cantidad, fecha y referencia). Muestra cuántas veces se repite cada uno y cuántas unidades se están contando de más.
-- b) Encuentra las órdenes de compra en estado RECIBIDA que no tienen ningún movimiento de ENTRADA asociado (el vínculo es OrdenesCompra.NumeroOC = MovimientosInventario.Referencia). Ojo con el contexto de negocio: las OC anteriores al 01-nov-2026 son históricas y sus movimientos no están en la tabla, así que no son un error. ¿Cómo las excluyes?
-- MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia)
-- OrdenesCompra (OrdenCompraId, NumeroOC, ProveedorId, BodegaId, Fecha, Estado)

SELECT BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia, COUNT(*) AS Repeticiones, (COUNT(*) - 1) * Cantidad AS ConteoDeMas
FROM MovimientosInventario
GROUP BY BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia
HAVING COUNT(*) > 1

SELECT oc.OrdenCompraId, oc.NumeroOc, oc.Fecha, oc.Estado
FROM OrdenesCompra oc
WHERE NOT EXISTS( -- TENGO QUE SACAR LAS ORDENES DE COMPRA RECIBIDAS QUE NO TENGAN UN MOVIMIENTO DE ENTRADA ASOCIADO
    -- Obtengo las ordenes con movimiento de entrada registradas en ambas tablas (que calcen)
    SELECT 1
    FROM MovimientosInventario m
    WHERE m.TipoMovimiento = 'ENTRADA' AND oc.NumeroOC = m.Referencia
) AND oc.Estado = 'RECIBIDA' AND oc.Fecha >= '2026-11-01'

