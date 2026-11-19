-- Olist Business Analytics | MySQL 8.0
-- Satisfaccion: distinguir una resena de un pedido con resenas.
-- Las comparaciones logisticas utilizan una fila por pedido y las mismas
-- reglas de elegibilidad y fechas calendario de 07_analisis_logistica.sql.
-- No se modifican tablas permanentes ni se imputan puntuaciones.
USE olist_analytics;

DROP TEMPORARY TABLE IF EXISTS tmp_olist_satisfaccion;
CREATE TEMPORARY TABLE tmp_olist_satisfaccion ENGINE=InnoDB AS
SELECT o.order_id, o.order_status, c.customer_state,
       DATE(o.order_purchase_timestamp) AS purchase_date,
       COALESCE(r.review_count, 0) AS review_count,
       r.avg_review_score,
       CASE WHEN o.order_status = 'delivered'
                 AND o.dq_any_chronology_anomaly = 0
                 AND o.order_delivered_customer_date IS NOT NULL
                 AND o.order_delivered_customer_date >= o.order_purchase_timestamp
            THEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date)
       END AS delay_days
FROM orders AS o
JOIN customers AS c ON c.customer_id = o.customer_id
LEFT JOIN vw_order_reviews_summary AS r ON r.order_id = o.order_id;

-- 1. KPIs a nivel pedido. Una puntuacion por pedido: media de sus resenas.
SELECT COUNT(*) AS pedidos_totales,
       COUNT(CASE WHEN review_count > 0 THEN 1 END) AS pedidos_con_resena,
       COUNT(CASE WHEN review_count = 0 THEN 1 END) AS pedidos_sin_resena,
       COUNT(CASE WHEN review_count > 1 THEN 1 END) AS pedidos_con_varias_resenas,
       SUM(review_count) AS resenas_totales,
       ROUND(100.0 * COUNT(avg_review_score) / NULLIF(COUNT(*), 0), 2) AS pct_cobertura,
       ROUND(AVG(avg_review_score), 4) AS puntuacion_media_por_pedido,
       ROUND(100.0 * COUNT(CASE WHEN avg_review_score >= 4 THEN 1 END)
           / NULLIF(COUNT(avg_review_score), 0), 2) AS pct_pedidos_puntuacion_alta,
       ROUND(100.0 * COUNT(CASE WHEN avg_review_score <= 2 THEN 1 END)
           / NULLIF(COUNT(avg_review_score), 0), 2) AS pct_pedidos_puntuacion_baja
FROM tmp_olist_satisfaccion;

-- 2. Distribucion a nivel resena. Los comentarios son opcionales.
WITH score_counts AS (
    SELECT review_score, COUNT(*) AS resenas,
           COUNT(CASE WHEN dq_comment_missing = 0 THEN 1 END) AS con_mensaje
    FROM order_reviews GROUP BY review_score
)
SELECT review_score AS puntuacion, resenas,
       ROUND(100.0 * resenas / NULLIF(SUM(resenas) OVER (), 0), 2) AS pct_resenas,
       con_mensaje,
       ROUND(100.0 * con_mensaje / NULLIF(resenas, 0), 2) AS pct_con_mensaje
FROM score_counts ORDER BY puntuacion;

-- 3. Satisfaccion y cobertura por estado del pedido.
SELECT order_status, COUNT(*) AS pedidos,
       COUNT(avg_review_score) AS pedidos_con_resena,
       ROUND(100.0 * COUNT(avg_review_score) / NULLIF(COUNT(*), 0), 2) AS pct_cobertura,
       ROUND(AVG(avg_review_score), 4) AS puntuacion_media_por_pedido,
       ROUND(100.0 * COUNT(CASE WHEN avg_review_score <= 2 THEN 1 END)
           / NULLIF(COUNT(avg_review_score), 0), 2) AS pct_puntuacion_baja
FROM tmp_olist_satisfaccion GROUP BY order_status ORDER BY pedidos DESC;

-- 4. Puntualidad vs satisfaccion. Incluye el universo evaluable y muestra
-- cobertura de resenas. Los porcentajes de puntuacion usan solo resenados.
SELECT CASE WHEN delay_days <= 0 THEN 'A tiempo' ELSE 'Tardia' END AS grupo_entrega,
       COUNT(*) AS entregas_evaluables,
       COUNT(avg_review_score) AS pedidos_con_resena,
       ROUND(100.0 * COUNT(avg_review_score) / NULLIF(COUNT(*), 0), 2) AS pct_cobertura,
       ROUND(AVG(avg_review_score), 4) AS puntuacion_media_por_pedido,
       ROUND(100.0 * COUNT(CASE WHEN avg_review_score <= 2 THEN 1 END)
           / NULLIF(COUNT(avg_review_score), 0), 2) AS pct_puntuacion_baja
FROM tmp_olist_satisfaccion WHERE delay_days IS NOT NULL
GROUP BY CASE WHEN delay_days <= 0 THEN 'A tiempo' ELSE 'Tardia' END
ORDER BY grupo_entrega;

