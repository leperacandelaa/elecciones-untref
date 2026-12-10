# =====================================================================
# Base de resultados electorales por sección (2011-2025) · 02: catálogo
# Baja el catálogo de la API de la DINE (distritos y secciones de cada
# año) y carga las tablas distritos, secciones y equivalencias_secciones.
# Requisitos: haber corrido 01_tablas.sql y tener el .Renviron con los
# datos de conexión.
# =====================================================================

library(httr2)
library(DBI)

API   <- "https://resultados.mininterior.gob.ar/api"
anios <- c(2011, 2013, 2015, 2017, 2019, 2021, 2023, 2025)


# 1. Bajar el catálogo de cada año --------------------------------------

# Una consulta por año, con una pausa de 2 segundos entre cada una.
# De cada año tomo la elección general (IdEleccion 2) y el cargo de
# diputados (IdCargo "3"), que está en todos los años y distritos.

filas <- list()

for (anio in anios) {
  menu <- request(API) |>
    req_url_path_append("menu") |>
    req_url_query("año" = anio) |>
    req_timeout(60) |>
    req_perform() |>
    resp_body_json()

  general   <- Filter(function(e) e$IdEleccion == 2, menu)[[1]]
  diputados <- Filter(function(c) c$IdCargo == "3", general$Cargos)[[1]]

  for (d in diputados$Distritos) {
    if (d$IdDistrito == 0) next              # 0 = total del país
    for (sp in d$SeccionesProvinciales) {
      for (s in sp$Secciones) {
        filas[[length(filas) + 1]] <- data.frame(
          anio                  = anio,
          id_distrito           = d$IdDistrito,
          distrito              = d$Distrito,
          id_seccion_provincial = if (is.null(sp$IDSeccionProvincial)) NA else sp$IDSeccionProvincial,
          id_seccion_dine       = s$IdSeccion,
          nombre_dine           = if (is.null(s$Seccion)) "" else s$Seccion
        )
      }
    }
  }
  Sys.sleep(2)
}

catalogo <- do.call(rbind, filas)
table(catalogo$anio)        # secciones por año: entre 527 y 531


# 2. Distritos y secciones: la numeración de 2023 ----------------------

distritos <- unique(catalogo[catalogo$anio == 2023, c("id_distrito", "distrito")])
names(distritos) <- c("id", "nombre")

secciones <- catalogo[catalogo$anio == 2023,
                      c("id_distrito", "id_seccion_dine", "nombre_dine", "id_seccion_provincial")]
names(secciones) <- c("id_distrito", "id", "nombre", "id_seccion_provincial")

nrow(distritos)   # 24
nrow(secciones)   # 528


# 3. Equivalencias: qué código usó la DINE cada año --------------------

# Para comparar nombres sin que molesten mayúsculas, tildes o puntos
normalizar <- function(x) {
  x <- chartr("\u00e1\u00e9\u00ed\u00f3\u00fa\u00fc\u00f1\u00c1\u00c9\u00cd\u00d3\u00da\u00dc\u00d1",
              "aeiouunAEIOUUN", x)          # saca tildes y eñes
  x <- toupper(trimws(x))
  x <- gsub("\\.$", "", x)          # saca el punto final ("LA CAPITAL CAMP.")
  gsub("\\s+", " ", x)
}

equivalencias <- catalogo[, c("anio", "id_distrito", "id_seccion_dine", "nombre_dine")]

# Regla general: el código de la DINE no cambió entre años
equivalencias$id_seccion <- equivalencias$id_seccion_dine

# Excepción 1: Santa Fe renumeró sus secciones en 2023.
# Hasta 2021 se busca la sección por su nombre en la numeración de 2023.
# En 2011 y 2013 La Capital y Rosario venían divididas: cada parte va a su departamento.
santa_fe <- secciones[secciones$id_distrito == 21, ]
santa_fe$clave <- normalizar(santa_fe$nombre)

cambios_santa_fe <- c("LA CAPITAL CAMP"    = "LA CAPITAL",
                      "ROSARIO BARR"       = "ROSARIO",
                      "ROSARIO CAMP"       = "ROSARIO",
                      "VILLA CONSTITUCION" = "CONSTITUCION",
                      "NUEVE DE JULIO"     = "9 DE JULIO")

