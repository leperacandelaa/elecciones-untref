# =====================================================================
# Base de resultados electorales por sección (2011-2025) · 06: carga
# Lee las tres tablas resumidas por sección que se descargaron de
# BigQuery, traduce los códigos de sección con las equivalencias y carga
# agrupaciones, resultados_seccion, totales_seccion y padron_seccion.
# Requisitos: haber corrido 01_tablas.sql y 02_catalogo.R, y tener en
# datos/bigquery los tres CSV descargados de BigQuery.
# =====================================================================

library(DBI)
library(dplyr)

carpeta <- "C:/Users/leper/Documents/TF-elecciones/datos/bigquery"


# 1. Leer los CSV de BigQuery ------------------------------------------

# El código de agrupación se lee como texto ("0132" no es lo mismo que 132)
resultados <- read.csv(file.path(carpeta, "resultados_seccion.csv"),
                       colClasses = c(id_agrupacion = "character"), encoding = "UTF-8")
totales    <- read.csv(file.path(carpeta, "totales_seccion.csv"))
padron     <- read.csv(file.path(carpeta, "padron_seccion.csv"))

nrow(resultados); nrow(totales); nrow(padron)


# 2. Traducir los códigos de sección con las equivalencias -------------

con <- dbConnect(RPostgres::Postgres(), dbname = "Elecciones", bigint = "numeric")

equivalencias <- dbGetQuery(con,
  "SELECT anio, id_distrito, id_seccion_dine, id_seccion FROM equivalencias_secciones")

resultados <- left_join(resultados, equivalencias, by = c("anio", "id_distrito", "id_seccion_dine"))
totales    <- left_join(totales,    equivalencias, by = c("anio", "id_distrito", "id_seccion_dine"))
padron     <- left_join(padron,     equivalencias, by = c("anio", "id_distrito", "id_seccion_dine"))

# Control: ¿quedó alguna sección sin equivalencia? Tiene que dar 0 filas.
padron |> filter(is.na(id_seccion)) |> distinct(anio, tipo, id_distrito, id_seccion_dine)

# Si varias secciones de la DINE corresponden a una misma sección de la base
# (pasa en 2011 y 2013), se suman. El comando queda NULL donde no hay dato.
resultados <- resultados |>
  group_by(anio, tipo, id_distrito, id_seccion, id_agrupacion, id_cargo) |>
  summarise(nombre_agrupacion = first(nombre_agrupacion), votos = sum(votos), .groups = "drop")

totales <- totales |>
  group_by(anio, tipo, id_distrito, id_seccion, id_cargo) |>
  summarise(blancos = sum(blancos), nulos = sum(nulos), recurridos = sum(recurridos),
            comando = sum(comando), impugnados = sum(impugnados), .groups = "drop")

padron <- padron |>
  group_by(anio, tipo, id_distrito, id_seccion) |>
  summarise(electores = sum(electores), mesas = sum(mesas), .groups = "drop")

# Agrupaciones: una fila por elección, distrito y código
agrupaciones <- resultados |>
  group_by(anio, tipo, id_distrito, id_agrupacion) |>
  summarise(nombre = first(nombre_agrupacion), .groups = "drop")

nrow(agrupaciones); nrow(resultados); nrow(totales); nrow(padron)


# 3. Cargar en PostgreSQL ----------------------------------------------

# Primero, a tablas de carga (stg_)
dbWriteTable(con, "stg_agrupaciones", agrupaciones, overwrite = TRUE)
dbWriteTable(con, "stg_resultados",   resultados,   overwrite = TRUE)
dbWriteTable(con, "stg_totales",      totales,      overwrite = TRUE)
dbWriteTable(con, "stg_padron",       padron,       overwrite = TRUE)

# Si ya había datos cargados, se borran (en orden, por las claves foráneas)
dbExecute(con, "DELETE FROM resultados_seccion")
dbExecute(con, "DELETE FROM totales_seccion")
dbExecute(con, "DELETE FROM padron_seccion")
dbExecute(con, "DELETE FROM agrupaciones")

# Después, de las tablas de carga a las definitivas
dbExecute(con, "
  INSERT INTO agrupaciones (anio, tipo, id_distrito, id, nombre)
  SELECT anio, tipo, id_distrito, id_agrupacion, nombre
  FROM stg_agrupaciones")

dbExecute(con, "
  INSERT INTO resultados_seccion (anio, tipo, id_distrito, id_seccion, id_agrupacion, id_cargo, votos)
  SELECT anio, tipo, id_distrito, id_seccion, id_agrupacion, id_cargo, votos
  FROM stg_resultados")

dbExecute(con, "
  INSERT INTO totales_seccion (anio, tipo, id_distrito, id_seccion, id_cargo,
                               blancos, nulos, recurridos, comando, impugnados)
  SELECT anio, tipo, id_distrito, id_seccion, id_cargo,
         blancos, nulos, recurridos, comando, impugnados
  FROM stg_totales")

dbExecute(con, "
  INSERT INTO padron_seccion (anio, tipo, id_distrito, id_seccion, electores, mesas)
  SELECT anio, tipo, id_distrito, id_seccion, electores, mesas
  FROM stg_padron")

# Las tablas de carga ya no hacen falta
dbExecute(con, "DROP TABLE stg_agrupaciones, stg_resultados, stg_totales, stg_padron")


# 4. Verificar ----------------------------------------------------------

# Filas por elección en cada tabla
dbGetQuery(con, "
  SELECT p.anio, p.tipo, COUNT(*) AS secciones,
         (SELECT COUNT(*) FROM totales_seccion t
           WHERE t.anio = p.anio AND t.tipo = p.tipo) AS filas_totales,
         (SELECT COUNT(*) FROM resultados_seccion r
           WHERE r.anio = p.anio AND r.tipo = p.tipo) AS filas_resultados
  FROM padron_seccion p
  GROUP BY p.anio, p.tipo
  ORDER BY p.anio, p.tipo")

# La Comuna 1, presidente 2023: tiene que dar 45975, 38645, 25657, 3981, 3230
dbGetQuery(con, "
  SELECT a.nombre, r.votos
  FROM resultados_seccion r
  JOIN agrupaciones a ON r.anio = a.anio AND r.tipo = a.tipo
                     AND r.id_distrito = a.id_distrito AND r.id_agrupacion = a.id
  WHERE r.anio = 2023 AND r.tipo = 2 AND r.id_cargo = 1
    AND r.id_distrito = 1 AND r.id_seccion = 1
  ORDER BY r.votos DESC")

dbDisconnect(con)
