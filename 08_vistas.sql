-- =====================================================================
-- Base de resultados electorales por sección (2011-2025) · 08: vistas
-- Vistas con los cálculos que se repiten en las preguntas del trabajo.
-- Cada vista trae los valores absolutos y sus porcentajes.
-- Requisitos: haber corrido 06_carga.R y 07_espacios.R.
-- =====================================================================

-- Si las vistas ya existían, se borran (primero la que depende de la otra)
DROP VIEW IF EXISTS v_positivos_provincia;
DROP VIEW IF EXISTS v_votos_espacio_provincia;
DROP VIEW IF EXISTS v_positivos_pais;
DROP VIEW IF EXISTS v_votos_espacio_pais;
DROP VIEW IF EXISTS v_pct_espacio;
DROP VIEW IF EXISTS v_votos_espacio;
DROP VIEW IF EXISTS v_totales_seccion;
DROP VIEW IF EXISTS v_positivos_seccion;


-- Vista 1: votos positivos por sección ----------------------------------
-- Suma los votos de todas las agrupaciones en cada elección, sección y cargo.

CREATE VIEW v_positivos_seccion AS
SELECT anio, tipo, id_distrito, id_seccion, id_cargo,
       SUM(votos) AS positivos
FROM resultados_seccion
GROUP BY anio, tipo, id_distrito, id_seccion, id_cargo;

COMMENT ON VIEW v_positivos_seccion IS 'Votos positivos (suma de los votos de todas las agrupaciones) por elección, sección y cargo.';


-- Vista 2: totales por sección -------------------------------------------
-- Junta los votos positivos con los blancos, nulos y demás (totales_seccion)
-- y con los electores (padron_seccion). Trae absolutos y porcentajes.
-- Votantes = positivos + blancos + nulos + recurridos + impugnados + comando.
-- COALESCE(comando, 0): comando es NULL en los años en que no se informa,
-- y una suma con NULL da NULL; así cuenta como 0.

CREATE VIEW v_totales_seccion AS
SELECT t.anio, t.tipo, t.id_distrito, t.id_seccion, t.id_cargo,
       p.electores,
       v.positivos,
       t.blancos, t.nulos, t.recurridos, t.impugnados, t.comando,
       v.positivos + t.blancos + t.nulos + t.recurridos + t.impugnados
         + COALESCE(t.comando, 0) AS votantes,
       ROUND(100.0 * (v.positivos + t.blancos + t.nulos + t.recurridos + t.impugnados
                      + COALESCE(t.comando, 0)) / p.electores, 2) AS pct_participacion,
       ROUND(100.0 * t.blancos / (v.positivos + t.blancos + t.nulos + t.recurridos
                                  + t.impugnados + COALESCE(t.comando, 0)), 2) AS pct_blancos,
       ROUND(100.0 * t.nulos / (v.positivos + t.blancos + t.nulos + t.recurridos
                                + t.impugnados + COALESCE(t.comando, 0)), 2) AS pct_nulos
FROM totales_seccion t
INNER JOIN padron_seccion p
  ON p.anio = t.anio AND p.tipo = t.tipo
 AND p.id_distrito = t.id_distrito AND p.id_seccion = t.id_seccion
INNER JOIN v_positivos_seccion v
  ON v.anio = t.anio AND v.tipo = t.tipo AND v.id_distrito = t.id_distrito
 AND v.id_seccion = t.id_seccion AND v.id_cargo = t.id_cargo;

COMMENT ON VIEW v_totales_seccion IS 'Por elección, sección y cargo: electores, votantes, votos positivos, blancos y nulos, con participación y porcentajes de blancos y nulos sobre los votantes.';


-- Vista 3: votos por espacio político ------------------------------------
-- Suma los votos de las agrupaciones de un mismo espacio en cada
-- elección, sección y cargo. Solo valores absolutos.

