-- #EJC20261202_HH_PACKING_ETIQUETAS: auditoría independiente; recepción/stock no se escriben.
SET XACT_ABORT ON;
SET NOCOUNT ON;
IF DB_NAME() <> N'TOMWMS_MHS_DEV' AND NOT(DB_NAME()=N'TOMWMS_APROFAM_PRD' AND LOWER(CONVERT(nvarchar(128),SERVERPROPERTY('MachineName')))=N'prograx')
    THROW 51202, 'Destino autorizado: MHS DEV o demo APROFAM local.', 1;
IF COL_LENGTH('dbo.trans_oc_det_lote','licencia_packing') IS NULL
    THROW 51202, 'Falta trazabilidad packing tipo 17; no se puede inferir el contenido.', 1;
BEGIN TRY
BEGIN TRANSACTION;
IF OBJECT_ID('dbo.hh_packing_etiqueta_config','U') IS NULL
CREATE TABLE dbo.hh_packing_etiqueta_config (
    IdBodega int NOT NULL PRIMARY KEY, FechaInicio datetime NOT NULL DEFAULT(GETDATE()),
    Activo bit NOT NULL DEFAULT(1), ModoLicencia int NOT NULL DEFAULT(1),
    CONSTRAINT CK_hh_pack_modo CHECK(ModoLicencia IN (1,2))
);
IF OBJECT_ID('dbo.trans_packing_etiqueta_intento','U') IS NULL
CREATE TABLE dbo.trans_packing_etiqueta_intento (
    IdIntento uniqueidentifier NOT NULL PRIMARY KEY, IdEmpresa int NOT NULL,
    IdBodega int NOT NULL, IdOperador int NOT NULL, Host nvarchar(100) NOT NULL,
    Impresora nvarchar(40) NOT NULL DEFAULT(''),
    IdRecepcionEnc int NOT NULL, LicenciaPacking nvarchar(100) NOT NULL,
    Estado varchar(20) NOT NULL, Creado datetime2 NOT NULL DEFAULT(SYSUTCDATETIME()),
    Actualizado datetime2 NOT NULL DEFAULT(SYSUTCDATETIME()),
    Error nvarchar(300) NOT NULL DEFAULT(''), Reimpresion bit NOT NULL,
    CONSTRAINT CK_hh_pack_estado CHECK(Estado IN ('PREPARADO','ENVIANDO','ENVIADO','PARCIAL','CONFIRMADO','CANCELADO'))
);
IF COL_LENGTH('dbo.trans_packing_etiqueta_intento','Impresora') IS NULL
    ALTER TABLE dbo.trans_packing_etiqueta_intento ADD Impresora nvarchar(40) NOT NULL CONSTRAINT DF_hh_pack_impresora DEFAULT('');
IF OBJECT_ID('dbo.trans_packing_etiqueta_det','U') IS NULL
BEGIN
CREATE TABLE dbo.trans_packing_etiqueta_det (
    IdIntento uniqueidentifier NOT NULL REFERENCES dbo.trans_packing_etiqueta_intento(IdIntento),
    IdRecepcionEnc int NOT NULL, IdRecepcionDet int NOT NULL, Tipo varchar(20) NOT NULL,
    Copias int NOT NULL, Enviadas int NOT NULL DEFAULT(0), Confirmadas int NOT NULL DEFAULT(0),
    Zpl nvarchar(max) NOT NULL, Huella varchar(64) NOT NULL, Activo bit NOT NULL DEFAULT(1),
    CONSTRAINT PK_hh_pack_det PRIMARY KEY(IdIntento,IdRecepcionDet,Tipo),
    CONSTRAINT CK_hh_pack_copias CHECK(Copias BETWEEN 1 AND 1000 AND Enviadas BETWEEN 0 AND Copias AND Confirmadas BETWEEN 0 AND Copias),
    CONSTRAINT CK_hh_pack_tipo CHECK(Tipo IN ('LICENCIA','UNIDAD','PRESENTACION'))
);
-- Exclusión por detalle y tipo, incluso si la LP aparece en dos packing.
CREATE UNIQUE INDEX UX_hh_pack_det_activo ON dbo.trans_packing_etiqueta_det(IdRecepcionEnc,IdRecepcionDet,Tipo) WHERE Activo=1;
CREATE INDEX IX_hh_pack_det_estado ON dbo.trans_packing_etiqueta_det(IdRecepcionEnc,IdRecepcionDet,Tipo) INCLUDE(Confirmadas,Enviadas,Activo);
CREATE INDEX IX_hh_pack_intento_operador ON dbo.trans_packing_etiqueta_intento(IdBodega,IdOperador,Creado DESC);
END;
IF COL_LENGTH('dbo.trans_packing_etiqueta_det','Huella') IS NULL
    ALTER TABLE dbo.trans_packing_etiqueta_det ADD Huella varchar(64) NOT NULL CONSTRAINT DF_hh_pack_huella DEFAULT('');
