-- =====================================================================
-- Base de resultados electorales por sección (2011-2025) · 05: BigQuery
-- Suma los datos por mesa (tabla elecciones.mesas) por sección y arma
-- tres tablas, que después se descargan como CSV y se cargan en PostgreSQL.
-- Se corre en BigQuery Studio, un bloque por vez.
--
-- En la tabla mesas todo está como texto: acá se sacan los espacios
-- sobrantes (TRIM) y se pasa a número (SAFE_CAST, que deja NULL en lugar
-- de dar error si un valor no es un número).
-- =====================================================================


-- 0. Control previo: ¿hay valores que no se pueden pasar a número?
--    Las tres columnas tienen que dar 0.
SELECT
  COUNTIF(SAFE_CAST(TRIM(votos) AS INT64) IS NULL)          AS votos_raros,
  COUNTIF(SAFE_CAST(TRIM(id_distrito) AS INT64) IS NULL)    AS distritos_raros,
  COUNTIF(SAFE_CAST(TRIM(id_seccion_dine) AS INT64) IS NULL) AS secciones_raras
FROM elecciones.mesas;


-- 1. Votos de cada agrupación en cada sección -------------------------

CREATE OR REPLACE TABLE elecciones.resultados_seccion AS
SELECT
  anio,
  tipo,
  SAFE_CAST(TRIM(id_distrito) AS INT64)     AS id_distrito,
  SAFE_CAST(TRIM(id_seccion_dine) AS INT64) AS id_seccion_dine,
  SAFE_CAST(TRIM(id_cargo) AS INT64)        AS id_cargo,
  TRIM(id_agrupacion)                       AS id_agrupacion,
  MAX(TRIM(nombre_agrupacion))              AS nombre_agrupacion,
  SUM(SAFE_CAST(TRIM(votos) AS INT64))      AS votos
FROM elecciones.mesas
WHERE UPPER(TRIM(votos_tipo)) = 'POSITIVO'
GROUP BY 1, 2, 3, 4, 5, 6;


-- 2. Votos que no son de una agrupación, por sección y cargo -----------
--    2021 escribe los tipos en plural (BLANCOS, NULOS...): se aceptan las
--    dos formas. El comando queda NULL en las elecciones que no lo informan.

CREATE OR REPLACE TABLE elecciones.totales_seccion AS
WITH base AS (
  SELECT
    anio,
    tipo,
    SAFE_CAST(TRIM(id_distrito) AS INT64)     AS id_distrito,
    SAFE_CAST(TRIM(id_seccion_dine) AS INT64) AS id_seccion_dine,
    SAFE_CAST(TRIM(id_cargo) AS INT64)        AS id_cargo,
    UPPER(TRIM(votos_tipo))                   AS votos_tipo,
    SAFE_CAST(TRIM(votos) AS INT64)           AS votos
  FROM elecciones.mesas
),
con_comando AS (
  -- elecciones cuyos archivos informan votos del Comando Electoral
  SELECT DISTINCT anio, tipo FROM base WHERE votos_tipo = 'COMANDO'
)
SELECT
  b.anio,
  b.tipo,
  b.id_distrito,
  b.id_seccion_dine,
  b.id_cargo,
  SUM(IF(b.votos_tipo IN ('EN BLANCO', 'BLANCOS'), b.votos, 0))      AS blancos,
  SUM(IF(b.votos_tipo IN ('NULO', 'NULOS'), b.votos, 0))             AS nulos,
  SUM(IF(b.votos_tipo IN ('RECURRIDO', 'RECURRIDOS'), b.votos, 0))   AS recurridos,
  IF(MAX(c.anio) IS NULL, NULL,
     SUM(IF(b.votos_tipo = 'COMANDO', b.votos, 0)))                  AS comando,
  SUM(IF(b.votos_tipo IN ('IMPUGNADO', 'IMPUGNADOS'), b.votos, 0))   AS impugnados
FROM base b
LEFT JOIN con_comando c ON b.anio = c.anio AND b.tipo = c.tipo
GROUP BY 1, 2, 3, 4, 5;


-- 3. Padrón: electores y mesas de cada sección -------------------------
--    Los electores de una mesa se repiten en cada fila de esa mesa: primero
--    se deja una fila por mesa y después se suma.

CREATE OR REPLACE TABLE elecciones.padron_seccion AS
WITH mesas_unicas AS (
  SELECT
    anio,
    tipo,
    SAFE_CAST(TRIM(id_distrito) AS INT64)     AS id_distrito,
    SAFE_CAST(TRIM(id_seccion_dine) AS INT64) AS id_seccion_dine,
    TRIM(id_circuito)                         AS id_circuito,
    TRIM(id_mesa)                             AS id_mesa,
    TRIM(mesa_tipo)                           AS mesa_tipo,
    MAX(SAFE_CAST(TRIM(mesa_electores) AS INT64)) AS electores
  FROM elecciones.mesas
  GROUP BY 1, 2, 3, 4, 5, 6, 7
)
SELECT
  anio,
  tipo,
  id_distrito,
  id_seccion_dine,
  SUM(electores) AS electores,
  COUNT(*)       AS mesas
FROM mesas_unicas
GROUP BY 1, 2, 3, 4;


-- 4. Verificación con la Comuna 1 (presidente, generales 2023) ---------
--    Valores conocidos: JxC 45.975, UxP 38.645, LLA 25.657, FIT 3.981,
--    Hacemos 3.230; blancos 2.456, nulos 949, recurridos 33, comando 309,
--    impugnados 15; 176.202 electores y 515 mesas.

SELECT nombre_agrupacion, votos
FROM elecciones.resultados_seccion
WHERE anio = 2023 AND tipo = 2 AND id_cargo = 1 AND id_distrito = 1 AND id_seccion_dine = 1
ORDER BY votos DESC;

SELECT blancos, nulos, recurridos, comando, impugnados
FROM elecciones.totales_seccion
WHERE anio = 2023 AND tipo = 2 AND id_cargo = 1 AND id_distrito = 1 AND id_seccion_dine = 1;

SELECT electores, mesas
FROM elecciones.padron_seccion
WHERE anio = 2023 AND tipo = 2 AND id_distrito = 1 AND id_seccion_dine = 1;


-- 5. Resumen por elección: secciones, filas y comando vacío ------------

SELECT anio, tipo, COUNT(*) AS filas, COUNT(DISTINCT id_distrito) AS distritos,
       COUNTIF(comando IS NULL) AS sin_comando
FROM elecciones.totales_seccion
GROUP BY anio, tipo
ORDER BY anio, tipo;
