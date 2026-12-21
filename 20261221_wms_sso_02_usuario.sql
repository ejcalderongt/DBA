-- #EJC20261221_WMS_SSO 02/04. Vinculacion administrativa de una cuenta de Entra por usuario.
-- Asignar o quitar los dos GUID en una misma operacion. No vincular por correo ni guardar tokens.
-- Una identidad puede operar en varias empresas, con un solo usuario WMS por empresa.
SET XACT_ABORT ON;
SET ANSI_NULLS, ANSI_PADDING, ANSI_WARNINGS, ARITHABORT, CONCAT_NULL_YIELDS_NULL, QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.usuario', N'U') IS NULL OR COL_LENGTH(N'dbo.usuario', N'IdEmpresa') IS NULL
    THROW 51003, 'Se requiere dbo.usuario con IdEmpresa.', 1;

IF COL_LENGTH(N'dbo.usuario', N'sso_tenant_id') IS NULL
   AND COL_LENGTH(N'dbo.usuario', N'sso_object_id') IS NULL
BEGIN
    ALTER TABLE dbo.usuario ADD sso_tenant_id uniqueidentifier NULL, sso_object_id uniqueidentifier NULL;

    -- Compilar despues del ALTER para que SQL Server resuelva ambas columnas.
    EXEC sys.sp_executesql N'
        ALTER TABLE dbo.usuario WITH CHECK ADD CONSTRAINT CK_usuario_sso_identidad CHECK (
            (sso_tenant_id IS NULL AND sso_object_id IS NULL)
            OR (IdEmpresa IS NOT NULL AND sso_tenant_id IS NOT NULL AND sso_object_id IS NOT NULL
                AND sso_tenant_id <> ''00000000-0000-0000-0000-000000000000''
                AND sso_object_id <> ''00000000-0000-0000-0000-000000000000'')
        );
        CREATE UNIQUE NONCLUSTERED INDEX UX_usuario_sso_empresa
            ON dbo.usuario (sso_tenant_id, sso_object_id, IdEmpresa)
            WHERE sso_tenant_id IS NOT NULL AND sso_object_id IS NOT NULL;';
END;

DECLARE @usuario int = OBJECT_ID(N'dbo.usuario');
IF (SELECT COUNT(*) FROM sys.columns
    WHERE object_id = @usuario AND name IN (N'sso_tenant_id', N'sso_object_id')
      AND system_type_id = TYPE_ID(N'uniqueidentifier') AND is_nullable = 1) <> 2
    OR NOT EXISTS (SELECT 1 FROM sys.check_constraints
                   WHERE parent_object_id = @usuario AND name = N'CK_usuario_sso_identidad'
                     AND is_disabled = 0 AND is_not_trusted = 0)
    OR NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE object_id = @usuario AND name = N'UX_usuario_sso_empresa'
                     AND is_unique = 1 AND is_disabled = 0 AND has_filter = 1
                     AND INDEX_COL(N'dbo.usuario', index_id, 1) = N'sso_tenant_id'
                     AND INDEX_COL(N'dbo.usuario', index_id, 2) = N'sso_object_id'
                     AND INDEX_COL(N'dbo.usuario', index_id, 3) = N'IdEmpresa'
                     AND INDEX_COL(N'dbo.usuario', index_id, 4) IS NULL)
    THROW 51004, 'Esquema SSO de usuario incompleto o incompatible. Revisar antes de continuar.', 1;

COMMIT TRANSACTION;
