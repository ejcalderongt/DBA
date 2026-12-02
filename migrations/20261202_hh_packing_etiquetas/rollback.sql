-- #EJC20261202_HH_PACKING_ETIQUETAS: retiro funcional que preserva auditoría.
SET XACT_ABORT ON;
IF DB_NAME()<>N'TOMWMS_MHS_DEV' AND NOT(DB_NAME()=N'TOMWMS_APROFAM_PRD' AND LOWER(CONVERT(nvarchar(128),SERVERPROPERTY('MachineName')))=N'prograx') THROW 51202,'Destino no autorizado.',1;
IF NOT EXISTS(SELECT 1 FROM dbo.menu_sistema_op WHERE IdMenuSistemaOP=N'1.18' AND Nombre=N'Etiquetas de packing') THROW 51202,'No está instalado el menú de este módulo.',1;
BEGIN TRANSACTION;
UPDATE dbo.hh_packing_etiqueta_config SET Activo=0;
UPDATE dbo.menu_rol_op SET visible=0,activo=0 WHERE IdMenuSistemaOP=N'1.18';
-- No borrar intentos, confirmaciones ni licencias; no tocar stock ni recepción.
COMMIT;
