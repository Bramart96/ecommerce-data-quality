# Calidad de datos de comercio electrónico — Olist

Scripts de exploración y validación de calidad del dataset público Brazilian E-Commerce by Olist.

## Alcance actual

- Inspección de archivos CSV, tipos de datos, valores nulos y duplicados.
- Validación de claves candidatas y relaciones entre tablas.
- Análisis de pedidos, pagos, reseñas, productos, clientes, geolocalización y anomalías temporales.

**Estado:** desarrollo en curso. Las rutinas aún no cuentan con una validación de ejecución integral documentada.

## Estructura

- `src/`: scripts Python de inspección y validación.
- `data/raw/`: ubicación esperada de los CSV originales (no incluidos en este repositorio).

**Nota:** los scripts requieren el dataset Olist en `data/raw/` para ejecutarse. La ausencia de esos archivos impide correrlos directamente tras clonar el repositorio.
