-- =====================================================================
-- Base de resultados electorales por sección (2011-2025) · 01: tablas
-- Crea las 10 tablas del modelo y carga las dos tablas de códigos
-- (cargos y elecciones). Se corre en el Query Tool de pgAdmin,
-- conectado a la base "Elecciones".
-- =====================================================================

-- Para empezar de cero: borra las tablas si ya existían
DROP TABLE IF EXISTS padron_seccion, totales_seccion, resultados_seccion,
                     agrupaciones, espacios_politicos, cargos, elecciones,
                     equivalencias_secciones, secciones, distritos CASCADE;

-- Y las tablas de carga, si quedó alguna de una carga anterior
DROP TABLE IF EXISTS stg_distritos, stg_secciones, stg_equivalencias,
                     stg_agrupaciones, stg_resultados, stg_totales, stg_padron,
                     stg_espacios, stg_equiv_espacio;


-- Distritos -----------------------------------------------------------

CREATE TABLE distritos (
    id      smallint     PRIMARY KEY,
    nombre  varchar(60)  NOT NULL UNIQUE
);

COMMENT ON TABLE distritos         IS 'Distritos electorales: CABA y las 23 provincias.';
COMMENT ON COLUMN distritos.id     IS 'Código de distrito de la DINE (1 = CABA, 2 = Buenos Aires, ..., 24 = Tierra del Fuego).';
COMMENT ON COLUMN distritos.nombre IS 'Nombre del distrito.';


-- Secciones -----------------------------------------------------------

CREATE TABLE secciones (
    id_distrito            smallint     NOT NULL REFERENCES distritos (id),
    id                     smallint     NOT NULL,
    nombre                 varchar(80)  NOT NULL,
    id_seccion_provincial  smallint,
    PRIMARY KEY (id_distrito, id)
);

COMMENT ON TABLE secciones                        IS 'Secciones electorales: departamentos, partidos (Buenos Aires) o comunas (CABA).';
COMMENT ON COLUMN secciones.id_distrito           IS 'Distrito al que pertenece la sección.';
COMMENT ON COLUMN secciones.id                    IS 'Código de sección de la DINE según la numeración de 2023. Se repite entre distritos: la sección se identifica con distrito + código.';
COMMENT ON COLUMN secciones.nombre                IS 'Nombre del departamento, partido o comuna.';
COMMENT ON COLUMN secciones.id_seccion_provincial IS 'Sección electoral provincial que agrupa varias secciones (solo en algunas provincias, como Buenos Aires). NULL donde no existe.';


-- Equivalencias de secciones ------------------------------------------

CREATE TABLE equivalencias_secciones (
    anio             smallint     NOT NULL CHECK (anio BETWEEN 2011 AND 2025),
    id_distrito      smallint     NOT NULL,
    id_seccion_dine  smallint     NOT NULL,
    nombre_dine      varchar(80)  NOT NULL,
    id_seccion       smallint     NOT NULL,
    PRIMARY KEY (anio, id_distrito, id_seccion_dine),
    FOREIGN KEY (id_distrito, id_seccion) REFERENCES secciones (id_distrito, id)
);

COMMENT ON TABLE equivalencias_secciones                  IS 'Qué código usó la DINE para cada sección en cada año. Hace falta porque Santa Fe renumeró sus secciones en 2023 y porque en 2011 y 2013 algunos departamentos venían divididos.';
COMMENT ON COLUMN equivalencias_secciones.anio            IS 'Año de la elección.';
COMMENT ON COLUMN equivalencias_secciones.id_seccion_dine IS 'Código de sección que usó la DINE ese año.';
COMMENT ON COLUMN equivalencias_secciones.nombre_dine     IS 'Nombre de la sección tal como lo escribió la DINE ese año.';
COMMENT ON COLUMN equivalencias_secciones.id_seccion      IS 'Sección de la base a la que corresponde (numeración de 2023).';


