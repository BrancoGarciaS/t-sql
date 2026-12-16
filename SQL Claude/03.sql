-- Conceptos nuevos

-- Vista (VIEW): una consulta guardada con nombre. No almacena datos: cada vez que la consultas, SQL Server ejecuta la consulta que contiene. Sirve para reutilizar lógica, esconder JOINs complejos y darle al backend una "tabla limpia" para hacer SELECT.
-- CREATE OR ALTER: crea el objeto si no existe o lo reemplaza si existe (SQL Server 2016 SP1 o superior). Sirve igual para vistas, funciones, SPs y triggers.
-- GO: no es T-SQL, es una instrucción del editor que separa "lotes" de ejecución. CREATE VIEW, CREATE FUNCTION y CREATE PROCEDURE deben ser la primera sentencia de su lote, por eso se escribe GO antes y después. Dos reglas de las vistas: no admiten ORDER BY (se ordena al consultarla), y conviene evitar SELECT * dentro de ellas, porque la lista de columnas se "congela" al crearla. Si después agregan una columna a la tabla, la vista no la muestra hasta refrescarla (sp_refreshview).
-- Enunciado: crea la vista dbo.vw_StockDisponible con: BodegaId, Bodega (nombre), ProductoId, SKU, Producto (nombre), StockActual, StockReservado (con NULL convertido a 0), StockDisponible y ValorInventario (StockActual × CostoUnitario). Luego, consultando la vista:
-- a) lista las filas con disponible menor a 50
-- b) calcula el valor de inventario total por bodega

-- Proveedores (ProveedorId, Nombre, Pais, Activo)
-- Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo)
-- OrdenesCompra (OrdenCompraId, NumeroOC, ProveedorId, BodegaId, Fecha, Estado)
-- OrdenesCompraDetalle (OrdenCompraId, Linea, ProductoId, CantidadPedida, CantidadRecibida, CostoUnitario)
-- MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia)
-- StockBodega (BodegaId, ProductoId, StockActual, StockReservado)
USE MiniERP;
GO

CREATE OR ALTER VIEW dbo.vw_StockDisponible
AS
SELECT s.BodegaId, b.Nombre AS BodegaNombre, p.ProductoId, p.SKU, p.Nombre AS ProductoNombre,
    s.StockActual, ISNULL(s.StockReservado,0) AS StockReservado, s.StockActual - ISNULL(s.StockReservado, 0) AS StockDisponible, 
    s.StockActual * p.CostoUnitario AS ValorInventario
FROM StockBodega s
INNER JOIN Bodegas b ON b.BodegaId = s.BodegaId
INNER JOIN Productos p ON p.ProductoId = s.ProductoId
GO

SELECT *
FROM dbo.vw_StockDisponible
WHERE StockDisponible < 50;

SELECT BodegaId, SUM(ValorInventario) AS InventarioTotal
FROM dbo.vw_StockDisponible
GROUP BY BodegaId;
--------------

-- Ejercicio 2: Enunciado:
-- a) Convierte tu consulta de cuadratura con FULL OUTER JOIN (Módulo 1, ejercicio 6) en la vista dbo.vw_CuadraturaStock.
-- b) Consulta la vista para ver solo lo que no está OK, y también para contar cuántas filas hay por estado.
-- c) Prueba agregar un ORDER BY dentro de la vista y lee el error.
-- d) Usa sp_helptext para ver el código de la vista que acabas de crear.

CREATE OR ALTER VIEW dbo.vw_CuadraturaStock
AS
WITH Movimientos AS (
    SELECT BodegaId, ProductoId, SUM(CASE WHEN TipoMovimiento = 'SALIDA' THEN -Cantidad ELSE Cantidad END) AS StockCalculado
    FROM MovimientosInventario
    GROUP BY BodegaId, ProductoId
)
SELECT COALESCE(s.ProductoId, m.ProductoId) AS Producto, COALESCE(s.BodegaId, m.BodegaId) AS Bodega, 
    s.StockActual, m.StockCalculado, ISNULL(s.StockActual,0) - ISNULL(m.StockCalculado,0) AS Diferencia,
    (CASE WHEN s.StockActual IS NULL THEN 'SOLO EN MOVIMIENTOS'
        WHEN m.StockCalculado IS NULL THEN 'SOLO EN STOCK'
        WHEN s.StockActual = m.StockCalculado THEN 'OK'
        ELSE 'DESCUADRE' END) AS Estado