es_santa_fe_vieja <- equivalencias$id_distrito == 21 & equivalencias$anio <= 2021
clave <- normalizar(equivalencias$nombre_dine[es_santa_fe_vieja])
clave <- ifelse(clave %in% names(cambios_santa_fe), cambios_santa_fe[clave], clave)
equivalencias$id_seccion[es_santa_fe_vieja] <- santa_fe$id[match(clave, santa_fe$clave)]

# Excepción 2: en Entre Ríos, la sección 2 de 2011 y 2013 (sin nombre)
# es parte de Paraná: sus circuitos son los de Paraná en 2023.
es_parana <- equivalencias$id_distrito == 8 & equivalencias$id_seccion_dine == 2 &
             equivalencias$anio <= 2013
equivalencias$id_seccion[es_parana] <- 1


# 4. Controles antes de cargar -----------------------------------------

# a) ¿Quedó alguna sin equivalencia? Tiene que dar 0 filas.
equivalencias[is.na(equivalencias$id_seccion), ]

# b) ¿Todas apuntan a una sección que existe? Tiene que dar 0 filas.
existe <- paste(equivalencias$id_distrito, equivalencias$id_seccion) %in%
          paste(secciones$id_distrito, secciones$id)
equivalencias[!existe, ]

# c) Santa Fe 2019, para revisar a ojo: código y nombre de 2019, y sección asignada
sf_2019 <- equivalencias[equivalencias$id_distrito == 21 & equivalencias$anio == 2019, ]
sf_2019$seccion_2023 <- santa_fe$nombre[match(sf_2019$id_seccion, santa_fe$id)]
sf_2019[order(sf_2019$id_seccion_dine), c("id_seccion_dine", "nombre_dine", "id_seccion", "seccion_2023")]


# 5. Cargar en PostgreSQL ----------------------------------------------

# Los códigos, como enteros (sin esto, una columna vacía se crearía como texto o lógica)
for (col in c("id", "id_distrito", "id_seccion_provincial")) {
  if (col %in% names(distritos)) distritos[[col]] <- as.integer(distritos[[col]])
  if (col %in% names(secciones)) secciones[[col]] <- as.integer(secciones[[col]])
}
for (col in c("anio", "id_distrito", "id_seccion_dine", "id_seccion")) {
  equivalencias[[col]] <- as.integer(equivalencias[[col]])
}

con <- dbConnect(RPostgres::Postgres(), dbname = "Elecciones", bigint = "numeric")

# Primero, a tablas de carga (stg_)
dbWriteTable(con, "stg_distritos",     distritos,     overwrite = TRUE)
dbWriteTable(con, "stg_secciones",     secciones,     overwrite = TRUE)
dbWriteTable(con, "stg_equivalencias", equivalencias, overwrite = TRUE)

# Si se vuelve a correr, borro lo cargado antes (en orden, por las claves foráneas)
dbExecute(con, "DELETE FROM equivalencias_secciones")
dbExecute(con, "DELETE FROM secciones")
dbExecute(con, "DELETE FROM distritos")

# Después, de las tablas de carga a las definitivas
dbExecute(con, "
  INSERT INTO distritos (id, nombre)
  SELECT id, nombre FROM stg_distritos")

dbExecute(con, "
  INSERT INTO secciones (id_distrito, id, nombre, id_seccion_provincial)
  SELECT id_distrito, id, nombre, id_seccion_provincial FROM stg_secciones")

dbExecute(con, "
  INSERT INTO equivalencias_secciones (anio, id_distrito, id_seccion_dine, nombre_dine, id_seccion)
  SELECT anio, id_distrito, id_seccion_dine, nombre_dine, id_seccion FROM stg_equivalencias")

# Las tablas de carga ya no hacen falta: se borran
dbExecute(con, "DROP TABLE stg_distritos, stg_secciones, stg_equivalencias")


# 6. Verificar ---------------------------------------------------------

dbGetQuery(con, "SELECT COUNT(*) AS distritos FROM distritos")     # 24
dbGetQuery(con, "SELECT COUNT(*) AS secciones FROM secciones")     # 528
dbGetQuery(con, "SELECT anio, COUNT(*) AS secciones_dine
                 FROM equivalencias_secciones GROUP BY anio ORDER BY anio")

dbDisconnect(con)
