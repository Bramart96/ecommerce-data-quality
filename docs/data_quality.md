# Informe de calidad de datos — Olist

## Alcance y evidencia

Auditoría inicial y transformación ejecutadas localmente el 19 de noviembre de 2026 con Python 3.14.2 y pandas 3.0.3. Los resultados siguientes corresponden a los informes de consola de la auditoría, a las comprobaciones complementarias y a `audit_summary.json` generado sobre el dataset real. La ejecución del validador de datos procesados fue confirmada como correcta.

El objetivo es preservar el significado comercial de los registros, identificar limitaciones y obtener una versión procesada reproducible. No se trata de certificar que el dataset carezca de errores.

## Inventario y reconciliación de filas

| CSV en `data/raw/` | Originales | Procesadas | Eliminadas |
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

Solo se eliminaron duplicados exactos de geolocalización, equivalentes al 26,18 % de sus filas. Se conservaron coordenadas distintas asociadas a un mismo prefijo postal.

## Hallazgos y decisiones

| Hallazgo | Resultado | Tratamiento |
|---|---:|---|
| Prefijos postales inválidos o ausentes | 0 | Leer como texto; completar prefijos válidos a cinco dígitos si fuera necesario |
| Prefijos postales modificados | 0 | Mantener los valores existentes |
| Pedidos con alguna anomalía cronológica | 1.382 | Señalizar y conservar |
| Despacho anterior a compra | 166 | Señalizar |
| Despacho anterior a aprobación | 1.359 | Señalizar |
| Entrega anterior a despacho | 23 | Señalizar |
| Aprobación o entrega anterior a compra | 0 en ambas reglas | Sin corrección |
| Pedidos sin artículos | 775 | Señalizar; no eliminar |
| Pedidos sin pagos | 1 | Señalizar; no imputar importes |
| Pedidos sin reseñas | 768 | Señalizar; no imputar puntuaciones |
| Pedidos entregados sin fecha de aprobación | 14 | Señalizar |
| Pedidos entregados sin fecha de despacho | 2 | Señalizar |
| Pedidos entregados sin fecha de entrega | 8 | Señalizar |
| Pagos no positivos | 9 (todos de valor cero) | Señalizar; conservar |
| Cuotas no positivas | 2 (ambas de valor cero) | Señalizar; conservar |
| Precios de artículos no positivos | 0 | Sin corrección |
| Fletes negativos | 0 | Sin corrección |
| Reseñas sin mensaje | 58.247 | Señalizar; el comentario puede ser opcional |
| Productos sin categoría | 610 | Conservar categoría original nula y añadir etiqueta `Sin categoria` |
| Productos con categoría sin traducción | 13 | Señalizar; conservar categoría original |
| Productos con atributos físicos faltantes | 2 | Señalizar; conservar nulos |

Las dos categorías sin traducción son `pc_gamer` y `portateis_cozinha_e_preparadores_de_alimentos`.

Las reglas temporales pueden coincidir en el mismo pedido; por eso se utiliza `dq_any_chronology_anomaly` para contar pedidos distintos, en lugar de sumar las reglas individuales. No se detectaron fechas no nulas imposibles de convertir con el formato esperado.

## Integridad estructural

El validador comprueba que las claves candidatas no contengan nulos ni duplicados:

- Clientes: `customer_id`.
- Pedidos: `order_id`.
- Productos: `product_id`.
- Vendedores: `seller_id`.
- Artículos: (`order_id`, `order_item_id`).
- Pagos: (`order_id`, `payment_sequential`).
- Reseñas: (`review_id`, `order_id`).

Comprueba también seis relaciones: pedidos a clientes; artículos a pedidos, productos y vendedores; pagos a pedidos; reseñas a pedidos. Las seis fueron verificadas sin referencias nulas ni inexistentes.

No se impone una relación por prefijo postal como clave única: geolocalización conserva varias filas por prefijo. Tampoco se exige que todos los productos tengan una traducción de categoría. `customer_unique_id` puede repetirse y no sustituye a `customer_id` como identificador de fila.

## Validación y reproducibilidad

1. Los once scripts originales finalizaron sin errores de ejecución.
2. `clean_data.py` produjo los nueve CSV procesados y el informe de conteos e indicadores.
3. `validate_processed.py` comprobó el contenido de las columnas originales (admitiendo únicamente las transformaciones previstas), claves, relaciones, etiquetas e indicadores. La ejecución local fue confirmada como correcta.

El código conserva la salida anterior si existe y no escribe en `data/raw/`. Las salidas son regenerables y están excluidas del control de versiones. No se incluyen identificadores de clientes ni registros individuales en este informe.

## Limitaciones para las siguientes etapas

- Las métricas financieras deberán distinguir importes de artículos, fletes y pagos, así como el estado de los pedidos. No deben sumarse directamente tablas con granularidades diferentes.
- Los indicadores de tiempos logísticos deben definir explícitamente cómo tratar las fechas nulas y las anomalías cronológicas.
- Las relaciones geográficas requieren una estrategia de agregación por prefijo postal antes de unir tablas para evitar multiplicar filas.
- La validación de Data Quality no constituye una validación del modelo SQL ni de los indicadores del futuro dashboard. Esas etapas están pendientes.