FROM Movimientos m 
FULL OUTER JOIN StockBodega s ON m.ProductoId = s.ProductoId AND m.BodegaId = s.BodegaId;

GO

-- B) Solo lo que no está OK
SELECT *
FROM dbo.vw_CuadraturaStock
WHERE Estado <> 'OK'
ORDER BY Producto, Bodega;

-- B) Por estado
Select Estado, COUNT(*) AS NumeroCasos
FROM dbo.vw_CuadraturaStock
GROUP BY Estado;

-- B) AMBAS EN UNA TABLA
SELECT *, COUNT(*) OVER (PARTITION BY Estado) AS NumeroCasos 
FROM dbo.vw_CuadraturaStock

-- c) c) Prueba agregar un ORDER BY dentro de la vista y lee el error.

-- d) Usa sp_helptext para ver el código de la vista que acabas de crear.
EXEC sp_helptext 'dbo.vw_CuadraturaStock';

---------------------------------
-- Ejercicio 3:
-- Función escalar (UDF): recibe parámetros y devuelve un solo valor. Estructura: CREATE FUNCTION nombre (@param tipo) RETURNS tipo AS BEGIN ... RETURN valor; END. Al llamarla hay que usar el prefijo de esquema: dbo.fn_Nombre(...).
-- DECLARE @x tipo y SELECT @x = columna FROM ...: declaras una variable y le asignas el resultado de una consulta.
-- SET STATISTICS TIME ON: hace que la pestaña Mensajes muestre el tiempo de CPU y el tiempo total de cada consulta. Es la forma de medir antes y después.
-- Compatibilidad e inlining: desde SQL Server 2019, el motor puede "incrustar" automáticamente algunas funciones escalares dentro de la consulta, y eso disimula el problema. Revisa tu versión con SELECT compatibility_level FROM sys.databases WHERE name = 'MiniERP'; (150 o más = 2019+). Para ver el comportamiento clásico se usa el hint OPTION (USE HINT('DISABLE_TSQL_SCALAR_UDF_INLINING')). Si te da error de hint inválido, tu versión es anterior y ya verás el problema directamente.
-- a) Crea dbo.fn_NombreProducto(@ProductoId INT), que devuelve el nombre del producto, o 'DESCONOCIDO' si no existe.

CREATE OR ALTER FUNCTION dbo.fn_NombreProducto (@ProductoId INT)
RETURNS VARCHAR(100)
AS
BEGIN
    DECLARE @Nombre VARCHAR(100);
    SELECT @Nombre = Nombre
    FROM Productos
    WHERE ProductoId = @ProductoId;
    RETURN ISNULL(@Nombre, 'DESCONOCIDO');
END;
GO
-- b) Sobre MovimientosHistoricos (500.000 filas), cuenta las filas cuyo producto se llama 'Taladro%' de tres formas: (A) con la función en el WHERE, (B) con JOIN a Productos, (C) como A pero con el hint que desactiva el inlining. Mide con SET STATISTICS TIME ON.
-- dbo.MovimientosHistoricos (MovimientoId, BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia 
SET STATISTICS TIME ON;

SELECT COUNT(*) AS Total
FROM MovimientosHistoricos
WHERE dbo.fn_NombreProducto(ProductoId) LIKE 'Taladro%'

-- JOIN
SELECT COUNT(*) AS Total
FROM MovimientosHistoricos m
INNER JOIN Productos p ON p.ProductoId = m.ProductoId
WHERE p.Nombre LIKE 'Taladro%'

-- C) como A, sin inlining (SQL Server 2019+)
SELECT COUNT(*) AS Total
FROM dbo.MovimientosHistoricos
WHERE dbo.fn_NombreProducto(ProductoId) LIKE 'Taladro%'
OPTION (USE HINT('DISABLE_TSQL_SCALAR_UDF_INLINING'));

SET STATISTICS TIME OFF;


------------------
-- Ejercicio 4 (medio): Función de tabla en línea (inline TVF)
-- Inline Table-Valued Function (iTVF): una función que devuelve una tabla y cuyo cuerpo es un solo SELECT. Es como una vista con parámetros. Estructura: RETURNS TABLE AS RETURN (SELECT ...).
-- Por qué es buena: el optimizador la "expande" dentro de la consulta que la llama, como si hubieras escrito el SELECT ahí. No hay llamadas fila por fila ni cajas negras.
-- CROSS APPLY con funciones: la forma de llamar una función de tabla una vez por cada fila de otra tabla, pasándole un valor de esa fila: FROM Productos p CROSS APPLY dbo.fn(p.ProductoId) k.
-- Un ORDER BY no va dentro de la función; se ordena afuera, al consumirla.

