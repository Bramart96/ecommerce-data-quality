-- Olist Business Analytics | MySQL 8.0
-- Granularidad: un pedido. Cohortes por fecha de compra.
-- Duraciones en dias de 24 horas; puntualidad por fecha calendario.
-- Misma elegibilidad que vw_orders_analytics; se consultan solo orders y customers
-- para evitar agregar pagos, articulos y resenas innecesariamente.
USE olist_analytics;

DROP TEMPORARY TABLE IF EXISTS tmp_olist_logistica;
CREATE TEMPORARY TABLE tmp_olist_logistica ENGINE=InnoDB AS
SELECT o.order_id, o.order_status, c.customer_state,
       DATE(o.order_purchase_timestamp) AS purchase_date,
       o.dq_any_chronology_anomaly,
       o.order_delivered_customer_date,
       CASE WHEN o.order_status = 'delivered'
                 AND o.dq_any_chronology_anomaly = 0
                 AND o.order_delivered_customer_date IS NOT NULL
                 AND o.order_delivered_customer_date >= o.order_purchase_timestamp
            THEN TIMESTAMPDIFF(SECOND, o.order_purchase_timestamp,
                               o.order_delivered_customer_date) / 86400.0
       END AS delivery_days,
       CASE WHEN o.order_status = 'delivered'
                 AND o.dq_any_chronology_anomaly = 0
                 AND o.order_delivered_customer_date IS NOT NULL
                 AND o.order_delivered_customer_date >= o.order_purchase_timestamp
            THEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date)
       END AS delay_days,
       CASE WHEN o.order_status = 'delivered'
                 AND o.dq_any_chronology_anomaly = 0
                 AND o.order_delivered_customer_date IS NOT NULL
                 AND o.order_delivered_customer_date >= o.order_purchase_timestamp
                 AND o.order_approved_at >= o.order_purchase_timestamp
                 AND o.order_delivered_carrier_date >= o.order_approved_at
                 AND o.order_delivered_customer_date >= o.order_delivered_carrier_date
            THEN TIMESTAMPDIFF(SECOND, o.order_approved_at,
                               o.order_delivered_carrier_date) / 86400.0
       END AS approval_to_dispatch_days,
       CASE WHEN o.order_status = 'delivered'
                 AND o.dq_any_chronology_anomaly = 0
                 AND o.order_delivered_customer_date IS NOT NULL
                 AND o.order_delivered_customer_date >= o.order_purchase_timestamp
                 AND o.order_delivered_carrier_date >= o.order_purchase_timestamp
                 AND o.order_delivered_customer_date >= o.order_delivered_carrier_date
            THEN TIMESTAMPDIFF(SECOND, o.order_delivered_carrier_date,
                               o.order_delivered_customer_date) / 86400.0
       END AS dispatch_to_delivery_days
FROM orders AS o
JOIN customers AS c ON c.customer_id = o.customer_id;

-- 1. KPIs. Los excluidos no se imputan como cero ni como entregas tardias.
SELECT COUNT(*) AS pedidos_totales,
       COUNT(CASE WHEN order_status = 'delivered' THEN 1 END) AS entregados,
       COUNT(delivery_days) AS entregas_evaluables,
       COUNT(CASE WHEN order_status = 'delivered' AND delivery_days IS NULL THEN 1 END) AS entregas_excluidas,
       ROUND(100.0 * COUNT(delivery_days) /
           NULLIF(COUNT(CASE WHEN order_status = 'delivered' THEN 1 END), 0), 2) AS pct_cobertura_entregadas,
       COUNT(CASE WHEN delay_days <= 0 THEN 1 END) AS entregas_a_tiempo,
       COUNT(CASE WHEN delay_days > 0 THEN 1 END) AS entregas_tardias,
       ROUND(100.0 * COUNT(CASE WHEN delay_days <= 0 THEN 1 END) / NULLIF(COUNT(delay_days), 0), 2) AS pct_a_tiempo,
       ROUND(AVG(delivery_days), 2) AS promedio_entrega_dias,
       ROUND(AVG(CASE WHEN delay_days > 0 THEN delay_days END), 2) AS demora_media_tardias_dias
FROM tmp_olist_logistica;

