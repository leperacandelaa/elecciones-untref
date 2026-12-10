# =====================================================================
# Base de resultados electorales por sección (2011-2025) · 10: gráficos
# Trae desde PostgreSQL los resultados de las preguntas 1, 2 y 5 y arma
# un gráfico de cada uno con ggplot2. Los guarda en la carpeta graficos/.
# Requisitos: haber corrido 08_vistas.sql.
# =====================================================================

library(DBI)
library(dplyr)
library(ggplot2)

carpeta_graficos <- "C:/Users/leper/Documents/TF-elecciones/graficos"
dir.create(carpeta_graficos, showWarnings = FALSE)

fuente <- "Fuente: DINE, escrutinio provisorio. Elaboración propia."

con <- dbConnect(RPostgres::Postgres(), dbname = "Elecciones", bigint = "numeric")


# 1. Evolución del voto a diputados por espacio (pregunta 1) -------------

# Una fila por año y espacio. Solo para el gráfico nacional, las fuerzas
# provinciales se juntan y los espacios que nunca llegaron al 5% van a Otros.
evolucion <- dbGetQuery(con, "
  SELECT e.anio,
         CASE
           WHEN e.espacio LIKE 'Fuerza provincial%' THEN 'Fuerzas provinciales'
           WHEN e.espacio IN ('Peronismo', 'JxC (UCR + PRO + CC)', 'LLA',
                              'Massa (FR 2013 / UNA 2015 / 1País 2017)',
                              'FAP / FPCyS (2011-2013)', 'Provincias Unidas',
                              'FIT-U', 'Consenso Federal') THEN e.espacio
           ELSE 'Otros'
         END AS espacio_nacional,
         ROUND(100.0 * SUM(e.votos) / MAX(p.positivos), 2) AS pct_votos
  FROM v_votos_espacio_pais e
  INNER JOIN v_positivos_pais p
    ON p.anio = e.anio AND p.tipo = e.tipo AND p.id_cargo = e.id_cargo
  WHERE e.id_cargo = 3 AND e.tipo = 2
  GROUP BY e.anio, espacio_nacional
  ORDER BY e.anio")

# Los 4 espacios que se destacan; el resto va en gris
principales <- c("Peronismo", "JxC (UCR + PRO + CC)", "LLA", "Fuerzas provinciales")

evolucion <- evolucion |>
  mutate(grupo = if_else(espacio_nacional %in% principales, espacio_nacional, "Otros espacios"))

# Para poner el nombre al final de cada línea destacada: su último año
etiquetas <- evolucion |>
  filter(grupo != "Otros espacios") |>
  group_by(espacio_nacional) |>
  filter(anio == max(anio))

colores <- c("Peronismo"            = "#257de0",
             "JxC (UCR + PRO + CC)" = "#f2a600",
             "LLA"                  = "#6a4ce2",
             "Fuerzas provinciales" = "#008a17",
             "Otros espacios"       = "grey80")

ggplot(evolucion, aes(x = anio, y = pct_votos, group = espacio_nacional, color = grupo)) +
  # primero las líneas grises, para que queden de fondo
  geom_line(data = filter(evolucion, grupo == "Otros espacios"), linewidth = 0.6) +
  # después las destacadas, más gruesas y con puntos
  geom_line(data = filter(evolucion, grupo != "Otros espacios"), linewidth = 1.1) +
  geom_point(data = filter(evolucion, grupo != "Otros espacios"), size = 2) +
  # el nombre al final de cada línea destacada
  geom_text(data = etiquetas, aes(label = espacio_nacional),
            hjust = 0, nudge_x = 0.3, size = 3.5, color = "grey20", show.legend = FALSE) +
  scale_color_manual(values = colores, breaks = c(principales, "Otros espacios")) +
  scale_x_continuous(breaks = seq(2011, 2025, 2), limits = c(2011, 2029)) +
  labs(title = "Voto a diputados nacionales por espacio político, 2011-2025",
       subtitle = "Porcentaje sobre los votos positivos del país",
       x = NULL, y = "% de los votos positivos", color = NULL, caption = fuente) +
  theme_minimal() +
  theme(legend.position = "bottom")

ggsave(file.path(carpeta_graficos, "g1_evolucion_espacios.png"),
       width = 9, height = 6, dpi = 300, bg = "white")


# 2. Participación por año (pregunta 2) -----------------------------------

participacion <- dbGetQuery(con, "
  SELECT anio,
         CASE WHEN anio IN (2011, 2015, 2019, 2023) THEN 'Presidencial'
              ELSE 'Legislativa' END AS tipo_eleccion,
         ROUND(100.0 * SUM(votantes) / SUM(electores), 2) AS pct_participacion
  FROM v_totales_seccion
  WHERE id_cargo = 3 AND tipo = 2
  GROUP BY anio
  ORDER BY anio")

ggplot(participacion, aes(x = anio, y = pct_participacion)) +
  geom_line(color = "grey60", linewidth = 0.8) +
  geom_point(aes(color = tipo_eleccion), size = 3.5) +
  geom_text(aes(label = format(pct_participacion, decimal.mark = ",")),
            vjust = -1.2, size = 3.5, color = "grey20") +
  scale_color_manual(values = c("Presidencial" = "#257de0", "Legislativa" = "#f47230")) +
  scale_x_continuous(breaks = seq(2011, 2025, 2)) +
  scale_y_continuous(limits = c(60, 85)) +   # el eje no empieza en 0
  labs(title = "Participación electoral, 2011-2025",
       subtitle = "Votantes sobre electores habilitados, diputados nacionales",
       x = NULL, y = "% de participación", color = NULL, caption = fuente) +
  theme_minimal() +
  theme(legend.position = "bottom")

ggsave(file.path(carpeta_graficos, "g2_participacion.png"),
       width = 9, height = 6, dpi = 300, bg = "white")


# 3. Crecimiento de Milei en el balotaje 2023 (pregunta 5) ---------------

balotaje <- dbGetQuery(con, "
  SELECT d.nombre AS provincia,
         MAX(CASE WHEN e.tipo = 3 THEN ROUND(100.0 * e.votos / p.positivos, 2) END)
       - MAX(CASE WHEN e.tipo = 2 THEN ROUND(100.0 * e.votos / p.positivos, 2) END) AS diferencia_puntos
  FROM v_votos_espacio_provincia e
  INNER JOIN v_positivos_provincia p
    ON p.anio = e.anio AND p.tipo = e.tipo
   AND p.id_cargo = e.id_cargo AND p.id_distrito = e.id_distrito
  INNER JOIN distritos d ON d.id = e.id_distrito
  WHERE e.anio = 2023 AND e.id_cargo = 1 AND e.espacio = 'LLA'
  GROUP BY d.nombre")

# Nombres largos, más cortos para el gráfico
balotaje$provincia[balotaje$provincia == "Ciudad Autónoma de Buenos Aires"] <- "CABA"
balotaje$provincia[balotaje$provincia == "Tierra del Fuego, Antártida e Islas del Atlántico Sur"] <- "Tierra del Fuego"

ggplot(balotaje, aes(x = diferencia_puntos, y = reorder(provincia, diferencia_puntos))) +
  geom_col(fill = "#6a4ce2", width = 0.7) +
  geom_text(aes(label = format(diferencia_puntos, decimal.mark = ",")),
            hjust = -0.2, size = 3.2, color = "grey20") +
  scale_x_continuous(limits = c(0, 45)) +
  labs(title = "Crecimiento del voto a Milei en el balotaje de 2023",
       subtitle = "Diferencia en puntos porcentuales entre la segunda y la primera vuelta",
       x = "Puntos porcentuales", y = NULL, caption = fuente) +
  theme_minimal()

ggsave(file.path(carpeta_graficos, "g3_balotaje_milei.png"),
       width = 9, height = 7, dpi = 300, bg = "white")


dbDisconnect(con)
