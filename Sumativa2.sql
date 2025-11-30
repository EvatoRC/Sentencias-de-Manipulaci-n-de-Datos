-- ==================================
--   Caso 1: Reportería de Asesorías
-- ==================================

SELECT
    p.id_profesional AS "ID",
    (p.appaterno || ' ' || p.apmaterno || ' ' || p.nombre) AS "PROFESIONAL",
    NVL(b.nro_banca, 0) AS "NRO ASESORIA BANCA",
    NVL(TO_CHAR(b.monto_banca, '$999G999G999'), '0') AS "MONTO_TOTAL_BANCA",
    NVL(r.nro_retail, 0) AS "NRO ASESORIA RETAIL",
    NVL(TO_CHAR(r.monto_retail, '$999G999G999'), '0') AS "MONTO_TOTAL_RETAIL",
    (NVL(b.nro_banca,0) + NVL(r.nro_retail,0)) AS "TOTAL ASESORIAS",
    NVL(TO_CHAR(NVL(b.monto_banca,0) + NVL(r.monto_retail,0), '$999G999G999'), '0' ) AS "TOTAL HONORARIOS"
FROM profesional p

    -- Subconsulta: asesorias banca
LEFT JOIN (
    SELECT a.id_profesional,
    COUNT(*) AS nro_banca,
    SUM(a.honorario) AS monto_banca
    FROM asesoria a
    JOIN empresa e ON a.cod_empresa = e.cod_empresa
    WHERE e.cod_sector = 3   -- BANCA
    GROUP BY a.id_profesional) b ON p.id_profesional = b.id_profesional

    -- Subconsulta: asesorias retail
LEFT JOIN (
    SELECT a.id_profesional,
    COUNT(*) AS nro_retail,
    SUM(a.honorario) AS monto_retail
    FROM asesoria a
    JOIN empresa e ON a.cod_empresa = e.cod_empresa
    WHERE e.cod_sector = 4   -- RETAIL
    GROUP BY a.id_profesional) r ON p.id_profesional = r.id_profesional

    -- Filtro de profesionales que aparecen en ambos sectores
WHERE p.id_profesional IN (
    SELECT id_profesional
    FROM (
        -- Profesionales con asesorías en BANCA
        SELECT a1.id_profesional
        FROM asesoria a1
        JOIN empresa e1 ON a1.cod_empresa = e1.cod_empresa
        WHERE e1.cod_sector = 3
        GROUP BY a1.id_profesional
        
        INTERSECT
    -- Profesionales con asesorías en RETAIL 
        SELECT a2.id_profesional
        FROM asesoria a2
        JOIN empresa e2 ON a2.cod_empresa = e2.cod_empresa
        WHERE e2.cod_sector = 4
        GROUP BY a2.id_profesional)
)
ORDER BY p.id_profesional ASC;





-- ==================================
--   Caso 2: Resumen de Honorarios
-- ==================================

BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE REPORTE_MES PURGE';
EXCEPTION
    WHEN OTHERS THEN 
        IF SQLCODE != -942 THEN 
            RAISE;
        END IF;
END;
/

CREATE TABLE REPORTE_MES (
    id_prof NUMBER(10),
    nombre_completo VARCHAR2(100),
    nombre_profesion VARCHAR2(80),
    nom_comuna VARCHAR2(80),
    nro_asesorias NUMBER(10),
    monto_total_honorarios NUMBER(12),
    promedio_honorario NUMBER(12),
    honorario_minimo NUMBER(12),
    honorario_maximo NUMBER(12)
);

