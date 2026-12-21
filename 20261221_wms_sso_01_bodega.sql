-- #EJC20261221_WMS_SSO 01/04. Ejecutar en la base WMS correspondiente.
-- 0 conserva el acceso local. 1 exige sesion corporativa al entrar y al cambiar de bodega.
-- Activar solo despues de desplegar y validar el control en el servidor de autenticacion.
SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.bodega', N'U') IS NULL
    THROW 51001, 'Se requiere dbo.bodega en la base WMS.', 1;

IF COL_LENGTH(N'dbo.bodega', N'requiere_autenticacion_sso') IS NULL
    ALTER TABLE dbo.bodega ADD requiere_autenticacion_sso bit NOT NULL
        CONSTRAINT DF_bodega_requiere_autenticacion_sso DEFAULT (0) WITH VALUES;

IF NOT EXISTS (
    SELECT 1
    FROM sys.columns c
    JOIN sys.default_constraints d ON d.object_id = c.default_object_id
    WHERE c.object_id = OBJECT_ID(N'dbo.bodega') AND c.name = N'requiere_autenticacion_sso'
      AND c.system_type_id = TYPE_ID(N'bit') AND c.is_nullable = 0
      AND REPLACE(REPLACE(d.definition, '(', ''), ')', '') = '0'
)
    THROW 51002, 'Definicion incompatible de requiere_autenticacion_sso. Se espera bit NOT NULL DEFAULT 0.', 1;

COMMIT TRANSACTION;
