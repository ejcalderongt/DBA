-- #EJC20261221_WMS_SSO 04/04. Diagnostico de solo lectura despues de 01, 02 y 03.
-- No expone GUID ni datos de usuarios. Revisar las bodegas antes de activar SSO.
SET NOCOUNT ON;
IF OBJECT_ID(N'dbo.WMS_SSO_Destinos', N'P') IS NULL
   OR COL_LENGTH(N'dbo.bodega', N'requiere_autenticacion_sso') IS NULL
   OR COL_LENGTH(N'dbo.usuario', N'sso_tenant_id') IS NULL
   OR COL_LENGTH(N'dbo.usuario', N'sso_object_id') IS NULL
   OR NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE parent_object_id = OBJECT_ID(N'dbo.usuario')
                  AND name = N'CK_usuario_sso_identidad' AND is_disabled = 0 AND is_not_trusted = 0)
   OR NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.usuario')
                  AND name = N'UX_usuario_sso_empresa' AND is_unique = 1 AND is_disabled = 0 AND has_filter = 1)
    THROW 51005, 'Faltan objetos o restricciones SSO. Revisar scripts 01 a 03.', 1;

SELECT b.IdEmpresa, b.IdBodega, b.requiere_autenticacion_sso,
       COUNT(DISTINCT u.IdUsuario) AS UsuariosActivos,
       COUNT(DISTINCT CASE WHEN u.sso_tenant_id IS NOT NULL AND u.sso_object_id IS NOT NULL
                           THEN u.IdUsuario END) AS VinculadosSSO,
       COUNT(DISTINCT CASE WHEN u.sso_tenant_id IS NULL OR u.sso_object_id IS NULL
                           THEN u.IdUsuario END) AS PendientesVinculacion
FROM dbo.bodega b
JOIN dbo.empresa e ON e.IdEmpresa = b.IdEmpresa AND e.activo = 1
LEFT JOIN dbo.usuario_bodega ub ON ub.IdBodega = b.IdBodega AND ub.Activo = 1
LEFT JOIN dbo.usuario u ON u.IdUsuario = ub.IdUsuario AND u.IdEmpresa = b.IdEmpresa AND u.activo = 1
WHERE b.activo = 1
GROUP BY b.IdEmpresa, b.IdBodega, b.requiere_autenticacion_sso
ORDER BY b.IdEmpresa, b.IdBodega;
