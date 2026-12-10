# =====================================================================
# Base de resultados electorales por sección (2011-2025) · 04: Parquet
# Lee los archivos por mesa de cada elección, se queda con presidente y
# diputados nacionales, unifica las columnas y guarda un Parquet por
# elección, listo para subir a BigQuery.
# Requisitos: haber corrido 03_archivos_mesa.R.
# =====================================================================

library(arrow)
library(dplyr)

carpeta <- "C:/Users/leper/Documents/TF-elecciones/datos"

# Archivo de resultados de cada elección (tipo: 2 = general, 3 = segunda vuelta)
elecciones <- data.frame(
  anio = c(2011, 2013, 2015, 2015, 2017, 2019, 2021, 2023, 2023, 2025),
  tipo = c(2, 2, 2, 3, 2, 2, 2, 2, 3, 2),
  archivo = c(
    "2011/2011_Generales/ResultadosElectorales.csv",
    "2013/2013_Generales/ResultadosElectorales.csv",
    "2015/2015_Generales/ResultadosElectorales.csv",
    "2015/2015_Ballotage/ResultadosElectorales.csv",
    "2017/2017_Generales/ResultadosElectorales.csv",
    "2019/2019_Generales/ResultadosElectorales.csv",
    "2021/2021_Generales/ResultadosElectorales.csv",
    "2023/2023_Generales/ResultadoElectorales_2023_Generales.csv",
    "2023/2023_segundavuelta/ResultadosElectorales_2023_SegundaVuelta.csv",
    "2025/resultados2025.csv"
  )
)

dir.create(file.path(carpeta, "parquet"), showWarnings = FALSE)

for (i in seq_len(nrow(elecciones))) {
  e <- elecciones[i, ]
  ruta <- file.path(carpeta, "archivos_mesa", e$archivo)
  message("Elección ", e$anio, " (tipo ", e$tipo, ")")
  anio_e <- as.integer(e$anio)
  tipo_e <- as.integer(e$tipo)

  # 1. Todas las columnas como texto.
  #    Las columnas se buscan por nombre, porque el orden cambia según el año.
  columnas <- names(open_dataset(ruta, format = "csv"))
  esquema  <- do.call(schema, setNames(rep(list(string()), length(columnas)), columnas))
  mesas    <- open_dataset(ruta, format = "csv", schema = esquema, skip = 1)

  # 2. Solo presidente (1) y diputados nacionales (3), con los mismos nombres
  #    de columna para todos los años. Los espacios sobrantes ("0557 ") se
  #    sacan después, en BigQuery, con TRIM().
  resultado <- mesas |>
    filter(cargo_id %in% c("1", "3", "01", "03")) |>
    select(id_distrito       = distrito_id,
           id_seccion_dine   = seccion_id,
           id_circuito       = circuito_id,
           id_mesa           = mesa_id,
           mesa_tipo,
           mesa_electores,
           id_cargo          = cargo_id,
           id_agrupacion     = agrupacion_id,
           nombre_agrupacion = agrupacion_nombre,
           votos_tipo,
           votos             = votos_cantidad) |>
    mutate(anio = anio_e, tipo = tipo_e)

  # 3. Un Parquet por elección. write_dataset lo escribe por partes, sin
  #    cargar el archivo entero en la memoria de R.
  write_dataset(resultado, file.path(carpeta, "parquet"), format = "parquet",
                basename_template = paste0("mesas_", e$anio, "_", e$tipo, "_{i}.parquet"),
                existing_data_behavior = "overwrite")
}


# 4. Revisión: filas, tamaño y tipos de voto de cada elección -------------

for (f in list.files(file.path(carpeta, "parquet"), full.names = TRUE)) {
  p <- open_dataset(f)
  cat("\n==", basename(f), "-", nrow(p), "filas -", round(file.size(f) / 1e6, 1), "MB\n")
  print(p |> count(id_cargo, votos_tipo) |> arrange(id_cargo, votos_tipo) |> collect())
}