-- Elecciones ----------------------------------------------------------

CREATE TABLE elecciones (
    anio   smallint  NOT NULL CHECK (anio BETWEEN 2011 AND 2025),
    tipo   smallint  NOT NULL CHECK (tipo IN (2, 3)),
    fecha  date      NOT NULL,
    PRIMARY KEY (anio, tipo)
);

COMMENT ON TABLE elecciones        IS 'Elecciones nacionales incluidas en la base.';
COMMENT ON COLUMN elecciones.anio  IS 'Año de la elección.';
COMMENT ON COLUMN elecciones.tipo  IS 'Tipo de elección, con el código de la DINE: 2 = general, 3 = segunda vuelta.';
COMMENT ON COLUMN elecciones.fecha IS 'Día de la elección.';

INSERT INTO elecciones (anio, tipo, fecha) VALUES
    (2011, 2, '2011-10-23'),
    (2013, 2, '2013-10-27'),
    (2015, 2, '2015-10-25'),
    (2015, 3, '2015-11-22'),
    (2017, 2, '2017-10-22'),
    (2019, 2, '2019-10-27'),
    (2021, 2, '2021-11-14'),
    (2023, 2, '2023-10-22'),
    (2023, 3, '2023-11-19'),
    (2025, 2, '2025-10-26');


-- Cargos --------------------------------------------------------------

CREATE TABLE cargos (
    id      smallint     PRIMARY KEY,
    nombre  varchar(40)  NOT NULL UNIQUE
);

COMMENT ON TABLE cargos         IS 'Cargos incluidos en la base.';
COMMENT ON COLUMN cargos.id     IS 'Código de cargo de la DINE (1 = presidente, 3 = diputados nacionales).';
COMMENT ON COLUMN cargos.nombre IS 'Nombre del cargo.';

INSERT INTO cargos (id, nombre) VALUES
    (1, 'Presidente y vicepresidente'),
    (3, 'Diputados nacionales');


-- Espacios políticos --------------------------------------------------

CREATE TABLE espacios_politicos (
    id        smallint     PRIMARY KEY,
    nombre    varchar(80)  NOT NULL UNIQUE
);

COMMENT ON TABLE espacios_politicos           IS 'Espacios políticos estables que agrupan a las agrupaciones de cada elección. Clasificación propia del trabajo; el criterio se explica en el informe.';
COMMENT ON COLUMN espacios_politicos.id       IS 'Código del espacio político.';
COMMENT ON COLUMN espacios_politicos.nombre   IS 'Nombre del espacio (por ejemplo: peronismo, Juntos por el Cambio, La Libertad Avanza, otros).';


-- Agrupaciones --------------------------------------------------------

CREATE TABLE agrupaciones (
    anio         smallint      NOT NULL,
    tipo         smallint      NOT NULL,
    id_distrito  smallint      NOT NULL REFERENCES distritos (id),
    id           varchar(10)   NOT NULL,
    nombre       varchar(150)  NOT NULL,
    id_espacio   smallint      REFERENCES espacios_politicos (id),
    PRIMARY KEY (anio, tipo, id_distrito, id),
    FOREIGN KEY (anio, tipo) REFERENCES elecciones (anio, tipo)
);

COMMENT ON TABLE agrupaciones             IS 'Agrupaciones políticas tal como se presentaron en cada elección y distrito.';
COMMENT ON COLUMN agrupaciones.id         IS 'Código de agrupación de la DINE, como texto: en algunos años es un número ("134") y en otros lleva prefijo de distrito ("01-502"). Solo es único dentro de cada elección y distrito.';
COMMENT ON COLUMN agrupaciones.nombre     IS 'Nombre oficial de la agrupación en esa elección y distrito.';
COMMENT ON COLUMN agrupaciones.id_espacio IS 'Espacio político al que se asigna la agrupación. NULL mientras no esté asignada.';