-- 5. Satisfaccion por magnitud de demora. Asociacion descriptiva, no causal.
WITH classified AS (
    SELECT CASE WHEN delay_days < 0 THEN 1 WHEN delay_days = 0 THEN 2
                WHEN delay_days <= 3 THEN 3 WHEN delay_days <= 7 THEN 4
                WHEN delay_days <= 14 THEN 5 ELSE 6 END AS bucket_id,
           avg_review_score
    FROM tmp_olist_satisfaccion WHERE delay_days IS NOT NULL
)
SELECT CASE bucket_id WHEN 1 THEN 'Anticipada' WHEN 2 THEN 'Fecha prometida'
           WHEN 3 THEN '1 a 3 dias tarde' WHEN 4 THEN '4 a 7 dias tarde'
           WHEN 5 THEN '8 a 14 dias tarde' ELSE '15 o mas dias tarde' END AS tramo,
       COUNT(*) AS entregas_evaluables, COUNT(avg_review_score) AS pedidos_con_resena,
       ROUND(AVG(avg_review_score), 4) AS puntuacion_media_por_pedido,
       ROUND(100.0 * COUNT(CASE WHEN avg_review_score <= 2 THEN 1 END)
           / NULLIF(COUNT(avg_review_score), 0), 2) AS pct_puntuacion_baja
FROM classified GROUP BY bucket_id ORDER BY bucket_id;

-- 6. Evolucion de satisfaccion por mes de compra de pedidos entregados.
SELECT DATE_FORMAT(purchase_date, '%Y-%m') AS periodo,
       COUNT(*) AS pedidos_entregados, COUNT(avg_review_score) AS pedidos_con_resena,
       ROUND(100.0 * COUNT(avg_review_score) / NULLIF(COUNT(*), 0), 2) AS pct_cobertura,
       ROUND(AVG(avg_review_score), 4) AS puntuacion_media_por_pedido
FROM tmp_olist_satisfaccion WHERE order_status = 'delivered'
GROUP BY DATE_FORMAT(purchase_date, '%Y-%m') ORDER BY periodo;

-- 7. Controles contra la auditoria Python y el bloque logistico validado.
-- Una sola lectura de la tabla temporal; no se referencia repetidamente
-- desde ramas UNION ALL (evita MySQL 1137).
WITH totals AS (
    SELECT COUNT(*) AS orders_count, COUNT(DISTINCT order_id) AS unique_orders,
           COUNT(CASE WHEN order_status = 'delivered' THEN 1 END) AS delivered_count,
           SUM(review_count) AS reviews_count,
           COUNT(CASE WHEN review_count > 0 THEN 1 END) AS reviewed_orders,
           COUNT(CASE WHEN review_count = 0 THEN 1 END) AS unreviewed_orders,
           COUNT(CASE WHEN review_count > 1 THEN 1 END) AS multiple_reviews,
           COUNT(delay_days) AS evaluable_orders,
           COUNT(CASE WHEN delay_days <= 0 THEN 1 END) AS on_time_orders,
           COUNT(CASE WHEN delay_days > 0 THEN 1 END) AS late_orders,
           COUNT(CASE WHEN (review_count = 0 AND avg_review_score IS NOT NULL)
                        OR (review_count > 0 AND (avg_review_score IS NULL
                            OR avg_review_score < 1 OR avg_review_score > 5))
                        THEN 1 END) AS invalid_order_scores,
           COUNT(CASE WHEN delay_days IS NOT NULL AND order_status <> 'delivered' THEN 1 END) AS invalid_eligibility
    FROM tmp_olist_satisfaccion
), raw_reviews AS (
    SELECT COUNT(CASE WHEN review_score NOT BETWEEN 1 AND 5 OR review_score IS NULL THEN 1 END) AS invalid_scores,
           SUM(dq_comment_missing) AS missing_comments
    FROM order_reviews
), control_catalog AS (
    SELECT 1 AS control_id, 'Pedidos' AS control_name, 99441 AS expected_value
    UNION ALL SELECT 2, 'Pedidos unicos', 99441
    UNION ALL SELECT 3, 'Pedidos entregados', 96478
    UNION ALL SELECT 4, 'Resenas totales', 99224
    UNION ALL SELECT 5, 'Pedidos con resena', 98673
    UNION ALL SELECT 6, 'Pedidos sin resena', 768
    UNION ALL SELECT 7, 'Pedidos con varias resenas', 547
    UNION ALL SELECT 8, 'Entregas evaluables', 95097
    UNION ALL SELECT 9, 'Entregas a tiempo', 88587
    UNION ALL SELECT 10, 'Entregas tardias', 6510
    UNION ALL SELECT 11, 'Puntuaciones por pedido invalidas', 0
    UNION ALL SELECT 12, 'Puntuaciones de resenas invalidas', 0
    UNION ALL SELECT 13, 'Resenas sin mensaje', 58247
    UNION ALL SELECT 14, 'Pedidos no entregados con demora evaluable', 0
), checks_data AS (
    SELECT c.control_id, c.control_name, c.expected_value,
           CASE c.control_id WHEN 1 THEN t.orders_count WHEN 2 THEN t.unique_orders
                WHEN 3 THEN t.delivered_count WHEN 4 THEN t.reviews_count
                WHEN 5 THEN t.reviewed_orders WHEN 6 THEN t.unreviewed_orders
                WHEN 7 THEN t.multiple_reviews WHEN 8 THEN t.evaluable_orders
                WHEN 9 THEN t.on_time_orders WHEN 10 THEN t.late_orders
                WHEN 11 THEN t.invalid_order_scores WHEN 12 THEN r.invalid_scores
                WHEN 13 THEN r.missing_comments WHEN 14 THEN t.invalid_eligibility END AS observed_value
    FROM totals AS t CROSS JOIN raw_reviews AS r CROSS JOIN control_catalog AS c
)
SELECT control_name, expected_value, observed_value,
       CASE WHEN expected_value = observed_value THEN 'OK' ELSE 'ERROR' END AS result
FROM checks_data ORDER BY control_id;

DROP TEMPORARY TABLE tmp_olist_satisfaccion;