-- No alterar claves ajenas si 1.18 ya tiene otro significado.
IF EXISTS(SELECT 1 FROM dbo.menu_sistema_op WHERE IdMenuSistemaOP=N'1.18' AND Nombre<>N'Etiquetas de packing')
    THROW 51202, 'Menú 1.18 ocupado; revisar antes de aplicar.', 1;
IF NOT EXISTS(SELECT 1 FROM dbo.menu_sistema_op WHERE IdMenuSistemaOP=N'1.18')
BEGIN
    -- No es una tarea de recepción/picking. NULL impide que una HH anterior
    -- interprete el menú desconocido mediante el fallback por IdTipoTarea.
    INSERT dbo.menu_sistema_op(IdMenuSistemaOP,IdTipoTarea,Nombre,Nivel,Padre,Posicion)
    VALUES(N'1.18',NULL,N'Etiquetas de packing',2,N'1',18);
END;
UPDATE dbo.menu_sistema_op SET IdTipoTarea=NULL
WHERE IdMenuSistemaOP=N'1.18' AND Nombre=N'Etiquetas de packing' AND IdTipoTarea IS NOT NULL;
-- DEV: habilitar solo rol operativo 2, sin ampliar los demás roles.
IF DB_NAME()=N'TOMWMS_MHS_DEV' AND NOT EXISTS(SELECT 1 FROM dbo.menu_rol_op WHERE IdMenuSistemaOP=N'1.18' AND IdRolOperador=2)
INSERT dbo.menu_rol_op(IdMenuSistemaOP,IdRolOperador,user_agr,fec_agr,visible,activo)
VALUES(N'1.18',2,N'#EJC20261202',GETDATE(),1,1);
-- Demo APROFAM: heredar exclusivamente los roles que ya tienen acceso a Empaque.
IF DB_NAME()=N'TOMWMS_APROFAM_PRD'
INSERT dbo.menu_rol_op(IdMenuSistemaOP,IdRolOperador,user_agr,fec_agr,visible,activo)
SELECT DISTINCT N'1.18',m.IdRolOperador,N'#EJC20261202',GETDATE(),1,1
FROM dbo.menu_rol_op m JOIN dbo.menu_sistema_op s ON s.IdMenuSistemaOP=m.IdMenuSistemaOP
WHERE s.Nombre=N'Empaque' AND m.activo=1 AND m.visible=1
AND NOT EXISTS(SELECT 1 FROM dbo.menu_rol_op x WHERE x.IdMenuSistemaOP=N'1.18' AND x.IdRolOperador=m.IdRolOperador);
-- Activación explícita por bodega: se inserta únicamente en activate.sql.
EXEC(N'CREATE OR ALTER VIEW dbo.VW_HH_Packing_Recepcion AS
SELECT e.IdBodega,b.IdEmpresa,r.IdRecepcionEnc,r.IdRecepcionDet,r.IdProductoBodega,
       r.IdPresentacion,r.cantidad_recibida,r.codigo_producto,r.nombre_producto,
       r.nombre_presentacion,r.lote,r.fecha_vence,r.lic_plate,r.peso,r.fec_agr,
       e.estado,e.fecha_recepcion,o.Referencia,
       v.LicenciaPacking,v.Coincidencias
FROM dbo.trans_re_det r
JOIN dbo.trans_re_enc e ON e.IdRecepcionEnc=r.IdRecepcionEnc
JOIN dbo.bodega b ON b.IdBodega=e.IdBodega
JOIN dbo.trans_oc_enc o ON o.IdOrdenCompraEnc=r.IdOrdenCompraEnc AND o.IdTipoIngresoOC=17
OUTER APPLY (
 SELECT CASE WHEN COUNT(DISTINCT NULLIF(LTRIM(RTRIM(l.licencia_packing)),''''))=1
        THEN MAX(NULLIF(LTRIM(RTRIM(l.licencia_packing)),'''')) ELSE '''' END LicenciaPacking,
        COUNT(DISTINCT NULLIF(LTRIM(RTRIM(l.licencia_packing)),'''')) Coincidencias
 FROM dbo.trans_oc_det_lote l
 WHERE l.IdOrdenCompraEnc=r.IdOrdenCompraEnc AND l.IdOrdenCompraDet=r.IdOrdenCompraDet
   AND l.No_linea=r.No_Linea AND l.IdProductoBodega=r.IdProductoBodega
   AND LTRIM(RTRIM(ISNULL(l.Lic_Plate,'''')))=LTRIM(RTRIM(ISNULL(r.lic_plate,'''')))
   AND LTRIM(RTRIM(ISNULL(l.Lote,'''')))=LTRIM(RTRIM(ISNULL(r.lote,'''')))
   AND ISNULL(l.Fecha_vence,''19000101'')=ISNULL(r.fecha_vence,''19000101'')
   AND ISNULL(l.IdPresentacion,0)=ISNULL(r.IdPresentacion,0)
   AND ISNULL(l.IdProductoTallaColor,0)=ISNULL(r.IdProductoTallaColor,0)
) v
WHERE ISNULL(r.cantidad_recibida,0)>0 AND ISNULL(e.estado,'''') NOT LIKE ''Anulad%'';
');
COMMIT;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 THROW;
END CATCH;
