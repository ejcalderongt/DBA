-- #EJC20261202_HH_PACKING_ETIQUETAS: MHS MH05 (confirmar ID real al ejecutar).
SET XACT_ABORT ON;
IF DB_NAME()<>N'TOMWMS_MHS_DEV' AND NOT(DB_NAME()=N'TOMWMS_APROFAM_PRD' AND LOWER(CONVERT(nvarchar(128),SERVERPROPERTY('MachineName')))=N'prograx') THROW 51202,'Destino no autorizado.',1;
IF NOT EXISTS(SELECT 1 FROM dbo.menu_sistema_op WHERE IdMenuSistemaOP=N'1.18' AND Nombre=N'Etiquetas de packing') THROW 51202,'No está instalado el menú de este módulo.',1;
DECLARE @IdBodega int=(SELECT IdBodega FROM dbo.bodega WHERE Codigo=CASE WHEN DB_NAME()=N'TOMWMS_APROFAM_PRD' THEN N'01' ELSE N'MH05' END);
IF @IdBodega IS NULL THROW 51202,'No se encontró MH05.',1;
IF NOT EXISTS(SELECT 1 FROM dbo.hh_packing_etiqueta_config WHERE IdBodega=@IdBodega)
INSERT dbo.hh_packing_etiqueta_config(IdBodega,FechaInicio,Activo,ModoLicencia)
VALUES(@IdBodega,GETDATE(),1,1);
ELSE UPDATE dbo.hh_packing_etiqueta_config SET Activo=1 WHERE IdBodega=@IdBodega;
-- Reactivación explícita: conservar fecha de corte, modo, auditoría y alcance de roles asignados.
UPDATE dbo.menu_rol_op SET visible=1,activo=1
WHERE IdMenuSistemaOP=N'1.18' AND user_agr=N'#EJC20261202';
-- FechaInicio define pendientes nuevos; históricos siguen disponibles por búsqueda/escaneo.
