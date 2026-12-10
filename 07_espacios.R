# =====================================================================
# Base de resultados electorales por sección (2011-2025) · 07: espacios
# Carga los espacios políticos y asigna a cada agrupación su espacio.
# La clasificación sale de la hoja "Lista → fuerza 2011-2025" del Excel
# de equivalencias, exportada a CSV. Cada lista del Excel se cruza por
# nombre con las agrupaciones de la base.
# Requisitos: haber corrido 06_carga.R y tener en datos/ el archivo
# equivalencias_espacios.csv (Excel > Guardar como > CSV UTF-8).
# =====================================================================

library(DBI)
library(dplyr)

carpeta <- "C:/Users/leper/Documents/TF-elecciones/datos"

# Para comparar nombres sin que molesten mayúsculas, tildes o puntos
# (la misma función de 02_catalogo.R)
normalizar <- function(x) {
  x <- chartr("\u00e1\u00e9\u00ed\u00f3\u00fa\u00fc\u00f1\u00c1\u00c9\u00cd\u00d3\u00da\u00dc\u00d1",
              "aeiouunAEIOUUN", x)          # saca tildes y eñes
  x <- toupper(trimws(x))
  x <- gsub("\\.$", "", x)          # saca el punto final
  gsub("\\s+", " ", x)
}


# 1. Leer la clasificación del Excel ------------------------------------

# Excel en castellano guarda el CSV separado por punto y coma
excel <- read.csv(file.path(carpeta, "equivalencias_espacios.csv"), sep = ";",
                  fileEncoding = "UTF-8-BOM", check.names = FALSE)

# Se pasan cargo e instancia a los códigos de la base
excel <- data.frame(
  anio      = excel[["Año"]],
  tipo      = ifelse(excel$Instancia == "Balotaje", 3, 2),
  id_cargo  = ifelse(excel$Cargo == "Presidente", 1, 3),
  provincia = excel$Provincia,
  lista     = excel$Lista,
  espacio   = excel$Fuerza
)

nrow(excel)   # 1765 listas


# 2. Pasar el nombre de la provincia al código de distrito --------------

con <- dbConnect(RPostgres::Postgres(), dbname = "Elecciones", bigint = "numeric")

distritos <- dbGetQuery(con, "SELECT id AS id_distrito, nombre AS provincia FROM distritos")

# Dos distritos tienen en el Excel un nombre más corto que en la base
distritos$provincia[distritos$id_distrito == 1]  <- "CABA"
distritos$provincia[distritos$id_distrito == 24] <- "Tierra del Fuego"

distritos$clave_prov <- normalizar(distritos$provincia)
excel$clave_prov     <- normalizar(excel$provincia)

excel <- left_join(excel, distritos[, c("clave_prov", "id_distrito")], by = "clave_prov")

# Control: ¿quedó alguna provincia sin código? Tiene que dar 0 filas.
excel |> filter(is.na(id_distrito)) |> distinct(provincia)


# 3. Cruzar cada agrupación de la base con su lista del Excel ------------

