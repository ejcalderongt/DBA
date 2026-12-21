-- #EJC20261221_WMS_SSO 03/04. SQL Server 2016 SP1 o posterior. Requiere 01 y 02.
-- Solo para el servicio que ya valido la identidad de Entra. Los GUID no autentican.
-- Reconsultar al elegir o cambiar destino. El servicio debe comprobar la politica
-- tambien en el acceso local. No conceder ejecucion directa al cliente de escritorio.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
CREATE OR ALTER PROCEDURE dbo.WMS_SSO_Destinos
    @TenantId uniqueidentifier,
    @ObjectId uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    -- Una fila por destino aunque existan varias asignaciones o roles activos.
    DECLARE @Destinos TABLE (
        IdEmpresa int NOT NULL, IdUsuario int NOT NULL, IdBodega int NOT NULL,
        Empresa nvarchar(250), Bodega nvarchar(250), requiere_autenticacion_sso bit NOT NULL,
        Prioridad int, CantidadIngresos int, FechaUltimoIngreso datetime,
        PRIMARY KEY (IdEmpresa, IdBodega)
    );

    INSERT @Destinos (IdEmpresa, IdUsuario, IdBodega, Empresa, Bodega, requiere_autenticacion_sso)
    SELECT DISTINCT u.IdEmpresa, u.IdUsuario, b.IdBodega, e.nombre, b.nombre, b.requiere_autenticacion_sso
    FROM dbo.usuario u
    JOIN dbo.empresa e ON e.IdEmpresa = u.IdEmpresa AND e.activo = 1
    JOIN dbo.usuario_bodega ub ON ub.IdUsuario = u.IdUsuario AND ub.Activo = 1
    JOIN dbo.bodega b ON b.IdBodega = ub.IdBodega AND b.IdEmpresa = u.IdEmpresa AND b.activo = 1
    WHERE u.sso_tenant_id = @TenantId AND u.sso_object_id = @ObjectId AND u.activo = 1;

    -- Misma preferencia que ObtenerBodegaSugerida de BOF. En versiones anteriores
    -- sin la tabla de prioridades queda el orden determinista por IdBodega.
    IF OBJECT_ID(N'dbo.usuario_bodega_prioridad', N'U') IS NOT NULL
    BEGIN
        UPDATE d SET Prioridad = pref.Prioridad, CantidadIngresos = pref.CantidadIngresos,
                     FechaUltimoIngreso = pref.FechaUltimoIngreso
        FROM @Destinos d
        CROSS APPLY (
            SELECT TOP (1) p.Prioridad, p.CantidadIngresos, p.FechaUltimoIngreso
            FROM dbo.usuario_bodega ub
            JOIN dbo.usuario_bodega_prioridad p ON p.IdUsuarioBodega = ub.IdUsuarioBodega
                AND p.IdBodega = ub.IdBodega AND p.Activo = 1
            WHERE ub.IdUsuario = d.IdUsuario AND ub.IdBodega = d.IdBodega AND ub.Activo = 1
            ORDER BY CASE WHEN p.Prioridad IS NULL THEN 1 ELSE 0 END,
                     p.Prioridad, ISNULL(p.CantidadIngresos, 0) DESC, p.FechaUltimoIngreso DESC
        ) pref;
    END;

    -- Sin filas = sin acceso. Solo un destino global permite omitir el selector.
    -- Con varios, OrdenSugerido = 1 preselecciona una bodega dentro de cada empresa.
    SELECT IdEmpresa, Empresa, IdUsuario, IdBodega, Bodega, requiere_autenticacion_sso,
           ROW_NUMBER() OVER (PARTITION BY IdEmpresa ORDER BY
               CASE WHEN Prioridad IS NULL THEN 1 ELSE 0 END,
               Prioridad, ISNULL(CantidadIngresos, 0) DESC, FechaUltimoIngreso DESC, IdBodega) AS OrdenSugerido,
           CONVERT(bit, CASE WHEN COUNT(*) OVER () = 1 THEN 1 ELSE 0 END) AS IngresoDirecto
    FROM @Destinos
    ORDER BY IdEmpresa, OrdenSugerido;
END;
GO
