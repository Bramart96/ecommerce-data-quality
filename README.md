# Olist | E-Commerce Business Analytics

Desarrollé un proyecto de análisis de datos de comercio electrónico sobre el **Brazilian E-Commerce Public Dataset by Olist**. Integré auditoría y limpieza con Python, modelado relacional y consultas en MySQL, estadística aplicada en R y un dashboard interactivo en Power BI. Mi objetivo fue convertir datos transaccionales en indicadores comerciales interpretables, sin perder trazabilidad ni ocultar anomalías.

## Tecnologías y trabajo realizado

- **Python 3.14.2 y pandas 3.0.3:** inspeccioné nueve CSV, documenté reglas de calidad, generé la versión `quality_v1` y validé claves, relaciones y conteos.
- **MySQL 8.0:** diseñé nueve tablas relacionales, cargué los datos procesados con un script transaccional y contrasté conteos, importes e indicadores con los resultados de Python.
- **SQL analítico:** construí vistas por pedido y por artículo, y consultas para ventas, clientes (recurrencia y RFM), productos, logística y satisfacción.
- **R base:** incorporé un análisis estadístico de importes, tiempos y satisfacción con medidas de tendencia central, dispersión, cuantiles y correlaciones, además de controles de reconciliación con SQL.
- **Power BI y DAX:** construí un Resumen Ejecutivo con cinco KPI, evolución mensual de ventas y segmentación por estado del cliente.
- **Git y GitHub:** versioné el código, los scripts SQL, el proyecto RStudio y el archivo de Power BI.

## Resultados del análisis

| Indicador | Resultado |
|---|---:|
| Pedidos registrados | 99.441 |
| Pedidos entregados | 96.478 |
| Tasa de entregas | 97,02 % |
| Ventas de artículos de pedidos entregados | R$ 13.221.498,11 |
| Ticket promedio por pedido entregado | R$ 137,04 |
| Entregas evaluables para puntualidad | 95.097 |
| Entregas a tiempo | 88.587 |
| Tasa de puntualidad entre entregas evaluables | 93,15 % |

**Criterios de interpretación:** calculé las ventas como la suma de los precios de artículos de pedidos con estado `delivered`. No las presento como ingresos netos, porque el dataset no contiene todos los costos, comisiones y devoluciones. La evolución mensual utiliza la **fecha de compra**. Para la puntualidad excluí las entregas sin información temporal válida; no las consideré automáticamente tardías.

### Hallazgos de calidad de datos

- Conservé los **99.441 pedidos**, incluidos **1.382** con alguna anomalía cronológica señalizada.
- Eliminé únicamente **261.831 filas duplicadas exactas de geolocalización**, de 1.000.163 registros originales.
- Identifiqué **775 pedidos sin artículos**, **1 sin pagos** y **768 sin reseñas**, sin completar datos faltantes de forma artificial.
- Registré **610 productos sin categoría** y **13 productos de dos categorías sin traducción**.
- Verifiqué **siete claves candidatas** y **seis relaciones** durante la validación de datos procesados.

Detallé las reglas y las comprobaciones en [el informe de calidad de datos](docs/data_quality.md).

### Resultados estadísticos y validación final

El 28 de noviembre de 2026 ejecuté el análisis estadístico en R y obtuve todos los controles de reconciliación con SQL en estado OK. Registré los siguientes resultados:

| Indicador | Resultado |
|---|---:|
| Tiempo medio de entrega | 12,62 días |
| Mediana de tiempo de entrega | 10,27 días |
| Satisfacción media en entregas puntuales | 4,29/5 |
| Satisfacción media en entregas tardías | 2,27/5 |
| Reseñas bajas en entregas puntuales | 9,22 % |
| Reseñas bajas en entregas tardías | 62,42 % |
| Correlación Spearman demora-satisfacción | -0,1781 |
| Correlación Pearson demora-satisfacción | -0,2694 |

Observé una asociación negativa entre demora y satisfacción sobre 94.458 pares válidos; no interpreté esa asociación como evidencia causal. La logística es una dimensión relevante para investigar oportunidades de mejora.

Validé visualmente los cinco KPI del Resumen Ejecutivo y la respuesta de la segmentación por estado. Contrasté en MySQL los 41.746 pedidos de São Paulo y su tasa de entregas de 97,02 %, coherentes con Power BI. Ajusté las unidades de presentación de pedidos y ventas para mostrar los valores completos y renombré el filtro como Estado del cliente.

