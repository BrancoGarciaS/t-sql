USE MiniERP;
GO

DROP TABLE StockBodega;
GO

CREATE TABLE StockBodega (
    BodegaId INT NOT NULL,
    ProductoId INT NOT NULL,
    StockActual INT NOT NULL,
    StockReservado INT NULL,

    PRIMARY KEY (BodegaId, ProductoId)
);
GO

INSERT INTO StockBodega
(BodegaId, ProductoId, StockActual, StockReservado)
VALUES
(1, 1, 85, 10),
(1, 2, 50, NULL),
(1, 3, 200, 20),
(2, 1, 30, 5),
(2, 4, 150, 0);

SELECT * FROM StockBodega;