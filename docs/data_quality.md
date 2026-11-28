# Informe de calidad de datos | Olist

## Alcance y evidencia

Realicé la auditoría y transformación local el **19 de noviembre de 2026** con Python 3.14.2 y pandas 3.0.3. Contrasté los reportes de consola con `audit_summary.json` y ejecuté la validación de datos procesados sobre el dataset real.

Mi criterio fue preservar el significado de los registros, señalar las anomalías y obtener una versión reproducible, sin afirmar que los datos originales carecen de errores.

## Inventario y conciliación de filas

| CSV original en `data/raw/` | Originales | Procesadas | Eliminadas |
|---|---:|---:|---:|
| `olist_customers_dataset.csv` | 99.441 | 99.441 | 0 |
| `olist_geolocation_dataset.csv` | 1.000.163 | 738.332 | 261.831 |
| `olist_order_items_dataset.csv` | 112.650 | 112.650 | 0 |
| `olist_order_payments_dataset.csv` | 103.886 | 103.886 | 0 |
| `olist_order_reviews_dataset.csv` | 99.224 | 99.224 | 0 |
| `olist_orders_dataset.csv` | 99.441 | 99.441 | 0 |
| `olist_products_dataset.csv` | 32.951 | 32.951 | 0 |
| `olist_sellers_dataset.csv` | 3.095 | 3.095 | 0 |
| `product_category_name_translation.csv` | 71 | 71 | 0 |

Eliminé exclusivamente **261.831 duplicados exactos de geolocalización** (26,18 % de esa tabla). Conservé coordenadas distintas que comparten el mismo prefijo postal.

## Hallazgos y tratamiento

| Hallazgo | Registros | Decisión que apliqué |
|---|---:|---|
| Prefijos postales inválidos o ausentes | 0 | Leí los códigos como texto |
| Prefijos postales normalizados | 0 | Conservé los valores originales |
| Pedidos con alguna anomalía cronológica | 1.382 | Conservé y señalicé |
| Despacho anterior a compra | 166 | Señalicé |
| Despacho anterior a aprobación | 1.359 | Señalicé |
| Entrega anterior a despacho | 23 | Señalicé |
| Aprobación o entrega anterior a compra | 0 en ambas reglas | No modifiqué fechas |
| Pedidos sin artículos | 775 | Conservé sin imputar artículos |
| Pedidos sin pagos | 1 | Conservé sin imputar importes |
| Pedidos sin reseñas | 768 | Conservé sin imputar puntuaciones |
| Entregados sin fecha de aprobación | 14 | Señalicé |
| Entregados sin fecha de despacho | 2 | Señalicé |
| Entregados sin fecha de entrega | 8 | Señalicé |
| Pagos de valor cero | 9 | Conservé y señalicé |
| Cuotas de valor cero | 2 | Conservé y señalicé |
| Precios de artículos no positivos | 0 | Sin ajustes |
| Fletes negativos | 0 | Sin ajustes |
| Reseñas sin mensaje | 58.247 | Conservé: el comentario puede ser opcional |
| Productos sin categoría | 610 | Conservé el nulo y añadí etiqueta analítica |
| Productos sin traducción de categoría | 13 | Conservé la categoría original |
| Productos con atributos físicos faltantes | 2 | Conservé los nulos |

Identifiqué dos categorías sin traducción: `pc_gamer` y `portateis_cozinha_e_preparadores_de_alimentos`. Distintas reglas cronológicas pueden corresponder a un mismo pedido; conté las anomalías distintas mediante `dq_any_chronology_anomaly`, en lugar de sumar indicadores superpuestos.

## Integridad referencial

Validé **siete claves candidatas**: `customer_id`, `order_id`, `product_id`, `seller_id`, (`order_id`, `order_item_id`), (`order_id`, `payment_sequential`) y (`review_id`, `order_id`).

Verifiqué **seis relaciones**: pedidos–clientes; artículos–pedidos, productos y vendedores; pagos–pedidos; y reseñas–pedidos. No encontré claves foráneas inexistentes en estas comprobaciones.

No utilicé el prefijo postal como clave única, ya que la geolocalización conserva varias filas por prefijo. Tampoco traté `customer_unique_id` como identificador único de las filas de clientes.

## Reproducibilidad

Ejecuté los once scripts de auditoría originales y confirmé las comprobaciones de `validate_processed.py`. Generé los nueve CSV de `quality_v1` y el informe `audit_summary.json` con `clean_data.py`.

Documenté el flujo ejecutable en el [README principal](../README.md). Los CSV originales y procesados no se versionan; el pipeline no modifica `data/raw/` y evita sobrescribir la salida `quality_v1` existente.

## Alcance de los indicadores

Separé ventas de artículos, fletes y pagos. No los agregué directamente desde relaciones uno-a-muchos, para evitar duplicaciones. En la [capa SQL](../sql/README.md) definí explícitamente la granularidad y las reglas de elegibilidad temporal; en el [dashboard](../powerbi/Olist_Business_Analytics.pbix) utilicé esos criterios para los KPI de ventas y puntualidad.

Las anomalías registradas son hallazgos de calidad, no una autorización para inventar fechas, puntuaciones o importes. Los datos de Olist son históricos y no representan ventas actuales.
