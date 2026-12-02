-- #EJC20261202_HH_PACKING_ETIQUETAS: complemento de esquema SOLO para demo local indicada por el usuario.
SET XACT_ABORT ON;
IF DB_NAME()<>N'TOMWMS_APROFAM_PRD' OR LOWER(CONVERT(nvarchar(128),SERVERPROPERTY('MachineName')))<>N'prograx'
    THROW 51202,'Solo demo APROFAM local en PROGRAX.',1;
IF COL_LENGTH('dbo.trans_oc_det_lote','licencia_packing') IS NULL
    ALTER TABLE dbo.trans_oc_det_lote ADD licencia_packing nvarchar(100) NULL;
-- NULL conserva explícitamente que un lote histórico NO tiene vínculo conocido.
-- No rellenar a partir de lic_plate ni crear recepciones/stock para poblar la pantalla.