-- Enunciado:
-- a) Crea dbo.fn_KardexProducto(@ProductoId INT), que devuelva el kardex del producto: BodegaId, MovimientoId, Fecha, Referencia, TipoMovimiento, Cantidad, CantidadConSigno y SaldoAcumulado (por bodega, con ROWS UNBOUNDED PRECEDING, como en el Módulo 2).
-- b) Llámala para el producto 7.
--c) Llámala con CROSS APPLY para los productos 1 y 7 de una sola vez, mostrando también SKU y nombre.
-- Chequeo: (b) 8 filas; la bodega 1 termina en saldo 370 y la bodega 3 en 150. (c) 12 filas.
-- MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia)
-- StockBodega (BodegaId, ProductoId, StockActual, StockReservado)

CREATE OR ALTER FUNCTION dbo.fn_KardexProducto(@ProductoId INT)
RETURNS TABLE AS RETURN(
    -- Segundo: Una vez que tengo las cantidades con signo las sumo por bodega para obtener  el saldo acumulado
    SELECT cs.*, SUM(CantidadConSigno) OVER (PARTITION BY cs.BodegaId ORDER BY cs.Fecha ROWS UNBOUNDED PRECEDING) AS SaldoAcumulado
    FROM (
        -- Primero obtengo las cantidades con signo
        SELECT BodegaId, ProductoId, MovimientoId, Fecha, Referencia, TipoMovimiento, Cantidad,
            CASE WHEN TipoMovimiento = 'SALIDA' THEN -Cantidad ELSE Cantidad END AS CantidadConSigno
        FROM MovimientosInventario
        WHERE ProductoId = @ProductoId
    ) cs
);
GO

-- b
SELECT *
FROM dbo.fn_KardexProducto(7)
ORDER BY Fecha, BodegaId;

-- c
SELECT p.SKU, p.Nombre, c.*
FROM Productos p 
-- Aplico la función de obtener el kardex del producto para cada producto
CROSS APPLY dbo.fn_KardexProducto(p.ProductoId) c
WHERE p.ProductoId IN (4,7)
ORDER BY c.Fecha DESC, p.ProductoId, c.BodegaId, c.MovimientoId;



CREATE OR ALTER FUNCTION dbo.fn_KardexProducto2(@ProductoId INT)
RETURNS TABLE AS RETURN(
    SELECT cs.MovimientoId, cs.BodegaId, cs.ProductoId, cs.TipoMovimiento, cs.Cantidad, cs.Fecha,
        SUM(cs.CantidadConSigno) OVER(PARTITION BY cs.BodegaId ORDER BY cs.Fecha, cs.MovimientoId
        ROWS UNBOUNDED PRECEDING) AS SaldoAcumulado
    FROM (
        -- Tengo que calcular la cantidad con signo
        SELECT m.MovimientoId, m.BodegaId, m.ProductoId, m.TipoMovimiento, m.Cantidad, m.Fecha,
            CASE WHEN m.TipoMovimiento = 'SALIDA' THEN -m.Cantidad ELSE m.Cantidad END AS CantidadConSigno
        FROM MovimientosInventario m
        WHERE m.ProductoId = @ProductoId
    ) cs
);
GO
--
-- b) un producto
SELECT *
FROM dbo.fn_KardexProducto(7)
ORDER BY BodegaId, Fecha;

-- c) Llámala con CROSS APPLY para los productos 1 y 7 de una sola vez, mostrando también SKU y nombre.
-- c) varios productos
SELECT p.SKU, p.Nombre, k.*
FROM dbo.Productos p
CROSS APPLY dbo.fn_KardexProducto(p.ProductoId) k
WHERE p.ProductoId IN (1, 7)
ORDER BY p.ProductoId, k.BodegaId, k.Fecha, k.MovimientoId;


