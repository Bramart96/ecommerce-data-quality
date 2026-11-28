# MySQL | Modelo relacional y análisis Olist

Implementé la capa MySQL del proyecto a partir de los nueve CSV procesados en `data/processed/quality_v1/`. Utilicé **MySQL Workbench 8.0** y el esquema `olist_analytics`.

## Procedimiento que utilicé

1. Ejecuté [`01_esquema_olist.sql`](01_esquema_olist.sql) en un esquema independiente. Definí nueve tablas, claves primarias, índices y relaciones.
2. Instalé el conector indicado en `requirements-sql.txt` y cargué los CSV con `python src/load_mysql.py --user root`, desde la raíz del repositorio. El cargador solicita la contraseña sin almacenarla, inserta por lotes y utiliza una transacción InnoDB.
3. Ejecuté [`02_validacion_olist.sql`](02_validacion_olist.sql). Contrasté las nueve tablas con los conteos de Python, la integridad referencial, los importes monetarios y los indicadores de calidad.
4. Ejecuté [`03_vistas_analiticas.sql`](03_vistas_analiticas.sql). Creé las vistas `vw_order_items_summary`, `vw_order_payments_summary`, `vw_order_reviews_summary`, `vw_orders_analytics` y `vw_items_analytics`.
5. Ejecuté los análisis de [ventas](04_analisis_comercial.sql), [clientes](05_analisis_clientes.sql), [productos](06_analisis_productos.sql), [logística](07_analisis_logistica.sql) y [satisfacción](08_analisis_satisfaccion.sql). Revisé las reconciliaciones incluidas en cada script.

## Controles de reconciliación

| Control | Resultado |
|---|---:|
| Clientes | 99.441 |
| Vendedores | 3.095 |
| Productos | 32.951 |
| Pedidos | 99.441 |
| Artículos | 112.650 |
| Pagos | 103.886 |
| Reseñas | 99.224 |
| Geolocalización procesada | 738.332 |
| Traducciones | 71 |
| Ventas de artículos entregados | R$ 13.221.498,11 |
| Fletes de artículos entregados | R$ 2.198.275,64 |

Conservé los nombres originales de columnas, incluidos `product_name_lenght` y `product_description_lenght`, para mantener la trazabilidad del dataset. Representé los importes con `DECIMAL` y los prefijos postales como texto.

## Criterios de análisis

- Utilicé **una fila por pedido** en `vw_orders_analytics` y **una fila por artículo** en `vw_items_analytics`.
- Agregué artículos, pagos y reseñas por separado antes de relacionarlos, evitando multiplicaciones de filas e importes.
- Conservé nulos y anomalías de origen. Las categorías sin traducción mantienen su etiqueta original; no impuse una correspondencia postal uno-a-uno.
- Para ventas utilicé precios de artículos de pedidos `delivered`. Es una medida comercial de ventas de artículos, **no ingresos netos**.
- Para métricas temporales excluí los registros no evaluables; no transformé fechas ausentes en demoras cero.
- Usé tablas temporales en los informes `04` a `08`, sin alterar las tablas de negocio.

Estas reglas permiten reconciliar los análisis SQL con las métricas del [dashboard Power BI](../powerbi/Olist_Business_Analytics.pbix) y el [informe de calidad](../docs/data_quality.md).
