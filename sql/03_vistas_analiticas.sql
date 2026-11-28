-- Olist Business Analytics | MySQL 8.0
-- Capa analitica: una fila por pedido o por articulo, segun la vista.
-- No modifica las tablas ni los datos de origen.
USE olist_analytics;

-- Agregaciones independientes: evitan multiplicar filas e importes
-- al combinar relaciones de uno a muchos.
CREATE OR REPLACE VIEW vw_order_items_summary AS
SELECT order_id,
       COUNT(*) AS item_count,
       SUM(price) AS items_amount_brl,
       SUM(freight_value) AS freight_amount_brl
FROM order_items
GROUP BY order_id;

CREATE OR REPLACE VIEW vw_order_payments_summary AS
SELECT order_id,
       COUNT(*) AS payment_count,
       SUM(payment_value) AS payments_amount_brl
FROM order_payments
GROUP BY order_id;

CREATE OR REPLACE VIEW vw_order_reviews_summary AS
SELECT order_id,
       COUNT(*) AS review_count,
       AVG(review_score) AS avg_review_score
FROM order_reviews
GROUP BY order_id;

-- Granularidad: un pedido. Incluye todos los estados.
-- Los importes ausentes permanecen NULL: no equivalen a un pago cero.
-- El tiempo de entrega exige estado delivered y cronologia sin alertas.
-- La puntualidad compara fechas calendario (la fecha estimada no tiene hora util).
CREATE OR REPLACE VIEW vw_orders_analytics AS
SELECT o.order_id,
       o.customer_id,
       c.customer_unique_id,
       c.customer_state,
       c.customer_city,
       o.order_status,
       o.order_purchase_timestamp,
       DATE(o.order_purchase_timestamp) AS purchase_date,
       o.order_approved_at,
       o.order_delivered_carrier_date,
       o.order_delivered_customer_date,
       o.order_estimated_delivery_date,
       COALESCE(i.item_count, 0) AS item_count,
       i.items_amount_brl,
       i.freight_amount_brl,
       i.items_amount_brl + i.freight_amount_brl AS items_with_freight_brl,
       COALESCE(p.payment_count, 0) AS payment_count,
       p.payments_amount_brl,
       COALESCE(r.review_count, 0) AS review_count,
       r.avg_review_score,
       o.dq_any_chronology_anomaly,
       o.dq_without_items,
       o.dq_without_payments,
       o.dq_without_reviews,
       CASE WHEN o.order_status = 'delivered'
                 AND o.dq_any_chronology_anomaly = 0
                 AND o.order_delivered_customer_date IS NOT NULL
                 AND o.order_delivered_customer_date >= o.order_purchase_timestamp
            THEN TIMESTAMPDIFF(SECOND, o.order_purchase_timestamp,
                               o.order_delivered_customer_date) / 86400.0
            ELSE NULL END AS delivery_days,
       CASE WHEN o.order_status = 'delivered'
                 AND o.dq_any_chronology_anomaly = 0
                 AND o.order_delivered_customer_date IS NOT NULL
                 AND o.order_delivered_customer_date >= o.order_purchase_timestamp
            THEN DATEDIFF(o.order_delivered_customer_date,
                          o.order_estimated_delivery_date)
            ELSE NULL END AS delay_days,
       CASE WHEN o.order_status = 'delivered'
                 AND o.dq_any_chronology_anomaly = 0
                 AND o.order_delivered_customer_date IS NOT NULL
                 AND o.order_delivered_customer_date >= o.order_purchase_timestamp
            THEN CASE WHEN DATE(o.order_delivered_customer_date) <= DATE(o.order_estimated_delivery_date)
                      THEN 1 ELSE 0 END
            ELSE NULL END AS delivered_on_time
FROM orders AS o
JOIN customers AS c ON c.customer_id = o.customer_id
LEFT JOIN vw_order_items_summary AS i ON i.order_id = o.order_id
LEFT JOIN vw_order_payments_summary AS p ON p.order_id = o.order_id
LEFT JOIN vw_order_reviews_summary AS r ON r.order_id = o.order_id;

-- Granularidad: un articulo de pedido. No incluye importes de pagos
-- ni puntuaciones de pedido, para evitar agregaciones incorrectas.
-- Las categorias sin traduccion conservan su nombre de origen.
CREATE OR REPLACE VIEW vw_items_analytics AS
SELECT i.order_id,
       i.order_item_id,
       i.product_id,
       i.seller_id,
       o.customer_id,
       c.customer_unique_id,
       c.customer_state,
       s.seller_state,
       o.order_status,
       DATE(o.order_purchase_timestamp) AS purchase_date,
       p.product_category_name,
       COALESCE(t.product_category_name_english, p.category_for_analysis) AS category_label,
       i.price AS item_amount_brl,
       i.freight_value AS freight_amount_brl,
       i.price + i.freight_value AS item_with_freight_brl,
       p.dq_category_missing,
       p.dq_category_untranslated
FROM order_items AS i
JOIN orders AS o ON o.order_id = i.order_id
JOIN customers AS c ON c.customer_id = o.customer_id
JOIN products AS p ON p.product_id = i.product_id
JOIN sellers AS s ON s.seller_id = i.seller_id
LEFT JOIN category_translations AS t ON t.product_category_name = p.product_category_name;