-- 2. Evolucion por mes de compra, no por mes de entrega.
-- Los meses sin entregas evaluables tienen indicadores NULL.
SELECT DATE_FORMAT(purchase_date, '%Y-%m') AS periodo,
       COUNT(*) AS pedidos,
       COUNT(CASE WHEN order_status = 'delivered' THEN 1 END) AS entregados,
       COUNT(delivery_days) AS evaluables,
       ROUND(AVG(delivery_days), 2) AS promedio_entrega_dias,
       COUNT(CASE WHEN delay_days > 0 THEN 1 END) AS tardios,
       ROUND(100.0 * COUNT(CASE WHEN delay_days <= 0 THEN 1 END) / NULLIF(COUNT(delay_days), 0), 2) AS pct_a_tiempo
FROM tmp_olist_logistica
GROUP BY DATE_FORMAT(purchase_date, '%Y-%m')
ORDER BY periodo;

-- 3. Estado del cliente (destino). Mostrar volumen para interpretar comparaciones.
SELECT customer_state AS estado_destino,
       COUNT(CASE WHEN order_status = 'delivered' THEN 1 END) AS entregados,
       COUNT(delivery_days) AS evaluables,
       ROUND(AVG(delivery_days), 2) AS promedio_entrega_dias,
       COUNT(CASE WHEN delay_days > 0 THEN 1 END) AS tardios,
       ROUND(100.0 * COUNT(CASE WHEN delay_days <= 0 THEN 1 END) / NULLIF(COUNT(delay_days), 0), 2) AS pct_a_tiempo
FROM tmp_olist_logistica
GROUP BY customer_state
ORDER BY evaluables DESC, estado_destino;

-- 4. Distribucion de demoras respecto de la fecha prometida.
WITH classified AS (
    SELECT CASE WHEN delay_days < 0 THEN 1 WHEN delay_days = 0 THEN 2
                WHEN delay_days <= 3 THEN 3 WHEN delay_days <= 7 THEN 4
                WHEN delay_days <= 14 THEN 5 ELSE 6 END AS bucket_id
    FROM tmp_olist_logistica WHERE delay_days IS NOT NULL
), counts_by_bucket AS (
    SELECT bucket_id, COUNT(*) AS pedidos FROM classified GROUP BY bucket_id
)
SELECT CASE bucket_id WHEN 1 THEN 'Anticipada' WHEN 2 THEN 'Fecha prometida'
           WHEN 3 THEN '1 a 3 dias tarde' WHEN 4 THEN '4 a 7 dias tarde'
           WHEN 5 THEN '8 a 14 dias tarde' ELSE '15 o mas dias tarde' END AS tramo,
       pedidos,
       ROUND(100.0 * pedidos / NULLIF(SUM(pedidos) OVER (), 0), 2) AS pct_evaluables
FROM counts_by_bucket ORDER BY bucket_id;

-- 5. Tiempos por etapa. Las bases pueden diferir por fechas faltantes.
SELECT COUNT(approval_to_dispatch_days) AS pedidos_aprobacion_despacho,
       ROUND(AVG(approval_to_dispatch_days), 2) AS promedio_aprobacion_despacho_dias,
       COUNT(dispatch_to_delivery_days) AS pedidos_despacho_entrega,
       ROUND(AVG(dispatch_to_delivery_days), 2) AS promedio_despacho_entrega_dias
FROM tmp_olist_logistica;

-- 6. Cobertura y motivos de exclusion mutuamente excluyentes.
-- Prioridad: alerta cronologica, falta de fecha, otra inconsistencia.
WITH classified AS (
    SELECT CASE WHEN order_status <> 'delivered' THEN 'No entregado'
                WHEN dq_any_chronology_anomaly = 1 THEN 'Anomalia cronologica'
                WHEN order_delivered_customer_date IS NULL THEN 'Fecha de entrega ausente'
                WHEN delivery_days IS NULL THEN 'Otra inconsistencia'
                ELSE 'Entrega evaluable' END AS motivo
    FROM tmp_olist_logistica
)
SELECT motivo, COUNT(*) AS pedidos FROM classified GROUP BY motivo ORDER BY pedidos DESC;

