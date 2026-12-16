-- Enunciado: crea dbo.usp_ConsultarStock con los parámetros opcionales @ProductoId y @BodegaId. Debe devolver, desde vw_StockDisponible, bodega, producto, SKU, stock actual, reservado y disponible. Si no pasas parámetros devuelve todo, y si pasas alguno filtra.
-- Chequeo: sin parámetros, 9 filas. Con @BodegaId = 1, 5 filas. Con @ProductoId = 7, 2 filas. Con @ProductoId = 1, @BodegaId = 2, 1 fila (30 / 5 / 25).USE MiniERP;
GO
CREATE OR ALTER PROCEDURE dbo.usp_ConsultarStock
    @ProductoId INT = NULL, -- Uno de los dos puede ser nulo
    @BodegaId INT = NULL
AS BEGIN SET NOCOUNT ON; -- Evita mensaje de filas afectadas
SELECT BodegaId, BodegaNombre, ProductoId, ProductoNombre, StockActual, StockReservado, StockDisponible
FROM vw_StockDisponible
WHERE (@ProductoId IS NULL OR ProductoId = @ProductoId) AND -- Si No es NULL se compara el id del producto
    (@BodegaId IS NULL OR BodegaId = @BodegaId)
ORDER BY BodegaId, ProductoId;
END;
GO

EXEC dbo.usp_ConsultarStock; -- Para todas las bodegas y productos

EXEC dbo.usp_ConsultarStock @BodegaId = 1;

EXEC dbo.usp_ConsultarStock @ProductoId = 7;

EXEC dbo.usp_ConsultarStock @ProductoId = 1, @BodegaId = 2;


-- Enunciado: crea dbo.usp_ObtenerStockDisponible(@BodegaId, @ProductoId, @Disponible OUTPUT). Debe devolver en @Disponible el stock disponible (actual − reservado, con NULL tratado como 0) y retornar 0 si la combinación existe o 1 si no existe (en ese caso @Disponible queda NULL). Pruébalo desde un bloque que lea ambos valores.

CREATE OR ALTER PROCEDURE dbo.usp_ObtenerStockDisponible
    @BodegaId INT, @ProductoId INT, @Disponible INT OUTPUT
AS BEGIN
    SET NOCOUNT ON;
    SET @Disponible = NULL;
    SELECT @Disponible =  StockActual - ISNULL(StockReservado, 0)
    FROM StockBodega
    WHERE ProductoId = @ProductoId AND BodegaId = @BodegaId;

    IF @Disponible IS NULL RETURN 1; -- SI LA COMBINACIÓN NO EXISTE
    RETURN 0; -- SINO RETORNA 0
END;
GO

-- D para obtener el stock disponible y rc para ver si existe la combinación o no
DECLARE @d INT, @rc INT;
-- combinaciones Bodega Producto (1,1) (1,8) (3,1)
EXEC @rc = dbo.usp_ObtenerStockDisponible @BodegaId = 1, @ProductoId = 1, @Disponible = @d OUTPUT;
SELECT @rc AS CodigoRetorno, @d AS Disponible;   -- 0, 75

EXEC @rc = dbo.usp_ObtenerStockDisponible @BodegaId = 1, @ProductoId = 8, @Disponible = @d OUTPUT;
SELECT @rc AS CodigoRetorno, @d AS Disponible; --

EXEC @rc = dbo.usp_ObtenerStockDisponible @BodegaId = 3, @ProductoId = 1, @Disponible = @d OUTPUT;
SELECT @rc AS CodigoRetorno, @d AS Disponible; --

-- 4) Enunciado: crea dbo.usp_RegistrarSalida(@BodegaId, @ProductoId, @Cantidad, @Referencia, @MovimientoId OUTPUT).
-- Antes de tocar datos, valida y lanza error con número y mensaje claro (empezando en 50001) en estos casos: cantidad nula o ≤ 0, referencia vacía, producto inexistente o inactivo, bodega inexistente, producto sin fila de stock en esa bodega, y stock disponible menor a lo solicitado (el mensaje debe indicar disponible y solicitado).
-- Si todo está bien, dentro de una transacción: descuenta el StockActual, inserta el movimiento SALIDA y devuelve el nuevo id. El descuento debe ser un UPDATE que vuelva a comprobar el stock en su propio WHERE, y si no afectó filas debe lanzar error.
-- Cómo probar sin que un error corte todo: envuelve cada llamada así y mira el error:
-- MovimientosInventario (BodegaId, ProductoId, TipoMovimiento, Cantidad, Fecha, Referencia)

CREATE OR ALTER PROCEDURE dbo.usp_RegistrarSalida
    @BodegaId INT, @ProductoId INT, @Cantidad INT, @Referencia VARCHAR(50), @MovimientoId INT OUTPUT
AS BEGIN SET NOCOUNT ON;
    SET XACT_ABORT ON; -- PARA LOS ERRORES
    -- Referencia vacía
    DECLARE @Disponible INT, @Msg NVARCHAR(200);

    IF @Cantidad IS NULL OR @Cantidad <= 0
        THROW 50001, 'La cantidad debe ser mayor a cero.', 1;




SELECT 