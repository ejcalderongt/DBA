-- #EJC20261218_PICKING_PROPUESTA_DET | 2 de 3 | Ejecutar después de 01.
-- Una fila por línea de ubicación en la propuesta. Guardar la sugerencia original.
-- Si el supervisor elige otro operador, registrar la decisión en eventos.
-- Guardamos las claves operativas como datos históricos para que un reemplazo
-- de ubicación o la baja de un operador no bloquee el flujo normal del picking.
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF OBJECT_ID(N'dbo.picking_asignacion_propuesta', N'U') IS NULL
        THROW 51011, N'Instale primero 01, cabecera de propuestas.', 1;

    IF OBJECT_ID(N'dbo.picking_asignacion_propuesta_det', N'U') IS NULL
    BEGIN
        CREATE TABLE dbo.picking_asignacion_propuesta_det (
            IdPropuesta uniqueidentifier NOT NULL,
            IdPickingUbic int NOT NULL,
            IdUbicacion int NOT NULL,
            IdProductoBodega int NOT NULL,
            IdOperadorBodegaAnterior int NULL,
            IdOperadorBodegaSugerido int NULL, -- NULL si quedó sin candidato
            CantidadPendiente decimal(28,8) NOT NULL,
            UnidadMedida nvarchar(40) NULL,
            LineasPendientesAntes int NULL,
            LineasPendientesDespues int NULL,
            LineasRecientes int NULL,
            PickingsHistoricos int NULL, -- NULL si no se consultó experiencia
            Motivo nvarchar(500) NOT NULL,
            CONSTRAINT PK_picking_asignacion_propuesta_det PRIMARY KEY (IdPropuesta, IdPickingUbic),
            CONSTRAINT FK_picking_propuesta_det_cabecera FOREIGN KEY (IdPropuesta)
                REFERENCES dbo.picking_asignacion_propuesta(IdPropuesta),
            CONSTRAINT CK_picking_propuesta_det_datos CHECK (
                IdPickingUbic > 0 AND IdUbicacion > 0 AND IdProductoBodega > 0
                AND CantidadPendiente >= 0 AND LEN(Motivo) > 0
                AND IdOperadorBodegaAnterior > 0 AND IdOperadorBodegaSugerido > 0
                AND LineasPendientesAntes >= 0 AND LineasPendientesDespues >= 0
                AND LineasRecientes >= 0 AND PickingsHistoricos >= 0)
        );
    END;

    IF COL_LENGTH(N'dbo.picking_asignacion_propuesta_det', N'IdOperadorBodegaSugerido') IS NULL
       OR COL_LENGTH(N'dbo.picking_asignacion_propuesta_det', N'CantidadPendiente') IS NULL
       OR OBJECT_ID(N'dbo.FK_picking_propuesta_det_cabecera', N'F') IS NULL
        THROW 51012, N'El detalle de propuestas existente requiere revisión de compatibilidad.', 1;

    IF NOT EXISTS (SELECT 1 FROM sys.indexes
                   WHERE object_id = OBJECT_ID(N'dbo.picking_asignacion_propuesta_det')
                     AND name = N'IX_picking_propuesta_det_operador')
        CREATE INDEX IX_picking_propuesta_det_operador ON dbo.picking_asignacion_propuesta_det
            (IdPropuesta, IdOperadorBodegaSugerido) INCLUDE (IdUbicacion, CantidadPendiente, UnidadMedida);
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