-- Resultados por sección (votos de cada agrupación) -------------------

CREATE TABLE resultados_seccion (
    anio           smallint    NOT NULL,
    tipo           smallint    NOT NULL,
    id_distrito    smallint    NOT NULL,
    id_seccion     smallint    NOT NULL,
    id_agrupacion  varchar(10) NOT NULL,
    id_cargo       smallint    NOT NULL REFERENCES cargos (id),
    votos          integer     NOT NULL CHECK (votos >= 0),
    PRIMARY KEY (anio, tipo, id_distrito, id_seccion, id_agrupacion, id_cargo),
    FOREIGN KEY (anio, tipo, id_distrito, id_agrupacion)
        REFERENCES agrupaciones (anio, tipo, id_distrito, id),
    FOREIGN KEY (id_distrito, id_seccion) REFERENCES secciones (id_distrito, id)
);

COMMENT ON TABLE resultados_seccion        IS 'Votos de cada agrupación en cada sección, por elección y cargo.';
COMMENT ON COLUMN resultados_seccion.votos IS 'Votos positivos de la agrupación (recuento provisorio), sumados a partir de los archivos por mesa de la DINE.';


-- Totales por sección y cargo (votos que no son de una agrupación) ----

CREATE TABLE totales_seccion (
    anio         smallint    NOT NULL,
    tipo         smallint    NOT NULL,
    id_distrito  smallint    NOT NULL,
    id_seccion   smallint    NOT NULL,
    id_cargo     smallint    NOT NULL REFERENCES cargos (id),
    blancos                        integer     NOT NULL CHECK (blancos >= 0),
    nulos                          integer     NOT NULL CHECK (nulos >= 0),
    recurridos                     integer     NOT NULL CHECK (recurridos >= 0),
    comando                        integer     CHECK (comando >= 0),
    impugnados                     integer     NOT NULL CHECK (impugnados >= 0),
    PRIMARY KEY (anio, tipo, id_distrito, id_seccion, id_cargo),
    FOREIGN KEY (anio, tipo) REFERENCES elecciones (anio, tipo),
    FOREIGN KEY (id_distrito, id_seccion) REFERENCES secciones (id_distrito, id)
);

COMMENT ON TABLE totales_seccion             IS 'Votos en blanco, nulos, recurridos, del Comando Electoral e impugnados de cada sección, por elección y cargo.';
COMMENT ON COLUMN totales_seccion.recurridos IS 'Votos recurridos (validez cuestionada por un fiscal).';
COMMENT ON COLUMN totales_seccion.comando    IS 'Votos del personal del Comando Electoral. NULL en las elecciones cuyos archivos no informan este tipo de voto (generales 2011, 2013 y 2015; segundas vueltas 2015 y 2023).';
COMMENT ON COLUMN totales_seccion.impugnados IS 'Votos impugnados (identidad del votante cuestionada).';


-- Padrón por sección --------------------------------------------------

CREATE TABLE padron_seccion (
    anio         smallint    NOT NULL,
    tipo         smallint    NOT NULL,
    id_distrito  smallint    NOT NULL,
    id_seccion   smallint    NOT NULL,
    electores    integer     NOT NULL CHECK (electores >= 0),
    mesas        integer     NOT NULL CHECK (mesas >= 0),
    PRIMARY KEY (anio, tipo, id_distrito, id_seccion),
    FOREIGN KEY (anio, tipo) REFERENCES elecciones (anio, tipo),
    FOREIGN KEY (id_distrito, id_seccion) REFERENCES secciones (id_distrito, id)
);

COMMENT ON TABLE padron_seccion           IS 'Electores y mesas de cada sección en cada elección. No depende del cargo.';
COMMENT ON COLUMN padron_seccion.electores IS 'Cantidad de electores habilitados.';
COMMENT ON COLUMN padron_seccion.mesas     IS 'Cantidad de mesas.';
