-- =====================================================================
-- Base de resultados electorales por sección (2011-2025) · 09: preguntas
-- Una consulta por cada pregunta del trabajo, sobre las vistas de 08.
-- Requisitos: haber corrido 08_vistas.sql.
-- Códigos: tipo 2 = elección general, tipo 3 = segunda vuelta (balotaje);
--          id_cargo 1 = presidente, id_cargo 3 = diputados nacionales.
-- =====================================================================


-- Pregunta 1 ------------------------------------------------------------
-- ¿Cómo evolucionó el voto a diputados de cada espacio político en el
-- país entre 2011 y 2025?
-- Porcentaje sobre los votos positivos del país. Una fila por espacio y
-- una columna por año. Solo para esta tabla nacional, las fuerzas
-- provinciales se juntan en una fila y los espacios que nunca llegaron
-- al 5% nacional van a Otros; en la base cada espacio sigue separado.

SELECT CASE
         WHEN e.espacio LIKE 'Fuerza provincial%' THEN 'Fuerzas provinciales'
         WHEN e.espacio IN ('Peronismo', 'JxC (UCR + PRO + CC)', 'LLA',
                            'Massa (FR 2013 / UNA 2015 / 1País 2017)',
                            'FAP / FPCyS (2011-2013)', 'Provincias Unidas',
                            'FIT-U', 'Consenso Federal') THEN e.espacio
         ELSE 'Otros'
       END AS espacio_nacional,
       SUM(CASE WHEN e.anio = 2011 THEN ROUND(100.0 * e.votos / p.positivos, 2) END) AS "2011",
       SUM(CASE WHEN e.anio = 2013 THEN ROUND(100.0 * e.votos / p.positivos, 2) END) AS "2013",
       SUM(CASE WHEN e.anio = 2015 THEN ROUND(100.0 * e.votos / p.positivos, 2) END) AS "2015",
       SUM(CASE WHEN e.anio = 2017 THEN ROUND(100.0 * e.votos / p.positivos, 2) END) AS "2017",
       SUM(CASE WHEN e.anio = 2019 THEN ROUND(100.0 * e.votos / p.positivos, 2) END) AS "2019",
       SUM(CASE WHEN e.anio = 2021 THEN ROUND(100.0 * e.votos / p.positivos, 2) END) AS "2021",
       SUM(CASE WHEN e.anio = 2023 THEN ROUND(100.0 * e.votos / p.positivos, 2) END) AS "2023",
       SUM(CASE WHEN e.anio = 2025 THEN ROUND(100.0 * e.votos / p.positivos, 2) END) AS "2025"
FROM v_votos_espacio_pais e
INNER JOIN v_positivos_pais p
  ON p.anio = e.anio AND p.tipo = e.tipo AND p.id_cargo = e.id_cargo
WHERE e.id_cargo = 3 AND e.tipo = 2
GROUP BY espacio_nacional
ORDER BY SUM(e.votos) DESC;


-- Pregunta 2 ------------------------------------------------------------
-- ¿Cómo evolucionó la participación electoral entre 2011 y 2025?
-- Diputados (el único cargo que se vota en todas las elecciones generales).

SELECT anio,
       CASE WHEN anio IN (2011, 2015, 2019, 2023) THEN 'Presidencial'
            ELSE 'Legislativa' END AS tipo_eleccion,
       SUM(electores) AS electores,
       SUM(votantes)  AS votantes,
       ROUND(100.0 * SUM(votantes) / SUM(electores), 2) AS pct_participacion
FROM v_totales_seccion
WHERE id_cargo = 3 AND tipo = 2
GROUP BY anio
ORDER BY anio;


-- Pregunta 3 ------------------------------------------------------------
-- ¿En qué provincias fue más baja la participación en 2025, y cómo venían
-- en elecciones anteriores?
-- Una fila por provincia y una columna por año, de menor a mayor en 2025.

SELECT d.nombre AS provincia,
       ROUND(100.0 * SUM(CASE WHEN t.anio = 2011 THEN t.votantes END) / SUM(CASE WHEN t.anio = 2011 THEN t.electores END), 2) AS "2011",
       ROUND(100.0 * SUM(CASE WHEN t.anio = 2013 THEN t.votantes END) / SUM(CASE WHEN t.anio = 2013 THEN t.electores END), 2) AS "2013",
       ROUND(100.0 * SUM(CASE WHEN t.anio = 2015 THEN t.votantes END) / SUM(CASE WHEN t.anio = 2015 THEN t.electores END), 2) AS "2015",
       ROUND(100.0 * SUM(CASE WHEN t.anio = 2017 THEN t.votantes END) / SUM(CASE WHEN t.anio = 2017 THEN t.electores END), 2) AS "2017",
       ROUND(100.0 * SUM(CASE WHEN t.anio = 2019 THEN t.votantes END) / SUM(CASE WHEN t.anio = 2019 THEN t.electores END), 2) AS "2019",
       ROUND(100.0 * SUM(CASE WHEN t.anio = 2021 THEN t.votantes END) / SUM(CASE WHEN t.anio = 2021 THEN t.electores END), 2) AS "2021",
       ROUND(100.0 * SUM(CASE WHEN t.anio = 2023 THEN t.votantes END) / SUM(CASE WHEN t.anio = 2023 THEN t.electores END), 2) AS "2023",
       ROUND(100.0 * SUM(CASE WHEN t.anio = 2025 THEN t.votantes END) / SUM(CASE WHEN t.anio = 2025 THEN t.electores END), 2) AS "2025"
