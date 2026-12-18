-- #EJC20261218_PICKING_EVENTO | 3 de 3 | Ejecutar después de 01 y 02.
-- Bitácora pasiva. No activa grupos ni toca triggers o líneas operativas.
-- IdOperacion identifica UN evento y se conserva al reintentar el mismo cambio.
-- IdCorrelacion reúne los eventos de un guardado o de una operación de varias líneas.
-- Fecha conserva el reloj local del piloto. En eventos nuevos usar FechaEventoUtc.
-- En reemplazos, IdPickingUbic es la línea original e IdPickingUbicReemplazo la nueva.
-- Las acciones manuales o HH sin propuesta pueden dejar IdPropuesta en NULL.
-- Registrar cada cambio efectivo dentro de la transacción que lo confirma.
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF OBJECT_ID(N'dbo.picking_asignacion_propuesta_det', N'U') IS NULL
       OR OBJECT_ID(N'dbo.picking_asignacion_propuesta', N'U') IS NULL
        THROW 51021, N'Instale primero la cabecera y el detalle de propuestas.', 1;

    -- Mismo contrato de entrada del piloto. En una instalación limpia las
    -- referencias opcionales a sus grupos y lotes pueden no existir.
    IF OBJECT_ID(N'dbo.picking_asignacion_evento', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.picking_asignacion_evento (
            IdEvento bigint IDENTITY(1,1) NOT NULL PRIMARY KEY,
            IdBodega int NOT NULL REFERENCES dbo.bodega(IdBodega),
            IdOperacion uniqueidentifier NOT NULL UNIQUE,
            IdGrupo bigint NULL,
            IdLote uniqueidentifier NULL,
            Accion nvarchar(30) NOT NULL,
            Usuario nvarchar(50) NOT NULL,
            Motivo nvarchar(500) NOT NULL,
            Fecha datetime2(0) NOT NULL DEFAULT SYSDATETIME()
        );
        IF OBJECT_ID(N'dbo.picking_asignacion_grupo', N'U') IS NOT NULL
            ALTER TABLE dbo.picking_asignacion_evento ADD CONSTRAINT FK_picking_evento_grupo
                FOREIGN KEY (IdGrupo) REFERENCES dbo.picking_asignacion_grupo(IdGrupo);
        IF OBJECT_ID(N'dbo.picking_asignacion_lote', N'U') IS NOT NULL
            ALTER TABLE dbo.picking_asignacion_evento ADD CONSTRAINT FK_picking_evento_lote
                FOREIGN KEY (IdLote) REFERENCES dbo.picking_asignacion_lote(IdLote);
    END;

    DECLARE @tabla int = OBJECT_ID(N'dbo.picking_asignacion_evento');
    IF (SELECT COUNT(*) FROM sys.columns WHERE object_id = @tabla AND name IN
        (N'IdEvento',N'IdBodega',N'IdOperacion',N'IdGrupo',N'IdLote',N'Accion',N'Usuario',N'Motivo',N'Fecha')) <> 9
       OR NOT EXISTS (
           SELECT 1 FROM sys.indexes i
           JOIN sys.index_columns c ON c.object_id = i.object_id AND c.index_id = i.index_id
           WHERE i.object_id = @tabla AND i.is_unique = 1 AND i.is_disabled = 0 AND i.has_filter = 0
             AND c.key_ordinal = 1 AND COL_NAME(@tabla, c.column_id) = N'IdOperacion'
             AND NOT EXISTS (SELECT 1 FROM sys.index_columns k WHERE k.object_id = @tabla
                             AND k.index_id = i.index_id AND k.key_ordinal > 1))
        THROW 51022, N'Revise el contrato de eventos y la unicidad de IdOperacion antes de migrar.', 1;

    -- Todo campo nuevo admite NULL. Nunca inferir operadores, horas o coordenadas históricas.
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'IdPropuesta') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD IdPropuesta uniqueidentifier NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'IdCorrelacion') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD IdCorrelacion uniqueidentifier NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'IdPickingEnc') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD IdPickingEnc int NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'IdPickingUbic') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD IdPickingUbic int NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'IdPickingUbicReemplazo') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD IdPickingUbicReemplazo int NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'IdUbicacion') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD IdUbicacion int NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'IdOperadorBodegaAnterior') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD IdOperadorBodegaAnterior int NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'IdOperadorBodegaNuevo') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD IdOperadorBodegaNuevo int NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'IdOperadorBodegaEjecutor') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD IdOperadorBodegaEjecutor int NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'Cantidad') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD Cantidad decimal(28,8) NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'UnidadMedida') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD UnidadMedida nvarchar(40) NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'Origen') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD Origen varchar(15) NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'Etapa') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD Etapa varchar(30) NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'FechaEventoUtc') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD FechaEventoUtc datetime2(3) NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'PosicionX') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD PosicionX decimal(18,6) NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'PosicionY') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD PosicionY decimal(18,6) NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'VersionPlano') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD VersionPlano nvarchar(50) NULL;
    IF COL_LENGTH(N'dbo.picking_asignacion_evento', N'VersionRegla') IS NULL
        ALTER TABLE dbo.picking_asignacion_evento ADD VersionRegla int NULL;

    -- Compilar las referencias a las nuevas columnas después de agregarlas.
    IF OBJECT_ID(N'dbo.FK_picking_evento_propuesta', N'F') IS NULL
        EXEC(N'ALTER TABLE dbo.picking_asignacion_evento WITH CHECK ADD CONSTRAINT FK_picking_evento_propuesta
               FOREIGN KEY (IdBodega, IdPickingEnc, IdPropuesta)
               REFERENCES dbo.picking_asignacion_propuesta(IdBodega, IdPickingEnc, IdPropuesta);');

    IF OBJECT_ID(N'dbo.FK_picking_evento_propuesta_det', N'F') IS NULL
        EXEC(N'ALTER TABLE dbo.picking_asignacion_evento WITH CHECK ADD CONSTRAINT FK_picking_evento_propuesta_det
               FOREIGN KEY (IdPropuesta, IdPickingUbic)
               REFERENCES dbo.picking_asignacion_propuesta_det(IdPropuesta, IdPickingUbic);');

    IF OBJECT_ID(N'dbo.CK_picking_evento_contexto', N'C') IS NULL
        EXEC(N'ALTER TABLE dbo.picking_asignacion_evento WITH CHECK ADD CONSTRAINT CK_picking_evento_contexto CHECK (
                (IdPropuesta IS NULL OR IdPickingEnc IS NOT NULL)
                AND (IdPickingUbic IS NULL OR IdPickingEnc IS NOT NULL)
                AND (IdPickingUbicReemplazo IS NULL OR (IdPickingUbic IS NOT NULL AND IdPickingUbicReemplazo > 0))
                AND IdPickingEnc > 0 AND IdPickingUbic > 0 AND IdUbicacion > 0 AND VersionRegla >= 0
                AND IdOperadorBodegaAnterior > 0 AND IdOperadorBodegaNuevo > 0 AND IdOperadorBodegaEjecutor > 0
                AND Cantidad >= 0
                AND ((PosicionX IS NULL AND PosicionY IS NULL) OR (PosicionX IS NOT NULL AND PosicionY IS NOT NULL)));');

    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = @tabla AND name = N'IX_picking_evento_historia')
        EXEC(N'CREATE INDEX IX_picking_evento_historia ON dbo.picking_asignacion_evento
               (IdBodega, IdPickingEnc, FechaEventoUtc, IdEvento)
               INCLUDE (IdPickingUbic, IdPropuesta, Accion, IdOperadorBodegaEjecutor);');
    IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = @tabla AND name = N'IX_picking_evento_correlacion')
        EXEC(N'CREATE INDEX IX_picking_evento_correlacion ON dbo.picking_asignacion_evento
               (IdCorrelacion, IdEvento) WHERE IdCorrelacion IS NOT NULL;');
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