## Estructura del repositorio

```text
src/                           Auditoría, limpieza, validación y carga MySQL
sql/
  01_esquema_olist.sql          Esquema relacional
  02_validacion_olist.sql       Integridad, conteos y reconciliación
  03_vistas_analiticas.sql      Vistas para análisis por pedido y artículo
  04_analisis_comercial.sql     Ventas y evolución comercial
  05_analisis_clientes.sql      Clientes, geografía y RFM
  06_analisis_productos.sql     Categorías, productos y vendedores
  07_analisis_logistica.sql     Entregas y puntualidad
  08_analisis_satisfaccion.sql  Reseñas y experiencia
statistics/
  01_statistical_analysis.R    Estadística aplicada en R base
powerbi/
  Olist_Business_Analytics.pbix Dashboard ejecutivo de Power BI
docs/
  data_quality.md              Informe de calidad y decisiones técnicas
E-Commerce-Business-Analytics.Rproj
requirements.txt
requirements-sql.txt
```

Los CSV de entrada y los archivos derivados permanecen fuera de Git. La estructura local utilizada es `data/raw/`, `data/processed/quality_v1/` y `data/processed/statistics_v1/`.

## Reproducir el procesamiento

### 1. Preparación de datos

Descargué los nueve CSV originales del dataset público de Olist. Para reproducir el proceso, los ubico directamente en `data/raw/` y ejecuto desde la raíz:

```powershell
python -m pip install -r requirements.txt
python src/clean_data.py
python src/validate_processed.py
```

`clean_data.py` genera nueve CSV procesados y `audit_summary.json` sin modificar los originales. **No sobrescribe una salida `quality_v1` existente**: conservo o renombro esa carpeta antes de regenerarla. Los scripts adicionales de `src/` permiten profundizar en las anomalías.

### 2. MySQL

Ejecuté `sql/01_esquema_olist.sql` en MySQL Workbench 8.0 para crear el esquema `olist_analytics`. Luego utilicé:

```powershell
python -m pip install -r requirements-sql.txt
python src/load_mysql.py --user root
```

La contraseña se solicita de forma interactiva; no la almaceno en el repositorio. Ejecuté `sql/02_validacion_olist.sql` para contrastar integridad y totales, `sql/03_vistas_analiticas.sql` para crear la capa analítica y los scripts `04` a `08` para cada dimensión de negocio. Documenté el procedimiento en [la guía SQL](sql/README.md).

### 3. Estadística aplicada en R

Organicé los cálculos en un script que lee `quality_v1` sin modificar los CSV:

```powershell
Rscript statistics/01_statistical_analysis.R
```

El script incorpora comprobaciones de conteos e importes y genera resúmenes descriptivos, una comparación de satisfacción por puntualidad y correlaciones de Spearman y Pearson en `data/processed/statistics_v1/`.

### 4. Dashboard de Power BI

Guardé la primera versión del informe en [`powerbi/Olist_Business_Analytics.pbix`](powerbi/Olist_Business_Analytics.pbix). La construí desde la vista MySQL `vw_orders_analytics`, con medidas DAX para:

- Pedidos totales.
- Ventas de artículos de pedidos entregados (BRL).
- Ticket promedio por pedido entregado (BRL).
- Tasa de entregas.
- Tasa de puntualidad sobre entregas evaluables.

Incluí una línea de evolución mensual por `Periodo Año-Mes` y una segmentación por `customer_state`. Conservo los valores nulos de origen cuando representan información no disponible.

### Vista del dashboard

![Resumen ejecutivo de Olist](powerbi/Dashboard.png)

## Decisiones técnicas

Separé los agregados de artículos, pagos y reseñas antes de unirlos a pedidos, para evitar duplicar importes en relaciones uno-a-muchos. Conservé los datos anómalos con indicadores explícitos en lugar de borrarlos o imputarlos sin fundamento. Distinguí ventas de artículos, fletes y pagos; utilicé BRL y mantuve la granularidad de cada análisis.

**Dataset:** Brazilian E-Commerce Public Dataset by Olist. Los registros corresponden a operaciones históricas de Brasil; los indicadores describen ese conjunto de datos y no estimaciones de actividad actual.