CREATE VIEW v_votos_espacio AS
SELECT r.anio, r.tipo, r.id_distrito, r.id_seccion, r.id_cargo,
       e.id AS id_espacio, e.nombre AS espacio,
       SUM(r.votos) AS votos
FROM resultados_seccion r
INNER JOIN agrupaciones a
  ON a.anio = r.anio AND a.tipo = r.tipo
 AND a.id_distrito = r.id_distrito AND a.id = r.id_agrupacion
INNER JOIN espacios_politicos e
  ON e.id = a.id_espacio
GROUP BY r.anio, r.tipo, r.id_distrito, r.id_seccion, r.id_cargo, e.id, e.nombre;

COMMENT ON VIEW v_votos_espacio IS 'Votos de cada espacio político (suma de sus agrupaciones) por elección, sección y cargo.';


-- Vista 4: votos y porcentaje por espacio político -------------------------
-- Junta la vista 3 con los votos positivos (vista 1) y calcula el
-- porcentaje de cada espacio sobre los votos positivos de la sección.

CREATE VIEW v_pct_espacio AS
SELECT ve.anio, ve.tipo, ve.id_distrito, ve.id_seccion, ve.id_cargo,
       ve.id_espacio, ve.espacio,
       ve.votos,
       vp.positivos,
       ROUND(100.0 * ve.votos / vp.positivos, 2) AS pct_votos
FROM v_votos_espacio ve
INNER JOIN v_positivos_seccion vp
  ON vp.anio = ve.anio AND vp.tipo = ve.tipo AND vp.id_distrito = ve.id_distrito
 AND vp.id_seccion = ve.id_seccion AND vp.id_cargo = ve.id_cargo;

COMMENT ON VIEW v_pct_espacio IS 'Votos de cada espacio político y su porcentaje sobre los votos positivos, por elección, sección y cargo.';


-- Vista 5: votos por espacio político en todo el país -------------------
-- Suma la vista 3 sobre todas las secciones del país.

CREATE VIEW v_votos_espacio_pais AS
SELECT anio, tipo, id_cargo, id_espacio, espacio,
       SUM(votos) AS votos
FROM v_votos_espacio
GROUP BY anio, tipo, id_cargo, id_espacio, espacio;

COMMENT ON VIEW v_votos_espacio_pais IS 'Votos de cada espacio político en todo el país, por elección y cargo.';


-- Vista 6: votos positivos en todo el país ---------------------------------
-- Suma la vista 1 sobre todas las secciones del país. Es el total contra el
-- que se calcula el porcentaje nacional de cada espacio.

CREATE VIEW v_positivos_pais AS
SELECT anio, tipo, id_cargo,
       SUM(positivos) AS positivos
FROM v_positivos_seccion
GROUP BY anio, tipo, id_cargo;

COMMENT ON VIEW v_positivos_pais IS 'Votos positivos en todo el país, por elección y cargo.';


-- Vista 7: votos por espacio político en cada provincia ----------------
-- Suma la vista 3 sobre todas las secciones de cada provincia.

CREATE VIEW v_votos_espacio_provincia AS
SELECT anio, tipo, id_cargo, id_distrito, id_espacio, espacio,
       SUM(votos) AS votos
FROM v_votos_espacio
GROUP BY anio, tipo, id_cargo, id_distrito, id_espacio, espacio;

COMMENT ON VIEW v_votos_espacio_provincia IS 'Votos de cada espacio político en cada provincia, por elección y cargo.';


-- Vista 8: votos positivos en cada provincia -----------------------------
-- Suma la vista 1 sobre todas las secciones de cada provincia.

CREATE VIEW v_positivos_provincia AS
SELECT anio, tipo, id_cargo, id_distrito,
       SUM(positivos) AS positivos
FROM v_positivos_seccion
GROUP BY anio, tipo, id_cargo, id_distrito;

COMMENT ON VIEW v_positivos_provincia IS 'Votos positivos en cada provincia, por elección y cargo.';
