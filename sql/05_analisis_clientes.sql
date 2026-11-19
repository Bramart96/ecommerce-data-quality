-- Olist Business Analytics | MySQL 8.0
-- Clientes: recurrencia, distribucion geografica y segmentacion RFM.
-- Requiere 03_vistas_analiticas.sql. Solo pedidos delivered.
-- M = importe de articulos (BRL), sin fletes ni pagos; no es ingreso neto.
-- R = dias desde ultima compra entregada hasta el corte historico:
-- un dia despues de la ultima fecha de compra de todo el dataset.
-- F = numero de pedidos entregados, no numero de articulos.
-- No se infiere abandono ni se predice comportamiento futuro.
USE olist_analytics;

DROP TEMPORARY TABLE IF EXISTS tmp_olist_clientes;

-- Una fila por persona identificada por customer_unique_id.
-- Se conserva el importe conocido aun si el cliente tiene pedidos sin articulos,
-- pero no se le asigna un puntaje monetario si la informacion es incompleta.
CREATE TEMPORARY TABLE tmp_olist_clientes ENGINE=InnoDB AS
SELECT scored.*,
       CASE
           WHEN pedidos_sin_articulos > 0 THEN 'Importe incompleto'
           WHEN frequency_orders >= 2 AND recency_days <= 90 AND monetary_score = 4
               THEN 'Recurrentes recientes de alto valor'
           WHEN frequency_orders >= 2 AND recency_days <= 90 THEN 'Recurrentes recientes'
           WHEN frequency_orders >= 2 THEN 'Recurrentes menos recientes'
           WHEN recency_days <= 90 THEN 'Compra unica reciente'
           WHEN monetary_score = 4 THEN 'Compra unica de alto valor'
           ELSE 'Compra unica menos reciente'
       END AS customer_segment
FROM (
    SELECT ranked.*,
           CASE WHEN recency_days <= 90 THEN 3
                WHEN recency_days <= 180 THEN 2 ELSE 1 END AS recency_score,
           CASE WHEN frequency_orders >= 3 THEN 3
                WHEN frequency_orders = 2 THEN 2 ELSE 1 END AS frequency_score,
           CASE WHEN pedidos_sin_articulos > 0 THEN NULL
                WHEN monetary_percentile <= 0.25 THEN 1
                WHEN monetary_percentile <= 0.50 THEN 2
                WHEN monetary_percentile <= 0.75 THEN 3 ELSE 4 END AS monetary_score
    FROM (
        SELECT customer_metrics.*,
               CUME_DIST() OVER (
                   PARTITION BY (pedidos_sin_articulos > 0)
                   ORDER BY monetary_brl
               ) AS monetary_percentile
        FROM (
            SELECT aggregated.*, cutoff.reference_date,
                   DATEDIFF(cutoff.reference_date, aggregated.last_purchase_date) AS recency_days,
                   CASE WHEN pedidos_sin_articulos = 0
                        THEN known_items_brl ELSE NULL END AS monetary_brl
            FROM (
                SELECT c.customer_unique_id,
                       MIN(DATE(o.order_purchase_timestamp)) AS first_purchase_date,
                       MAX(DATE(o.order_purchase_timestamp)) AS last_purchase_date,
                       COUNT(*) AS frequency_orders,
                       COUNT(*) - COUNT(i.items_amount_brl) AS pedidos_sin_articulos,
                       SUM(i.items_amount_brl) AS known_items_brl
                FROM orders AS o
                JOIN customers AS c ON c.customer_id = o.customer_id
                LEFT JOIN vw_order_items_summary AS i ON i.order_id = o.order_id
                WHERE o.order_status = 'delivered'
                GROUP BY c.customer_unique_id
            ) AS aggregated
            CROSS JOIN (
                SELECT DATE_ADD(MAX(DATE(order_purchase_timestamp)), INTERVAL 1 DAY) AS reference_date
                FROM orders
            ) AS cutoff
        ) AS customer_metrics
    ) AS ranked
) AS scored;

-- 1. Resumen de clientes con al menos un pedido entregado.
-- La tasa de recurrencia es historica, no una tasa de retencion futura.
SELECT MAX(reference_date) AS fecha_corte,
       COUNT(*) AS clientes_con_entregas,
       SUM(frequency_orders) AS pedidos_entregados,
       SUM(frequency_orders = 1) AS clientes_compra_unica,
       SUM(frequency_orders >= 2) AS clientes_recurrentes,
       ROUND(100.0 * SUM(frequency_orders >= 2) / NULLIF(COUNT(*), 0), 2) AS pct_recurrentes,
       ROUND(AVG(frequency_orders), 2) AS pedidos_promedio_por_cliente,
       ROUND(AVG(monetary_brl), 2) AS gasto_medio_cliente_completo_brl,
       SUM(known_items_brl) AS ventas_articulos_brl,
       SUM(pedidos_sin_articulos > 0) AS clientes_importe_incompleto
FROM tmp_olist_clientes;

-- 2. Distribucion de frecuencia de compra (tramos excluyentes).
WITH frequency_groups AS (
    SELECT CASE WHEN frequency_orders = 1 THEN '1'
                WHEN frequency_orders = 2 THEN '2'
                WHEN frequency_orders = 3 THEN '3'
                WHEN frequency_orders = 4 THEN '4'
                ELSE '5 o mas' END AS tramo_pedidos,
           COUNT(*) AS clientes,
           SUM(frequency_orders) AS pedidos,
           SUM(known_items_brl) AS ventas_articulos_brl
    FROM tmp_olist_clientes
    GROUP BY tramo_pedidos
)
SELECT tramo_pedidos, clientes, pedidos, ventas_articulos_brl,
       ROUND(100.0 * clientes / NULLIF(SUM(clientes) OVER (), 0), 2) AS pct_clientes
