SELECT @@SPID;
USE MiniERP;
GO
ALTER TABLE dbo.StockBodega
ADD CONSTRAINT PK_StockBodega PRIMARY KEY (BodegaId, ProductoId)
GROUP BY BodegaId, ProductoId HAVING COUNT(*) > 1;