--- Ejercicio 5:
-- a) Explica en voz alta qué hace, qué decisiones de negocio esconde y qué riesgos ves.
-- b) Crea dbo.vw_RotacionInventario, que entregue lo mismo (ProductoId, SKU, Nombre, Salidas, StockTotal, Rotacion) para todos los productos en una sola consulta, sin funciones.
-- c) Compara los resultados de la vista contra la función para los productos 1 y 7.
-- d) Pregunta de criterio: ¿cuál sería la rotación del producto 7 si no existiera el movimiento duplicado NV-109?
-- Tabla heredada
CREATE OR ALTER FUNCTION dbo.fn_RotacionLegacy (@ProductoId INT)
RETURNS @Resultado TABLE (
    ProductoId INT,
    Salidas    INT,
    StockTotal INT,
    Rotacion   DECIMAL(10,2)
)
AS
BEGIN
    DECLARE @Salidas INT, @Stock INT;
    -- Devuelve las cantidad de unidades de los movimientos de salida de un producto (id ingresado)
    SELECT @Salidas = SUM(Cantidad)
    FROM dbo.MovimientosInventario
    WHERE ProductoId = @ProductoId
      AND TipoMovimiento = 'SALIDA';
    -- Suma el Stock Actual de cada producto en todas las bodegas
    SELECT @Stock = SUM(StockActual)
    FROM dbo.StockBodega
    WHERE ProductoId = @ProductoId;
    -- Al resultado final le agrega a la tabla el id del producto, la cantidad de movimientos de salida del producto, 
    -- El stock actual de ese producto en las bodegas y la rotación calculada como movimientos de salida dividido por el stock actual
    INSERT INTO @Resultado (ProductoId, Salidas, StockTotal, Rotacion)
    SELECT @ProductoId,
           ISNULL(@Salidas, 0),
           ISNULL(@Stock, 0),
           CASE WHEN ISNULL(@Stock, 0) = 0 THEN NULL
                ELSE CAST(ISNULL(@Salidas, 0) AS DECIMAL(10,2)) / @Stock END;

    RETURN;
END;
GO

-- a) Calcula de manera separada a través del ID del producto ingresado por el usuario, la cantidad de ese producto (de los movimientos de salida), el stock actual de todos los registros de ese producto en la bodega y las rotaciones de ese producto (movimientos de salida / stock actual)

-- b) Crea dbo.vw_RotacionInventario, que entregue lo mismo (ProductoId, SKU, Nombre, Salidas, StockTotal, Rotacion) para todos los productos en una sola consulta, sin funciones.
-- Productos (ProductoId, SKU, Nombre, CostoUnitario, Activo)
-- MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia)
-- StockBodega (BodegaId, ProductoId, StockActual, StockReservado)

CREATE OR ALTER VIEW dbo.vw_RotacionInventario
AS
WITH SalidasPorProducto AS (
    -- Calcular salidas de cada producto
    SELECT ProductoId, SUM(Cantidad) AS Salidas
    FROM MovimientosInventario
    WHERE TipoMovimiento = 'SALIDA'
    GROUP BY ProductoId
),
StockTotalProducto AS (
    -- Calcular el stock total de cada producto
    SELECT ProductoId, SUM(StockActual) AS StockTotal
    FROM StockBodega
    GROUP BY ProductoId
) -- Rotaciones: Salidas / Stock Total
SELECT p.ProductoId, p.SKU, p.Nombre, ISNULL(m.Salidas, 0) AS Salidas, ISNULL(s.StockTotal, 0) AS StockTotal,
    -- si stock total es igual a 0, se convierte en NULL con NULLIF, para evitar división por 0
    CAST(1.0 * ISNULL(m.Salidas, 0) / NULLIF(s.StockTotal, 0) AS DECIMAL(10,2)) AS Rotacion

FROM Productos p
LEFT JOIN SalidasPorProducto m ON p.ProductoId = m.ProductoId
LEFT JOIN StockTotalProducto s ON p.ProductoId = s.ProductoId;
GO


-- c) Compara los resultados de la vista contra la función para los productos 1 y 7.
SELECT *
FROM dbo.fn_RotacionLegacy(1);
SELECT *
FROM dbo.fn_RotacionLegacy(7);

SELECT *
FROM dbo.vw_RotacionInventario
WHERE ProductoId IN (1,7);

-- Las salidas del producto 7 serían 480 − 80 = 400, y la rotación 400 / 520 = 0,77 en vez de 0,92. Un dato duplicado cambió un indicador de gestión en 20%. Esto es exactamente lo que busca la oferta: "hay que poder rastrear por qué un indicador se mueve de cierta forma". La causa raíz del indicador raro no estaba en la fórmula, estaba en los datos.