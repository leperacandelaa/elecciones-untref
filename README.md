# Base de resultados electorales nacionales por sección (2011–2025)

Trabajo Final del curso **Modelado y Gestión de Datos**, Maestría en Generación y Análisis de Información Estadística (Universidad Nacional de Tres de Febrero).

**Autora:** Candela Agostina Lepera · Diciembre de 2026

## Qué es

Una base de datos relacional en PostgreSQL con los resultados de las elecciones nacionales argentinas de 2011 a 2025, a nivel de sección electoral, para presidente y diputados nacionales. Incluye las elecciones generales de 2011, 2013, 2015, 2017, 2019, 2021, 2023 y 2025, y las segundas vueltas de 2015 y 2023.

Cada agrupación está clasificada en un espacio político estable (53 espacios), lo que permite comparar los resultados entre años, provincias y secciones aunque las listas cambien de nombre.

## Fuente de los datos

- Resultados por mesa del escrutinio provisorio: Dirección Nacional Electoral (DINE), portal de datos abiertos del Ministerio del Interior (https://datos.mininterior.gob.ar).
- Catálogo de distritos y secciones: API de resultados electorales de la DINE (https://resultados.mininterior.gob.ar).
- Clasificación de las agrupaciones en espacios políticos: elaboración propia (`datos/equivalencias_espacios.csv`).

Los archivos de datos grandes (archivos por mesa, Parquet y tablas resumidas de BigQuery) no están en el repositorio: se generan con los scripts 03 a 05.

## Requisitos

- PostgreSQL (con pgAdmin) y una base llamada `Elecciones`.
- R y RStudio, con los paquetes httr2, arrow, dplyr, DBI, RPostgres y ggplot2.
- Una cuenta de Google BigQuery (sandbox gratuito).
- Los datos de conexión a PostgreSQL se toman del archivo `.Renviron` de cada usuario, que no se publica.

## Cómo se construye la base: los scripts, en orden

| Script | Dónde se corre | Qué hace |
|---|---|---|
| `01_tablas.sql` | pgAdmin | Crea las 10 tablas con sus claves, restricciones y descripciones, y carga elecciones y cargos |
| `02_catalogo.R` | RStudio | Carga distritos, secciones y equivalencias de secciones desde la API de resultados |
| `03_archivos_mesa.R` | RStudio | Descarga los archivos por mesa de cada elección desde el portal de datos abiertos |
| `04_parquet.R` | RStudio | Se queda con presidente y diputados, unifica columnas y guarda un Parquet por elección |
| `05_bigquery.sql` | BigQuery | Limpia los datos y suma por sección los votos de cada agrupación, los votos en blanco, nulos y demás, y los electores y mesas |
| `06_carga.R` | RStudio | Traduce las secciones con las equivalencias y carga los resultados en PostgreSQL |
| `07_espacios.R` | RStudio | Carga los espacios políticos y asigna el espacio de cada agrupación |
| `08_vistas.sql` | pgAdmin | Crea las 8 vistas con los cálculos que usan varias preguntas |
| `09_preguntas.sql` | pgAdmin | Una consulta por cada pregunta del trabajo |
| `10_graficos.R` | RStudio | Trae los resultados desde PostgreSQL y arma los gráficos (carpeta `graficos`) |
| `exploracion.R` | RStudio | Análisis exploratorio de los archivos por mesa |

`Elecciones.Rmd` documenta el diseño: las preguntas, el modelo conceptual (diagrama entidad-relación), el modelo lógico, las decisiones tomadas y los controles de la carga.

El diagrama entidad-relación se hizo en draw.io: `DER_elecciones.drawio` es el archivo editable y `DER.png`, la imagen.

## Preguntas que responde

1. ¿Cómo evolucionó el voto a diputados de cada espacio político en el país entre 2011 y 2025?
2. ¿Cómo evolucionó la participación electoral entre 2011 y 2025?
3. ¿En qué provincias fue más baja la participación en 2025, y cómo venían en elecciones anteriores?
4. ¿Cómo varía el voto en blanco para diputados entre elecciones presidenciales y legislativas?
5. En el balotaje de 2023, ¿en qué provincias creció más el voto a Milei respecto de la primera vuelta?
6. ¿En qué provincias tienen más peso las fuerzas provinciales?

## Consulta con un agente de IA

La base se puede consultar desde Claude Desktop con el servidor MCP DBHub (https://github.com/bytebase/dbhub), en modo de solo lectura.

## Limitaciones

- Los datos son del escrutinio provisorio, no del definitivo.
- La clasificación en espacios políticos es un criterio propio y explícito, no un dato de la DINE.