# Agrupaciones de la base, una fila por cada cargo en que tuvieron votos
base <- dbGetQuery(con, "
  SELECT DISTINCT a.anio, a.tipo, a.id_distrito, a.id AS id_agrupacion, a.nombre, r.id_cargo
  FROM agrupaciones a
  JOIN resultados_seccion r ON r.anio = a.anio AND r.tipo = a.tipo
                           AND r.id_distrito = a.id_distrito AND r.id_agrupacion = a.id")

base$clave  <- normalizar(base$nombre)
excel$clave <- normalizar(excel$lista)

base <- left_join(base, excel[, c("anio", "tipo", "id_cargo", "id_distrito", "clave", "espacio")],
                  by = c("anio", "tipo", "id_cargo", "id_distrito", "clave"))

# Control 1: agrupaciones de la base sin lista en el Excel.
# Salen 2: "Frente NOS" (Santa Fe 2019) y "Principios y Convicción"
# (Formosa 2021, que en el Excel figura abreviada). Las dos van a Otros.
base |> filter(is.na(espacio))
base$espacio[is.na(base$espacio)] <- "Otros"

# Control 2: listas del Excel sin agrupación en la base.
# Sale 1: "Partido Principios y Convicc." (Formosa 2021), la misma del control 1.
anti_join(excel, base, by = c("anio", "tipo", "id_cargo", "id_distrito", "clave"))


# 4. Un espacio por agrupación ------------------------------------------

# En la base el espacio va en agrupaciones, que no distingue cargo
agrupacion_espacio <- base |> distinct(anio, tipo, id_distrito, id_agrupacion, espacio)

# Control 3: agrupaciones con más de un espacio (uno por cargo).
# Sale 1: el FAP de Santa Fe 2011 (0134), presidente y diputados.
# Se decide asignarle el espacio nacional del FAP en los dos cargos.
agrupacion_espacio |> count(anio, tipo, id_distrito, id_agrupacion) |> filter(n > 1)

agrupacion_espacio <- agrupacion_espacio |>
  filter(!(anio == 2011 & id_distrito == 21 & id_agrupacion == "0134" &
           espacio != "FAP / FPCyS (2011-2013)"))

nrow(agrupacion_espacio)   # tiene que dar 1653, una por agrupación


# 5. Armar la tabla de espacios y darle un código a cada uno ------------

espacios <- agrupacion_espacio |>
  distinct(espacio) |>
  arrange(espacio) |>
  mutate(id = row_number())

nrow(espacios)   # 53

agrupacion_espacio <- left_join(agrupacion_espacio, espacios, by = "espacio")


# 6. Cargar en PostgreSQL ----------------------------------------------

# Primero, a tablas de carga (stg_)
dbWriteTable(con, "stg_espacios",      espacios,           overwrite = TRUE)
dbWriteTable(con, "stg_equiv_espacio", agrupacion_espacio, overwrite = TRUE)

# Si ya había espacios asignados, se vacían (primero la columna que los usa)
dbExecute(con, "UPDATE agrupaciones SET id_espacio = NULL")
dbExecute(con, "DELETE FROM espacios_politicos")

# Los espacios, de la tabla de carga a la definitiva
dbExecute(con, "
  INSERT INTO espacios_politicos (id, nombre)
  SELECT id, espacio
  FROM stg_espacios")

# Cada agrupación recibe su espacio: se actualiza la fila de agrupaciones
# que coincide en elección, distrito y código con la tabla de carga
dbExecute(con, "
  UPDATE agrupaciones a
  SET id_espacio = s.id
  FROM stg_equiv_espacio s
  WHERE a.anio = s.anio AND a.tipo = s.tipo
    AND a.id_distrito = s.id_distrito AND a.id = s.id_agrupacion")

# Las tablas de carga ya no hacen falta
dbExecute(con, "DROP TABLE stg_espacios, stg_equiv_espacio")


# 7. Verificar ----------------------------------------------------------

# Agrupaciones sin espacio: tiene que dar 0
dbGetQuery(con, "SELECT COUNT(*) AS sin_espacio FROM agrupaciones WHERE id_espacio IS NULL")

# Votos a presidente por espacio, primera vuelta 2023 (total país)
dbGetQuery(con, "
  SELECT e.nombre, SUM(r.votos) AS votos
  FROM resultados_seccion r
  JOIN agrupaciones a ON r.anio = a.anio AND r.tipo = a.tipo
                     AND r.id_distrito = a.id_distrito AND r.id_agrupacion = a.id
  JOIN espacios_politicos e ON a.id_espacio = e.id
  WHERE r.anio = 2023 AND r.tipo = 2 AND r.id_cargo = 1
  GROUP BY e.nombre
  ORDER BY votos DESC")

dbDisconnect(con)