FROM v_totales_seccion t
INNER JOIN distritos d ON d.id = t.id_distrito
WHERE t.tipo = 2 AND t.id_cargo = 3
GROUP BY d.nombre
ORDER BY "2025";


-- Pregunta 4 ------------------------------------------------------------
-- ¿Cómo varía el voto en blanco para diputados entre elecciones
-- presidenciales y legislativas?
-- Elecciones generales. Se compara con el voto en blanco para presidente
-- en los mismos años (porcentajes sobre los votantes de cada cargo).

SELECT anio,
       CASE WHEN anio IN (2011, 2015, 2019, 2023) THEN 'Presidencial'
            ELSE 'Legislativa' END AS tipo_eleccion,
       SUM(CASE WHEN id_cargo = 3 THEN blancos END) AS blancos_diputados,
       ROUND(100.0 * SUM(CASE WHEN id_cargo = 3 THEN blancos END)
                   / SUM(CASE WHEN id_cargo = 3 THEN votantes END), 2) AS pct_blancos_diputados,
       SUM(CASE WHEN id_cargo = 1 THEN blancos END) AS blancos_presidente,
       ROUND(100.0 * SUM(CASE WHEN id_cargo = 1 THEN blancos END)
                   / SUM(CASE WHEN id_cargo = 1 THEN votantes END), 2) AS pct_blancos_presidente
FROM v_totales_seccion
WHERE tipo = 2
GROUP BY anio
ORDER BY anio;


-- Pregunta 5 ------------------------------------------------------------
-- En el balotaje de 2023, ¿en qué provincias creció más el voto a Milei
-- respecto de la primera vuelta?

SELECT d.nombre AS provincia,
       MAX(CASE WHEN e.tipo = 2 THEN e.votos END) AS votos_primera,
       MAX(CASE WHEN e.tipo = 2 THEN ROUND(100.0 * e.votos / p.positivos, 2) END) AS pct_primera,
       MAX(CASE WHEN e.tipo = 3 THEN e.votos END) AS votos_balotaje,
       MAX(CASE WHEN e.tipo = 3 THEN ROUND(100.0 * e.votos / p.positivos, 2) END) AS pct_balotaje,
       MAX(CASE WHEN e.tipo = 3 THEN ROUND(100.0 * e.votos / p.positivos, 2) END)
     - MAX(CASE WHEN e.tipo = 2 THEN ROUND(100.0 * e.votos / p.positivos, 2) END) AS diferencia_puntos
FROM v_votos_espacio_provincia e
INNER JOIN v_positivos_provincia p
  ON p.anio = e.anio AND p.tipo = e.tipo
 AND p.id_cargo = e.id_cargo AND p.id_distrito = e.id_distrito
INNER JOIN distritos d ON d.id = e.id_distrito
WHERE e.anio = 2023 AND e.id_cargo = 1 AND e.espacio = 'LLA'
GROUP BY d.nombre
ORDER BY diferencia_puntos DESC;


-- Pregunta 6 ------------------------------------------------------------
-- ¿En qué provincias tienen más peso las fuerzas provinciales?
-- Diputados, elecciones generales. Se suman todas las fuerzas provinciales
-- de cada provincia; los positivos se toman una sola vez (MAX)
-- porque se repiten en cada fila de fuerza provincial.

SELECT d.nombre AS provincia,
       ROUND(100.0 * SUM(CASE WHEN e.anio = 2011 THEN e.votos END) / MAX(CASE WHEN e.anio = 2011 THEN p.positivos END), 2) AS "2011",
       ROUND(100.0 * SUM(CASE WHEN e.anio = 2013 THEN e.votos END) / MAX(CASE WHEN e.anio = 2013 THEN p.positivos END), 2) AS "2013",
       ROUND(100.0 * SUM(CASE WHEN e.anio = 2015 THEN e.votos END) / MAX(CASE WHEN e.anio = 2015 THEN p.positivos END), 2) AS "2015",
       ROUND(100.0 * SUM(CASE WHEN e.anio = 2017 THEN e.votos END) / MAX(CASE WHEN e.anio = 2017 THEN p.positivos END), 2) AS "2017",
       ROUND(100.0 * SUM(CASE WHEN e.anio = 2019 THEN e.votos END) / MAX(CASE WHEN e.anio = 2019 THEN p.positivos END), 2) AS "2019",
       ROUND(100.0 * SUM(CASE WHEN e.anio = 2021 THEN e.votos END) / MAX(CASE WHEN e.anio = 2021 THEN p.positivos END), 2) AS "2021",
       ROUND(100.0 * SUM(CASE WHEN e.anio = 2023 THEN e.votos END) / MAX(CASE WHEN e.anio = 2023 THEN p.positivos END), 2) AS "2023",
       ROUND(100.0 * SUM(CASE WHEN e.anio = 2025 THEN e.votos END) / MAX(CASE WHEN e.anio = 2025 THEN p.positivos END), 2) AS "2025"
FROM v_votos_espacio_provincia e
INNER JOIN v_positivos_provincia p
  ON p.anio = e.anio AND p.tipo = e.tipo
 AND p.id_cargo = e.id_cargo AND p.id_distrito = e.id_distrito
INNER JOIN distritos d ON d.id = e.id_distrito
WHERE e.id_cargo = 3 AND e.tipo = 2 AND e.espacio LIKE 'Fuerza provincial%'
GROUP BY d.nombre
ORDER BY SUM(e.votos) DESC;