-- DML — Insertar el resumen para ABRIL del AÑO PASADO
INSERT INTO REPORTE_MES (
    id_prof,
    nombre_completo,
    nombre_profesion,
    nom_comuna,
    nro_asesorias,
    monto_total_honorarios,
    promedio_honorario,
    honorario_minimo,
    honorario_maximo
)
SELECT
    p.id_profesional AS id_prof,
    (p.appaterno || ' ' || p.apmaterno || ' ' || p.nombre) AS nombre_completo,
    pr.nombre_profesion AS nombre_profesion,
    c.nom_comuna AS nom_comuna,
    COUNT(a.honorario) AS nro_asesorias,
    ROUND(SUM(a.honorario)) AS monto_total_honorarios,
    ROUND(AVG(a.honorario)) AS promedio_honorario,
    ROUND(MIN(a.honorario)) AS honorario_minimo,
    ROUND(MAX(a.honorario)) AS honorario_maximo

FROM profesional p
JOIN asesoria a 
        ON p.id_profesional = a.id_profesional
JOIN profesion pr 
        ON p.cod_profesion = pr.cod_profesion
LEFT JOIN comuna c
        ON p.cod_comuna = c.cod_comuna

 --  Restricción: Asesorías finalizadas en abril del año pasado

WHERE EXTRACT(MONTH FROM a.fin_asesoria) = 4
  AND EXTRACT(YEAR  FROM a.fin_asesoria) = (EXTRACT(YEAR FROM SYSDATE) - 1)

GROUP BY 
    p.id_profesional,
    p.appaterno, p.apmaterno, p.nombre,
    pr.nombre_profesion,
    c.nom_comuna;

COMMIT;

-- SELECT final

SELECT *
FROM REPORTE_MES
ORDER BY id_prof ASC;





-- ==================================
-- Caso 3: Modificación de Honorarios
-- ==================================

-- Proceso de Cálculo de Honorarios ANTES de la modificación
SELECT
    ROUND(SUM(a.honorario)) AS "HONORARIO",
    p.id_profesional AS "ID_PROFESIONAL",
    p.numrun_prof AS "NUMRUN_PROF",
    p.sueldo AS "SUELDO"
FROM profesional p
JOIN asesoria a
    ON p.id_profesional = a.id_profesional
WHERE EXTRACT(MONTH FROM a.fin_asesoria) = 3
  AND EXTRACT(YEAR  FROM a.fin_asesoria) =
        (EXTRACT(YEAR FROM SYSDATE) - 1)
GROUP BY
    p.id_profesional,
    p.numrun_prof,
    p.sueldo
ORDER BY p.id_profesional;

-- Actualizacion
UPDATE profesional p
SET p.sueldo =
    ROUND(
        p.sueldo *
        (
            SELECT CASE
                WHEN SUM(a.honorario) < 1000000 THEN 1.10
                ELSE 1.15
            END
            FROM asesoria a
            WHERE a.id_profesional = p.id_profesional
              AND EXTRACT(MONTH FROM a.fin_asesoria) = 3
              AND EXTRACT(YEAR  FROM a.fin_asesoria) = (EXTRACT(YEAR FROM SYSDATE) - 1)
            GROUP BY a.id_profesional
        )
    )
WHERE p.id_profesional IN (
    SELECT a.id_profesional
    FROM asesoria a
    WHERE EXTRACT(MONTH FROM a.fin_asesoria) = 3
      AND EXTRACT(YEAR  FROM a.fin_asesoria) = (EXTRACT(YEAR FROM SYSDATE) - 1)
);

COMMIT;

--Proceso de Cálculo de Honorarios DESPUÉS de la modificación
SELECT
    ROUND(SUM(a.honorario)) AS "HONORARIO",
    p.id_profesional AS "ID_PROFESIONAL",
    p.numrun_prof AS "NUMRUN_PROF",
    p.sueldo AS "SUELDO"
FROM profesional p
JOIN asesoria a
    ON p.id_profesional = a.id_profesional
WHERE EXTRACT(MONTH FROM a.fin_asesoria) = 3
  AND EXTRACT(YEAR  FROM a.fin_asesoria) =
        (EXTRACT(YEAR FROM SYSDATE) - 1)
GROUP BY
    p.id_profesional,
    p.numrun_prof,
    p.sueldo
ORDER BY p.id_profesional;