-- 7. Controles. Una sola referencia a la tabla temporal por sentencia.
-- Reconciliar elegibilidad con el criterio independiente de orders.
WITH base AS (
    SELECT COUNT(*) AS pedidos,
           COUNT(CASE WHEN order_status = 'delivered' THEN 1 END) AS entregados,
           SUM(dq_any_chronology_anomaly) AS anomalias,
           COUNT(CASE WHEN order_status = 'delivered' AND dq_any_chronology_anomaly = 0
                       AND order_delivered_customer_date >= order_purchase_timestamp THEN 1 END) AS evaluables,
           COUNT(CASE WHEN order_status = 'delivered' AND dq_any_chronology_anomaly = 0
                       AND order_delivered_customer_date >= order_purchase_timestamp
                       AND DATE(order_delivered_customer_date) <= DATE(order_estimated_delivery_date) THEN 1 END) AS a_tiempo
    FROM orders
), totals AS (
    SELECT COUNT(*) AS pedidos, COUNT(DISTINCT order_id) AS unicos,
           COUNT(CASE WHEN order_status = 'delivered' THEN 1 END) AS entregados,
           SUM(dq_any_chronology_anomaly) AS anomalias,
           COUNT(delivery_days) AS evaluables,
           COUNT(CASE WHEN delay_days <= 0 THEN 1 END) AS a_tiempo,
           COUNT(CASE WHEN delay_days > 0 THEN 1 END) AS tardios,
           COUNT(CASE WHEN delivery_days < 0 OR approval_to_dispatch_days < 0 OR dispatch_to_delivery_days < 0 THEN 1 END) AS duraciones_negativas,
           COUNT(CASE WHEN (delivery_days IS NOT NULL OR delay_days IS NOT NULL)
                       AND (order_status <> 'delivered' OR dq_any_chronology_anomaly <> 0) THEN 1 END) AS no_elegibles,
           COUNT(CASE WHEN (delivery_days IS NULL AND delay_days IS NOT NULL)
                       OR (delivery_days IS NOT NULL AND delay_days IS NULL) THEN 1 END) AS cobertura_incoherente
    FROM tmp_olist_logistica
), control_catalog AS (
    SELECT 1 AS control_id, 'Pedidos' AS control_name
    UNION ALL SELECT 2, 'Pedidos unicos'
    UNION ALL SELECT 3, 'Pedidos entregados'
    UNION ALL SELECT 4, 'Anomalias cronologicas (todos los estados)'
    UNION ALL SELECT 5, 'Entregas evaluables'
    UNION ALL SELECT 6, 'Entregas a tiempo'
    UNION ALL SELECT 7, 'Entregas a tiempo mas tardias'
    UNION ALL SELECT 8, 'Duraciones negativas'
    UNION ALL SELECT 9, 'Pedidos no elegibles con tiempos'
    UNION ALL SELECT 10, 'Cobertura temporal incoherente'
), checks_data AS (
    SELECT c.control_id, c.control_name,
           CASE c.control_id WHEN 1 THEN b.pedidos WHEN 2 THEN b.pedidos
                WHEN 3 THEN b.entregados WHEN 4 THEN b.anomalias
                WHEN 5 THEN b.evaluables WHEN 6 THEN b.a_tiempo
                WHEN 7 THEN b.evaluables ELSE 0 END AS expected_value,
           CASE c.control_id WHEN 1 THEN t.pedidos WHEN 2 THEN t.unicos
                WHEN 3 THEN t.entregados WHEN 4 THEN t.anomalias
                WHEN 5 THEN t.evaluables WHEN 6 THEN t.a_tiempo
                WHEN 7 THEN t.a_tiempo + t.tardios WHEN 8 THEN t.duraciones_negativas
                WHEN 9 THEN t.no_elegibles WHEN 10 THEN t.cobertura_incoherente END AS observed_value
    FROM totals AS t CROSS JOIN base AS b CROSS JOIN control_catalog AS c
)
SELECT control_name, expected_value, observed_value,
       CASE WHEN expected_value = observed_value THEN 'OK' ELSE 'ERROR' END AS result
FROM checks_data ORDER BY control_id;

DROP TEMPORARY TABLE tmp_olist_logistica;
