# =====================================================================
# Base de resultados electorales por sección (2011-2025) · 03: archivos por mesa
# Baja los archivos de resultados por mesa de la DINE (escrutinio provisorio)
# desde el portal de datos abiertos del Ministerio del Interior: generales y
# segundas vueltas de 2011 a 2025, sin las PASO.
# Hace pocas consultas: una a la API del portal por año y una descarga por
# archivo, de a una y con pausas. Si un archivo ya está bajado, no lo vuelve
# a pedir (se puede correr varias veces).
# =====================================================================

library(httr2)

# ---- Configuración ----
anios        <- c(2011, 2013, 2015, 2017, 2019, 2021, 2023, 2025)
carpeta      <- "C:/Users/leper/Documents/TF-elecciones/datos/archivos_mesa"
pausa_seg    <- 10      # pausa entre pedidos al servidor
incluir_paso <- FALSE   # FALSE = no baja las PASO (solo generales y segunda vuelta)

dir.create(carpeta, recursive = TRUE, showWarnings = FALSE)

# API del portal de datos abiertos: devuelve la lista de archivos de cada dataset
api <- "https://datos.mininterior.gob.ar/api/3/action/package_show"

# Nombre (id) del dataset de cada año en ese portal
id_dataset <- function(anio) {
  if (anio == 2025) "elecciones_legislativas_2025"
  else paste0("resultados-provisionales-elecciones-", anio)
}

options(timeout = 900)   # hasta 15 minutos por archivo

for (anio in anios) {
  message("\n=== Año ", anio, " ===")

  # 1) Preguntar a la API qué archivos tiene ese año
  respuesta <- tryCatch(
    request(api) |>
      req_url_query(id = id_dataset(anio)) |>
      req_timeout(60) |>
      req_perform(),
    error = function(e) e)
  if (inherits(respuesta, "error")) {
    message("Error al consultar la API: ", conditionMessage(respuesta))
    next
  }

  recursos <- resp_body_json(respuesta, simplifyVector = TRUE)$result$resources

  # Saltear las PASO: se descartan por el nombre del archivo, antes de descargar
  if (!incluir_paso) {
    recursos <- recursos[!grepl("PASO", recursos$name, ignore.case = TRUE), ]
  }
  print(recursos[, c("name", "format")])

  # 2) Bajar cada archivo
  carpeta_anio <- file.path(carpeta, anio)
  dir.create(carpeta_anio, showWarnings = FALSE)

  for (i in seq_len(nrow(recursos))) {
    url     <- recursos$url[i]
    destino <- file.path(carpeta_anio, basename(url))
    if (file.exists(destino)) { message("Ya existe: ", destino); next }

    Sys.sleep(pausa_seg)
    message("Bajando: ", basename(url))
    ok <- tryCatch(download.file(url, destino, mode = "wb") == 0,
                   error = function(e) { message("Error al bajar: ", conditionMessage(e)); FALSE })
    if (!ok) {
      message("Falló la descarga; se borra el archivo incompleto.")
      if (file.exists(destino)) file.remove(destino)
      next
    }
    message(round(file.size(destino) / 1e6, 1), " MB")

    # 3) Descomprimir si es zip (sin la carpeta __MACOSX)
    if (grepl("\\.zip$", destino, ignore.case = TRUE)) {
      archivos <- unzip(destino, list = TRUE)$Name
      archivos <- archivos[!grepl("__MACOSX", archivos)]
      unzip(destino, files = archivos, exdir = carpeta_anio)
      message("Descomprimido: ", paste(archivos, collapse = ", "))
    }
  }
  Sys.sleep(pausa_seg)
}

# ---- Resumen: qué quedó bajado y cuánto pesa ----
f <- list.files(carpeta, recursive = TRUE, full.names = TRUE)
data.frame(archivo = f, MB = round(file.size(f) / 1e6, 1))