FROM frequency_groups
ORDER BY tramo_pedidos;

-- 3. Distribucion por estado del domicilio asociado al pedido.
-- Un cliente puede aparecer en varios estados; los clientes no son aditivos.
-- Los pedidos e importes si son aditivos entre estados.
SELECT c.customer_state AS estado_cliente,
       COUNT(DISTINCT c.customer_unique_id) AS clientes_con_entregas,
       COUNT(*) AS pedidos_entregados,
       SUM(i.items_amount_brl) AS ventas_articulos_brl,
       ROUND(AVG(i.items_amount_brl), 2) AS ticket_articulos_brl
FROM orders AS o
JOIN customers AS c ON c.customer_id = o.customer_id
LEFT JOIN vw_order_items_summary AS i ON i.order_id = o.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state
ORDER BY ventas_articulos_brl DESC, estado_cliente;

-- 4. Segmentacion RFM interpretable.
-- Recencia: <=90, 91-180, >180 dias. Frecuencia: 1, 2, >=3 pedidos.
-- Monetary: cuartiles de distribucion acumulada (CUME_DIST), solo clientes
-- completos; los empates conservan el mismo puntaje. Los grupos pueden
-- tener tamanos desiguales. Los segmentos son reglas de negocio descriptivas.
SELECT customer_segment AS segmento,
       COUNT(*) AS clientes,
       SUM(frequency_orders) AS pedidos_entregados,
       ROUND(AVG(recency_days), 2) AS recencia_media_dias,
       ROUND(AVG(frequency_orders), 2) AS frecuencia_media,
       ROUND(AVG(monetary_brl), 2) AS gasto_medio_cliente_completo_brl,
       SUM(known_items_brl) AS ventas_articulos_brl,
       ROUND(100.0 * COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0), 2) AS pct_clientes
FROM tmp_olist_clientes
GROUP BY customer_segment
ORDER BY ventas_articulos_brl DESC, segmento;

-- 5. Comparacion comercial: compra unica vs recurrente.
SELECT CASE WHEN frequency_orders = 1 THEN 'Compra unica' ELSE 'Recurrente' END AS tipo_cliente,
       COUNT(*) AS clientes,
       SUM(frequency_orders) AS pedidos_entregados,
       SUM(known_items_brl) AS ventas_articulos_brl,
       ROUND(AVG(monetary_brl), 2) AS gasto_medio_cliente_completo_brl
FROM tmp_olist_clientes
GROUP BY tipo_cliente
ORDER BY tipo_cliente;

-- 6. Reconciliacion con los resultados de 04_analisis_comercial.sql.
-- La tabla temporal se lee una sola vez dentro de esta sentencia.
-- Los valores de referencia corresponden a quality_v1 ya validada.
WITH totals AS (
    SELECT COUNT(*) AS customers_count,
           COUNT(DISTINCT customer_unique_id) AS distinct_customers,
           SUM(frequency_orders) AS orders_count,
           SUM(frequency_orders - pedidos_sin_articulos) AS orders_with_items,
           SUM(known_items_brl) AS items_brl,
           SUM(CASE WHEN customer_segment IS NULL OR customer_segment = '' THEN 1 ELSE 0 END) AS missing_segment,
           SUM(CASE WHEN recency_days IS NULL OR recency_days < 1 OR frequency_orders < 1 THEN 1 ELSE 0 END) AS invalid_rf,
           SUM(CASE WHEN (pedidos_sin_articulos = 0 AND (monetary_score IS NULL OR monetary_score NOT BETWEEN 1 AND 4))
                      OR (pedidos_sin_articulos > 0 AND monetary_score IS NOT NULL) THEN 1 ELSE 0 END) AS invalid_m
    FROM tmp_olist_clientes
), control_catalog AS (
    SELECT 1 AS control_id, 'Clientes con entregas' AS control_name, 93358 AS expected_value
    UNION ALL SELECT 2, 'Clientes distintos', 93358
    UNION ALL SELECT 3, 'Pedidos entregados', 96478
    UNION ALL SELECT 4, 'Pedidos entregados con articulos', 96478
    UNION ALL SELECT 5, 'Ventas articulos entregados BRL', 13221498.11
    UNION ALL SELECT 6, 'Clientes sin segmento', 0
    UNION ALL SELECT 7, 'Recencia o frecuencia invalida', 0
    UNION ALL SELECT 8, 'Puntajes monetarios invalidos', 0
), checks_data AS (
    SELECT c.control_id, c.control_name, c.expected_value,
           CASE c.control_id
               WHEN 1 THEN t.customers_count
               WHEN 2 THEN t.distinct_customers
               WHEN 3 THEN t.orders_count
               WHEN 4 THEN t.orders_with_items
               WHEN 5 THEN t.items_brl
               WHEN 6 THEN t.missing_segment
               WHEN 7 THEN t.invalid_rf
               WHEN 8 THEN t.invalid_m
           END AS observed_value
    FROM totals AS t CROSS JOIN control_catalog AS c
)
SELECT control_name, expected_value, observed_value,
       CASE WHEN expected_value = observed_value THEN 'OK' ELSE 'ERROR' END AS result
FROM checks_data
ORDER BY control_id;

DROP TEMPORARY TABLE tmp_olist_clientes;
