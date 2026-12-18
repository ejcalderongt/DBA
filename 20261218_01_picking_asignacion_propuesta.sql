-- #EJC20261218_PICKING_PROPUESTA | 1 de 3 | SQL Server 2012+
-- Una propuesta explica cómo se decidió repartir un picking de una bodega.
-- Para un alta, guardar después de obtener los IDs definitivos, en la misma transacción.
-- Reutilizar IdPropuesta en los reintentos. Recalcular genera un ID nuevo.
-- Los estados de la propuesta son independientes de la ejecución del picking.
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF OBJECT_ID(N'dbo.bodega', N'U') IS NULL
        THROW 51001, N'Falta la tabla dbo.bodega.', 1;

    IF OBJECT_ID(N'dbo.picking_asignacion_propuesta', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.picking_asignacion_propuesta (
            IdPropuesta uniqueidentifier NOT NULL,
            IdBodega int NOT NULL,
            IdPickingEnc int NOT NULL,
            Criterio nvarchar(50) NOT NULL,  -- Ejemplos: LINEAS, UNIDADES, HISTORICO
            VersionAlgoritmo nvarchar(40) NOT NULL,
            VersionRegla int NOT NULL,  -- 0 indica valores iniciales sin versión guardada.
            AgruparUbicacion bit NOT NULL,
            FechaCorteUtc datetime2(3) NOT NULL, -- Instante de lectura de la carga
            FechaCreacionUtc datetime2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
            Usuario nvarchar(50) NOT NULL,
            Estado varchar(12) NOT NULL DEFAULT 'PROPUESTA',
            FechaDecisionUtc datetime2(3) NULL,
            UsuarioDecision nvarchar(50) NULL,
            MotivoDecision nvarchar(500) NULL,
            VersionFila rowversion,
            CONSTRAINT PK_picking_asignacion_propuesta PRIMARY KEY NONCLUSTERED (IdPropuesta),
            CONSTRAINT UQ_picking_propuesta_ambito UNIQUE CLUSTERED (IdBodega, IdPickingEnc, IdPropuesta),
            CONSTRAINT FK_picking_propuesta_bodega FOREIGN KEY (IdBodega) REFERENCES dbo.bodega(IdBodega),
            CONSTRAINT CK_picking_propuesta_datos CHECK (
                IdPickingEnc > 0 AND VersionRegla >= 0 AND LEN(Criterio) > 0
                AND LEN(VersionAlgoritmo) > 0 AND LEN(Usuario) > 0),
            CONSTRAINT CK_picking_propuesta_decision CHECK (
                (Estado = 'PROPUESTA' AND FechaDecisionUtc IS NULL AND UsuarioDecision IS NULL)
                OR (Estado IN ('CONFIRMADA','DESCARTADA','ANULADA')
                    AND FechaDecisionUtc IS NOT NULL AND FechaDecisionUtc >= FechaCreacionUtc
                    AND UsuarioDecision IS NOT NULL AND LEN(UsuarioDecision) > 0))
        );
    END;

    IF COL_LENGTH(N'dbo.picking_asignacion_propuesta', N'VersionFila') IS NULL
       OR COL_LENGTH(N'dbo.picking_asignacion_propuesta', N'VersionRegla') IS NULL
       OR OBJECT_ID(N'dbo.UQ_picking_propuesta_ambito', N'UQ') IS NULL
        THROW 51002, N'La cabecera de propuestas existente requiere revisión de compatibilidad.', 1;

    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE object_id = OBJECT_ID(N'dbo.picking_asignacion_propuesta')
                     AND name = N'IX_picking_propuesta_fecha')
        CREATE INDEX IX_picking_propuesta_fecha ON dbo.picking_asignacion_propuesta
            (IdBodega, FechaCreacionUtc DESC) INCLUDE (Estado, Criterio);
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
