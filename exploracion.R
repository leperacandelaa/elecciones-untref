# =====================================================================
# Base de resultados electorales por sección (2011-2025) · Exploración
# Análisis exploratorio de los archivos por mesa (los Parquet del 04):
# tamaño, valores de las columnas, electores por mesa, faltantes y
# valores imposibles.
# Requisitos: haber corrido 04_parquet.R.
# =====================================================================

library(arrow)
library(dplyr)
library(ggplot2)

carpeta <- "C:/Users/leper/Documents/TF-elecciones/datos/parquet"

# open_dataset abre todos los Parquet como una sola tabla, sin cargarla en
# memoria. arrow no calcula nada hasta que se pide collect().
mesas <- open_dataset(carpeta)


# 1. Estructura y tamaño -----------------------------------------------

# Columnas y tipos: todas texto (como se guardaron en el 04), salvo año y tipo
mesas$schema

# Filas por elección (13,8 millones en total)
mesas |>
  count(anio, tipo) |>
  arrange(anio, tipo) |>
  collect()

# Mesas distintas por elección. Una mesa se identifica por distrito, sección,
# circuito y número. Tiene que coincidir con las mesas de padron_seccion.
mesas |>
  distinct(anio, tipo, id_distrito, id_seccion_dine, id_circuito, id_mesa) |>
  count(anio, tipo) |>
  arrange(anio, tipo) |>
  collect()


# 2. Valores de las columnas que funcionan como categorías -------------

# Tipos de voto por año. Se ve que:
# - no hay filas COMANDO en 2011, 2013, 2015 ni en los balotajes
# - 2021 escribe los tipos en plural (BLANCOS, NULOS...)
# - cada tipo no positivo aparece una vez por mesa y por cargo
mesas |>
  count(anio, tipo, votos_tipo) |>
  arrange(anio, tipo, votos_tipo) |>
  collect() |>
  print(n = Inf)

# Cargos por año: "1" = presidente, "3" = diputados
mesas |>
  count(anio, id_cargo) |>
  arrange(anio, id_cargo) |>
  collect() |>
  print(n = Inf)

# Tipos de mesa: conviven singular y plural (NATIVO / NATIVOS)
mesas |>
  count(mesa_tipo) |>
  collect()


# 3. Electores por mesa --------------------------------------------------

# Los electores se repiten en cada fila de la mesa: primero una fila por mesa
electores_mesa <- mesas |>
  distinct(anio, tipo, id_distrito, id_seccion_dine, id_circuito, id_mesa, mesa_electores) |>
  collect() |>
  mutate(electores = as.numeric(mesa_electores))

nrow(electores_mesa)   # 979.068 mesas en total

# Métricas de resumen por elección (sin_dato = mesas sin electores)
electores_mesa |>
  group_by(anio, tipo) |>
  summarise(mesas    = n(),
            minimo   = min(electores, na.rm = TRUE),
            mediana  = median(electores, na.rm = TRUE),
            promedio = round(mean(electores, na.rm = TRUE), 1),
            maximo   = max(electores, na.rm = TRUE),
            sin_dato = sum(is.na(electores)))

# Histograma de 2025
electores_mesa |>
  filter(anio == 2025) |>
  ggplot(aes(x = electores)) +
  geom_histogram(binwidth = 10, fill = "#257de0") +
  labs(title = "Electores por mesa, elección 2025",
       x = "Electores habilitados en la mesa", y = "Cantidad de mesas")


# 4. Faltantes y valores imposibles ------------------------------------

# 4a. Las 909 mesas de 2013 sin electores: 873 en Buenos Aires y 36 en CABA,
#     solo con filas POSITIVO y 0 votos. No afectan los totales.
sin_electores <- electores_mesa |>
  filter(anio == 2013, is.na(electores))

sin_electores |>
  count(id_distrito, sort = TRUE)

# semi_join se queda con las filas de la primera tabla que tienen pareja
# en la segunda (funciona como un filtro)
mesas |>
  filter(anio == 2013) |>
  collect() |>
  semi_join(sin_electores,
            by = c("id_distrito", "id_seccion_dine", "id_circuito", "id_mesa")) |>
  group_by(votos_tipo) |>
  summarise(filas = n(), votos = sum(as.numeric(votos), na.rm = TRUE))

# 4b. ¿Hay mesas con más votantes que electores? (2025)
votantes_mesa <- mesas |>
  filter(anio == 2025) |>
  group_by(id_distrito, id_seccion_dine, id_circuito, id_mesa, id_cargo, mesa_electores) |>
  summarise(votantes = sum(as.numeric(votos), na.rm = TRUE)) |>
  collect() |>
  mutate(electores = as.numeric(mesa_electores))

votantes_mesa |>
  filter(votantes > electores) |>
  nrow()   # 0: ninguna

# Participación por mesa: mediana 68%, la mitad entre 64% y 72%
votantes_mesa |>
  mutate(participacion = votantes / electores * 100) |>
  summary()