-- Reconciliacion optimizada: calcular cada agregado una sola vez.
-- Las vistas y las tablas base se consultan una vez cada una.
WITH base_orders AS (
    SELECT COUNT(*) AS orders_count,
           SUM(dq_without_payments) AS without_payments,
           SUM(dq_without_items) AS without_items,
           SUM(dq_without_reviews) AS without_reviews
    FROM orders
), base_items AS (
    SELECT COUNT(*) AS items_count, SUM(price) AS items_brl,
           SUM(freight_value) AS freight_brl
    FROM order_items
), base_payments AS (
    SELECT COUNT(*) AS payments_count, SUM(payment_value) AS payments_brl
    FROM order_payments
), base_reviews AS (
    SELECT COUNT(*) AS reviews_count FROM order_reviews
), analytics_orders AS (
    SELECT COUNT(*) AS orders_count, COUNT(DISTINCT order_id) AS distinct_orders,
           SUM(item_count) AS items_count, SUM(items_amount_brl) AS items_brl,
           SUM(freight_amount_brl) AS freight_brl,
           SUM(payment_count) AS payments_count, SUM(payments_amount_brl) AS payments_brl,
           SUM(review_count) AS reviews_count,
           SUM(CASE WHEN payments_amount_brl IS NULL THEN 1 ELSE 0 END) AS without_payments,
           SUM(CASE WHEN item_count = 0 THEN 1 ELSE 0 END) AS without_items,
           SUM(CASE WHEN review_count = 0 THEN 1 ELSE 0 END) AS without_reviews
    FROM vw_orders_analytics
), analytics_items AS (
    SELECT COUNT(*) AS items_count, SUM(item_amount_brl) AS items_brl,
           SUM(freight_amount_brl) AS freight_brl
    FROM vw_items_analytics
), controls AS (
    SELECT 1 AS control_id, 'Pedidos' AS control_name
    UNION ALL
    SELECT 2 AS control_id, 'Pedidos unicos' AS control_name
    UNION ALL
    SELECT 3 AS control_id, 'Articulos' AS control_name
    UNION ALL
    SELECT 4 AS control_id, 'Articulos por pedido' AS control_name
    UNION ALL
    SELECT 5 AS control_id, 'Importe articulos por pedido BRL' AS control_name
    UNION ALL
    SELECT 6 AS control_id, 'Importe articulos detalle BRL' AS control_name
    UNION ALL
    SELECT 7 AS control_id, 'Fletes por pedido BRL' AS control_name
    UNION ALL
    SELECT 8 AS control_id, 'Fletes detalle BRL' AS control_name
    UNION ALL
    SELECT 9 AS control_id, 'Registros de pago' AS control_name
    UNION ALL
    SELECT 10 AS control_id, 'Importe pagos BRL' AS control_name
    UNION ALL
    SELECT 11 AS control_id, 'Registros de resenas' AS control_name
    UNION ALL
    SELECT 12 AS control_id, 'Pedidos sin pagos' AS control_name
    UNION ALL
    SELECT 13 AS control_id, 'Pedidos sin articulos' AS control_name
    UNION ALL
    SELECT 14 AS control_id, 'Pedidos sin resenas' AS control_name
), reconciliation AS (
    SELECT k.control_id, k.control_name,
           CASE k.control_id
               WHEN 1 THEN b.orders_count
               WHEN 2 THEN b.orders_count
               WHEN 3 THEN i.items_count
               WHEN 4 THEN i.items_count
               WHEN 5 THEN i.items_brl
               WHEN 6 THEN i.items_brl
               WHEN 7 THEN i.freight_brl
               WHEN 8 THEN i.freight_brl
               WHEN 9 THEN p.payments_count
               WHEN 10 THEN p.payments_brl
               WHEN 11 THEN r.reviews_count
               WHEN 12 THEN b.without_payments
               WHEN 13 THEN b.without_items
               WHEN 14 THEN b.without_reviews
           END AS expected_value,
           CASE k.control_id
               WHEN 1 THEN a.orders_count
               WHEN 2 THEN a.distinct_orders
               WHEN 3 THEN d.items_count
               WHEN 4 THEN a.items_count
               WHEN 5 THEN a.items_brl
               WHEN 6 THEN d.items_brl
               WHEN 7 THEN a.freight_brl
               WHEN 8 THEN d.freight_brl
               WHEN 9 THEN a.payments_count
               WHEN 10 THEN a.payments_brl
               WHEN 11 THEN a.reviews_count
               WHEN 12 THEN a.without_payments
               WHEN 13 THEN a.without_items
               WHEN 14 THEN a.without_reviews
           END AS observed_value
    FROM controls AS k
    CROSS JOIN base_orders AS b
    CROSS JOIN base_items AS i
    CROSS JOIN base_payments AS p
    CROSS JOIN base_reviews AS r
    CROSS JOIN analytics_orders AS a
    CROSS JOIN analytics_items AS d
)
SELECT control_name, expected_value, observed_value,
       CASE WHEN expected_value = observed_value THEN 'OK' ELSE 'ERROR' END AS result
FROM reconciliation
ORDER BY control_id;
