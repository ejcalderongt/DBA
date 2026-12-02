-- #EJC20261202_HH_PACKING_TEST: fixtures sintéticos, nunca ejecutar contra una base operativa.
IF DB_NAME()<>N'WMS_HH_PACKING_TEST_20261202' THROW 51202,'Solo base aislada de pruebas.',1;
SET XACT_ABORT ON;
IF OBJECT_ID('dbo.empresa') IS NOT NULL THROW 51202,'Fixture ya existe; usar las pruebas sin recrear.',1;
CREATE TABLE dbo.empresa(IdEmpresa int PRIMARY KEY,Nombre nvarchar(100));
CREATE TABLE dbo.bodega(IdBodega int PRIMARY KEY,IdEmpresa int,Codigo nvarchar(30),Nombre nvarchar(100),IdTipoEtiquetaLicencia int,IdSimbologiaLicencia int,ocultar_nombre_etiquetas_impresas bit);
CREATE TABLE dbo.operador(IdOperador int PRIMARY KEY,IdEmpresa int,IdRolOperador int,Activo bit,Nombres nvarchar(50),Apellidos nvarchar(50));
CREATE TABLE dbo.operador_bodega(IdOperador int,IdBodega int,Activo bit);
CREATE TABLE dbo.menu_sistema_op(IdMenuSistemaOP nvarchar(50) PRIMARY KEY,IdTipoTarea int,Nombre nvarchar(50),Nivel int,Padre nvarchar(50),Posicion int);
CREATE TABLE dbo.menu_rol_op(IdMenuSistemaOP nvarchar(50),IdRolOperador int,user_agr nvarchar(50),fec_agr datetime,visible bit,activo bit);
CREATE TABLE dbo.trans_oc_enc(IdOrdenCompraEnc int PRIMARY KEY,IdTipoIngresoOC int,Referencia nvarchar(100));
CREATE TABLE dbo.trans_re_enc(IdRecepcionEnc int PRIMARY KEY,IdBodega int,estado nvarchar(20),fecha_recepcion datetime);
CREATE TABLE dbo.trans_re_det(IdRecepcionEnc int,IdRecepcionDet int PRIMARY KEY,IdProductoBodega int,IdPresentacion int,cantidad_recibida float,codigo_producto nvarchar(50),nombre_producto nvarchar(100),nombre_presentacion nvarchar(50),lote nvarchar(50),fecha_vence datetime,lic_plate nvarchar(50),peso float,fec_agr datetime,IdOrdenCompraEnc int,IdOrdenCompraDet int,No_Linea int,IdProductoTallaColor int);
CREATE TABLE dbo.trans_oc_det_lote(IdOrdenCompraEnc int,IdOrdenCompraDet int,No_linea int,IdProductoBodega int,Lic_Plate nvarchar(50),Lote nvarchar(50),Fecha_vence datetime,IdPresentacion int,IdProductoTallaColor int,licencia_packing nvarchar(100));
CREATE TABLE dbo.producto(IdProducto int PRIMARY KEY,IdTipoEtiqueta int,IdSimbologia int);
CREATE TABLE dbo.producto_bodega(IdProductoBodega int PRIMARY KEY,IdProducto int);
CREATE TABLE dbo.producto_presentacion(IdPresentacion int PRIMARY KEY,IdTipoEtiqueta int,Nombre nvarchar(50));
CREATE TABLE dbo.tipo_etiqueta(IdTipoEtiqueta int PRIMARY KEY,codigo_zpl nvarchar(max),Idclasificacion_etiqueta int);
INSERT dbo.empresa VALUES(1,N'DEMO ETIQUETAS');
INSERT dbo.bodega VALUES(1,1,N'MH05',N'DEMO AISLADA',2,0,0),(2,1,N'MH02',N'OTRA BODEGA',2,0,0);
INSERT dbo.operador VALUES(1,1,2,1,N'PRUEBA',N'UNO'),(2,1,2,1,N'PRUEBA',N'DOS'),(3,1,3,1,N'SIN',N'PERMISO');
INSERT dbo.operador_bodega VALUES(1,1,1),(2,1,1),(3,1,1);
INSERT dbo.menu_sistema_op VALUES(N'1.11',11,N'Empaque',2,N'1',11);
INSERT dbo.trans_oc_enc VALUES(221,17,N'DEMO-221');
INSERT dbo.trans_re_enc VALUES(180,1,N'Cerrado',GETDATE()),(181,1,N'Anulado',GETDATE()),(182,2,N'Cerrado',GETDATE());
INSERT dbo.producto VALUES(1,1,0);
INSERT dbo.producto_bodega VALUES(1,1);
INSERT dbo.producto_presentacion VALUES(1,3,N'FARDO');
INSERT dbo.tipo_etiqueta VALUES
(1,N'^XA^FO20,20^A0N,24,24^FD{0}^FS^FO20,60^BQN,2,5^FDLA,{3}^FS^XZ',1),
(2,N'^XA^FO20,20^A0N,24,24^FD{2}^FS^FO20,60^BQN,2,5^FDLA,{3}^FS^FO20,200^FD{10}^FS^XZ',2),
(3,N'^XA^FO20,20^A0N,24,24^FD{7}^FS^FO20,60^BQN,2,5^FDLA,{3}^FS^XZ',2);
;WITH n AS(SELECT TOP(100) ROW_NUMBER() OVER(ORDER BY (SELECT NULL)) n FROM sys.all_objects)
INSERT dbo.trans_re_det
SELECT 180,n,1,1,10,N'PT366',N'PRODUCTO DEMO',N'FARDO',N'L-DEMO','20271201',N'K'+RIGHT(N'00000000'+CONVERT(nvarchar(10),n),8),0,GETDATE(),221,n,n,0 FROM n;
INSERT dbo.trans_oc_det_lote
SELECT IdOrdenCompraEnc,IdOrdenCompraDet,No_Linea,IdProductoBodega,lic_plate,lote,fecha_vence,IdPresentacion,IdProductoTallaColor,N'KL500'+RIGHT(N'000000'+CONVERT(nvarchar(10),IdRecepcionDet),6) FROM dbo.trans_re_det;
-- Dos LP de producto dentro del primer packing, y un registro histórico conocido.
INSERT dbo.trans_re_det SELECT 180,101,1,1,5,N'PT366',N'SEGUNDO LOTE',N'FARDO',N'L-OTRO','20271202',N'K00000101',0,GETDATE(),221,101,101,0;
INSERT dbo.trans_oc_det_lote SELECT IdOrdenCompraEnc,IdOrdenCompraDet,No_Linea,IdProductoBodega,lic_plate,lote,fecha_vence,IdPresentacion,IdProductoTallaColor,N'KL500000001' FROM dbo.trans_re_det WHERE IdRecepcionDet=101;
UPDATE dbo.trans_re_det SET fec_agr=DATEADD(day,-30,GETDATE()) WHERE IdRecepcionDet=100;
