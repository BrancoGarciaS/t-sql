-- CTE (WITH): le pones nombre a una consulta y la usas después como si fuera una tabla. Sirve para ordenar consultas largas y para reutilizar un mismo resultado varias veces.
-- WITH MiCTE AS (SELECT ... FROM ...) SELECT * FROM MiCTE;
-- Solo existe para la sentencia que viene justo después. Si la sentencia anterior no termina en ;, WITH da error, por eso mucha gente escribe ;WITH.
-- Subconsulta escalar: un SELECT entre paréntesis que devuelve un solo valor y se usa como un número: WHERE Costo > (SELECT AVG(Costo) FROM ...).
-- AVG(col): promedio, ignorando los NULL.
------------------------------------------------------------------------------------------
-- EJERCICIO 1: Enunciado: muestra los productos activos cuyo costo unitario es mayor al promedio de costo de los productos activos. Define "productos activos" una sola vez en una CTE y úsala dos veces: para la lista y para calcular el promedio.
-- Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo)
USE MiniERP;
GO
WITH Activos AS (
    SELECT *
    FROM Productos
    WHERE Activo = 1
)

SELECT ProductoId, SKU, Nombre, CostoUnitario, (SELECT AVG(CostoUnitario) FROM Activos) AS Promedio
FROM Activos
WHERE CostoUnitario > (SELECT AVG(CostoUnitario) FROM Activos);

--------------------------------------------------------------------------------------------
-- EJERCICIO 2: Enunciado: para cada combinación bodega-producto, muestra su movimiento más reciente (MovimientoId, bodega, producto, tipo, cantidad, fecha, referencia).
-- Función nueva: ROW_NUMBER() OVER (PARTITION BY ... ORDER BY ...). Numera las filas 1, 2, 3... sin colapsarlas (a diferencia de GROUP BY).
-- PARTITION BY = "reinicia el contador en cada grupo".         ORDER BY (dentro del OVER) = "en qué orden se numera".
-- Ejemplo: ROW_NUMBER() OVER (PARTITION BY ProductoId ORDER BY Fecha DESC) le da 1 al movimiento más reciente de cada producto.
-- Regla importante: no puedes poner una función de ventana en el WHERE, porque SQL ejecuta WHERE antes de calcularlas. El orden lógico es FROM → WHERE → GROUP BY → HAVING → SELECT (ventanas) → ORDER BY. Por eso se calcula en una CTE y se filtra afuera (WHERE rn = 1).
-- Si dos filas empatan en el ORDER BY, el número se asigna arbitrariamente. Agrega una columna desempate (por ejemplo MovimientoId).
-- MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia)

WITH ProductosEnumerados AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY BodegaId, ProductoId ORDER BY Fecha DESC) AS Orden -- MUESTRA EL MÁS ACTUAL
    FROM MovimientosInventario
)
SELECT MovimientoId, BodegaId AS Bodega, ProductoId AS Producto, TipoMovimiento, Cantidad, Fecha, Referencia
FROM ProductosEnumerados
WHERE Orden = 1

---------------------------------------------------------------
-- Ejercicio 3
-- Enunciado: calcula el valor de inventario por producto (StockActual × CostoUnitario, sumado en todas las bodegas). Muestra SKU, nombre, valor, porcentaje del total (2 decimales) y ranking (1 = el de mayor valor). Considera solo productos que tengan filas en StockBodega.
-- StockBodega (BodegaId, ProductoId, StockActual, StockReservado)
-- Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo)

-- Vallor de inventario por producto
WITH InventarioPorProducto AS (SELECT s.ProductoId, p.SKU, p.Nombre, SUM(StockActual * CostoUnitario) AS ValorInventario
FROM StockBodega s
INNER JOIN Productos p ON p.ProductoId = s.ProductoId
GROUP BY s.ProductoId, p.SKU, p.Nombre)

-- Ahora lo rankeo, over hace que no se junten las filas
SELECT ProductoId, SKU, Nombre, CAST(100 * ValorInventario / SUM(ValorInventario) OVER() AS DECIMAL(5,2)) AS Porcentaje,
    RANK () OVER (ORDER BY ValorInventario DESC) AS Ranking
FROM InventarioPorProducto
ORDER BY Ranking;

----------------------------------------------
-- Ejercicio 4: Función nueva: suma acumulada con SUM() OVER (PARTITION BY ... ORDER BY ... ROWS UNBOUNDED PRECEDING)
-- Al agregar ORDER BY dentro del OVER, la suma se vuelve acumulada: cada fila suma todas las anteriores de su grupo más ella misma. Eso es un kardex. ROWS UNBOUNDED PRECEDING significa "desde la primera fila del grupo hasta la actual" 
-- Trampa: si omites ROWS, SQL Server usa RANGE por defecto, y con RANGE las filas que empatan en el ORDER BY reciben el mismo saldo. Tienes un caso real: los dos movimientos NV-109 tienen exactamente la misma fecha. Siempre usa ROWS y un desempate único (MovimientoId) en el ORDER BY.
-- Enunciado: arma el kardex de todos los movimientos: bodega, producto, MovimientoId, fecha, referencia, tipo, cantidad, cantidad con signo (+ entrada, − salida) y saldo acumulado por bodega y producto, ordenado cronológicamente.
-- MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia)

-- Primero saco los movimientos
WITH Cantidades AS 
    (
        SELECT *,
        (CASE WHEN TipoMovimiento = 'SALIDA' THEN -Cantidad ELSE Cantidad END) AS CantidadConSigno
        FROM MovimientosInventario
    )

SELECT *, SUM(CantidadConSigno)
        OVER (PARTITION BY BodegaId, ProductoId
        ORDER BY Fecha, MovimientoId ROWS UNBOUNDED PRECEDING) AS SaldoAcumulado
FROM Cantidades;

--------------------
-- Ejercicio 5: Enunciado: con OrdenesCompraDetalle y OrdenesCompra, muestra el historial de compras por producto (solo líneas con CantidadRecibida > 0, porque lo pendiente aún no es una compra real): producto, NumeroOC, fecha, costo, costo de la compra anterior, variación en pesos y variación porcentual. La primera compra de cada producto debe mostrar NULL como anterior.
-- OrdenesCompra (OrdenCompraId, NumeroOC, ProveedorId, BodegaId, Fecha, Estado)
-- OrdenesCompraDetalle (OrdenCompraId, Linea, ProductoId, CantidadPedida, CantidadRecibida, CostoUnitario)

WITH CostosAnteriores AS (
    SELECT d.ProductoId, o.NumeroOC, o.Fecha, d.CostoUnitario,
        LAG(d.CostoUnitario, 1, NULL) OVER (PARTITION BY d.ProductoId ORDER BY o.Fecha) AS CostoCompraAnterior
    FROM OrdenesCompraDetalle d
    INNER JOIN OrdenesCompra o ON d.OrdenCompraId = o.OrdenCompraId
    WHERE d.CantidadRecibida > 0
)
-- variacion porcentual: 100 * (costo - costo anterior)/ costoanterior
SELECT *, CostoUnitario - CostoCompraAnterior AS VariacionPesos, 
    CAST(
        100 * (CostoUnitario -CostoCompraAnterior) / NULLIF(CostoCompraAnterior,0) 
        AS DECIMAL(5, 2))
    AS VariacionPorcentual-- para que no haya división por 0
FROM CostosAnteriores
ORDER BY ProductoId, Fecha

----------------------
-- Ejercicio 6: Enunciado: para cada producto (incluidos los que nunca se compraron) muestra SKU, nombre, costo en Productos, costo de la compra más reciente (la OC más reciente con CantidadRecibida > 0), la diferencia y un estado: 'OK', 'DESFASE' (si difieren) o 'SIN COMPRAS'. Es una consulta real de ERP: detecta maestros de costos desactualizados.

-- Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo)
-- OrdenesCompra (OrdenCompraId, NumeroOC, ProveedorId, BodegaId, Fecha, Estado)
-- OrdenesCompraDetalle (OrdenCompraId, Linea, ProductoId, CantidadPedida, CantidadRecibida, CostoUnitario)


-----------
-- Ejercicio 7: 
-- Enunciado:
-- a) Con ROW_NUMBER, marca los movimientos que son copias repetidas (mismos bodega, producto, tipo, cantidad, fecha y referencia) y muestra solo las copias sobrantes, dejando fuera el original.
-- b) Escribe el DELETE que las elimina, dentro de BEGIN TRAN. Muestra @@ROWCOUNT y el total de filas restantes, y termina con ROLLBACK para conservar los datos de los siguientes módulos.

---
-- Respuesta ejercicio 6


WITH Compras AS (
    SELECT d.ProductoId, d.CostoUnitario AS CostoCompra,
           ROW_NUMBER() OVER (PARTITION BY d.ProductoId
                              ORDER BY oc.Fecha DESC, oc.OrdenCompraId DESC) AS rn
    FROM OrdenesCompraDetalle d
    INNER JOIN OrdenesCompra oc ON oc.OrdenCompraId = d.OrdenCompraId
    WHERE d.CantidadRecibida > 0
)
SELECT p.ProductoId, p.SKU, p.Nombre,
       p.CostoUnitario                  AS CostoMaestro,
       c.CostoCompra                    AS UltimoCostoCompra,
       p.CostoUnitario - c.CostoCompra  AS Diferencia,
       CASE WHEN c.ProductoId IS NULL                THEN 'SIN COMPRAS'
            WHEN p.CostoUnitario = c.CostoCompra     THEN 'OK'
            ELSE 'DESFASE' END          AS Estado
FROM Productos p
LEFT JOIN Compras c ON c.ProductoId = p.ProductoId AND c.rn = 1
ORDER BY p.ProductoId;


--------------
-- Respuesta ejercicio 7: 
WITH Numerados AS (
    SELECT MovimientoId, BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia,
           ROW_NUMBER() OVER (
               PARTITION BY BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia
               ORDER BY MovimientoId
           ) AS rn
    FROM MovimientosInventario
)
SELECT *
FROM Numerados
WHERE rn > 1;