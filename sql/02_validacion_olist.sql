-- Reconciliacion de la carga con la auditoria quality_v1 del 19/11/2026.
USE olist_analytics;

-- 1. Las nueve tablas: todas las filas deben indicar OK.
SELECT tabla, esperado, obtenido, IF(esperado = obtenido, 'OK', 'ERROR') AS estado
FROM (
  SELECT 'customers' AS tabla, 99441 AS esperado, COUNT(*) AS obtenido FROM `customers`
UNION ALL
  SELECT 'sellers' AS tabla, 3095 AS esperado, COUNT(*) AS obtenido FROM `sellers`
UNION ALL
  SELECT 'products' AS tabla, 32951 AS esperado, COUNT(*) AS obtenido FROM `products`
UNION ALL
  SELECT 'orders' AS tabla, 99441 AS esperado, COUNT(*) AS obtenido FROM `orders`
UNION ALL
  SELECT 'order_items' AS tabla, 112650 AS esperado, COUNT(*) AS obtenido FROM `order_items`
UNION ALL
  SELECT 'order_payments' AS tabla, 103886 AS esperado, COUNT(*) AS obtenido FROM `order_payments`
UNION ALL
  SELECT 'order_reviews' AS tabla, 99224 AS esperado, COUNT(*) AS obtenido FROM `order_reviews`
UNION ALL
  SELECT 'geolocation' AS tabla, 738332 AS esperado, COUNT(*) AS obtenido FROM `geolocation`
UNION ALL
  SELECT 'category_translations' AS tabla, 71 AS esperado, COUNT(*) AS obtenido FROM `category_translations`
) AS conteos;

-- 2. Indicadores de calidad: todos deben indicar OK.
SELECT tabla, indicador, esperado, obtenido, IF(esperado = obtenido, 'OK', 'ERROR') AS estado
FROM (
  SELECT 'customers' AS tabla, 'dq_zip_invalid' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_zip_invalid`), 0) AS obtenido FROM `customers`
UNION ALL
  SELECT 'customers' AS tabla, 'dq_zip_missing' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_zip_missing`), 0) AS obtenido FROM `customers`
UNION ALL
  SELECT 'sellers' AS tabla, 'dq_zip_invalid' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_zip_invalid`), 0) AS obtenido FROM `sellers`
UNION ALL
  SELECT 'sellers' AS tabla, 'dq_zip_missing' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_zip_missing`), 0) AS obtenido FROM `sellers`
UNION ALL
  SELECT 'geolocation' AS tabla, 'dq_zip_invalid' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_zip_invalid`), 0) AS obtenido FROM `geolocation`
UNION ALL
  SELECT 'geolocation' AS tabla, 'dq_zip_missing' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_zip_missing`), 0) AS obtenido FROM `geolocation`
UNION ALL
  SELECT 'products' AS tabla, 'dq_category_missing' AS indicador, 610 AS esperado, COALESCE(SUM(`dq_category_missing`), 0) AS obtenido FROM `products`
UNION ALL
  SELECT 'products' AS tabla, 'dq_category_untranslated' AS indicador, 13 AS esperado, COALESCE(SUM(`dq_category_untranslated`), 0) AS obtenido FROM `products`
UNION ALL
  SELECT 'products' AS tabla, 'dq_physical_data_missing' AS indicador, 2 AS esperado, COALESCE(SUM(`dq_physical_data_missing`), 0) AS obtenido FROM `products`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_invalid_order_purchase_timestamp' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_invalid_order_purchase_timestamp`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_invalid_order_approved_at' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_invalid_order_approved_at`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_invalid_order_delivered_carrier_date' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_invalid_order_delivered_carrier_date`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_invalid_order_delivered_customer_date' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_invalid_order_delivered_customer_date`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_invalid_order_estimated_delivery_date' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_invalid_order_estimated_delivery_date`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_approval_before_purchase' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_approval_before_purchase`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_dispatch_before_purchase' AS indicador, 166 AS esperado, COALESCE(SUM(`dq_dispatch_before_purchase`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_dispatch_before_approval' AS indicador, 1359 AS esperado, COALESCE(SUM(`dq_dispatch_before_approval`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_delivery_before_purchase' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_delivery_before_purchase`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_delivery_before_dispatch' AS indicador, 23 AS esperado, COALESCE(SUM(`dq_delivery_before_dispatch`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_any_chronology_anomaly' AS indicador, 1382 AS esperado, COALESCE(SUM(`dq_any_chronology_anomaly`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_without_items' AS indicador, 775 AS esperado, COALESCE(SUM(`dq_without_items`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_without_payments' AS indicador, 1 AS esperado, COALESCE(SUM(`dq_without_payments`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_without_reviews' AS indicador, 768 AS esperado, COALESCE(SUM(`dq_without_reviews`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_delivered_missing_order_approved_at' AS indicador, 14 AS esperado, COALESCE(SUM(`dq_delivered_missing_order_approved_at`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_delivered_missing_order_delivered_carrier_date' AS indicador, 2 AS esperado, COALESCE(SUM(`dq_delivered_missing_order_delivered_carrier_date`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'orders' AS tabla, 'dq_delivered_missing_order_delivered_customer_date' AS indicador, 8 AS esperado, COALESCE(SUM(`dq_delivered_missing_order_delivered_customer_date`), 0) AS obtenido FROM `orders`
UNION ALL
  SELECT 'order_items' AS tabla, 'dq_nonpositive_price' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_nonpositive_price`), 0) AS obtenido FROM `order_items`
UNION ALL
  SELECT 'order_items' AS tabla, 'dq_negative_freight' AS indicador, 0 AS esperado, COALESCE(SUM(`dq_negative_freight`), 0) AS obtenido FROM `order_items`
UNION ALL
  SELECT 'order_payments' AS tabla, 'dq_nonpositive_payment' AS indicador, 9 AS esperado, COALESCE(SUM(`dq_nonpositive_payment`), 0) AS obtenido FROM `order_payments`
UNION ALL
  SELECT 'order_payments' AS tabla, 'dq_nonpositive_installments' AS indicador, 2 AS esperado, COALESCE(SUM(`dq_nonpositive_installments`), 0) AS obtenido FROM `order_payments`
UNION ALL
  SELECT 'order_reviews' AS tabla, 'dq_comment_missing' AS indicador, 58247 AS esperado, COALESCE(SUM(`dq_comment_missing`), 0) AS obtenido FROM `order_reviews`
) AS indicadores;

-- 3. Integridad referencial: cero filas sin padre.
SELECT 'orders.customer_id -> customers.customer_id' AS relacion, COUNT(*) AS sin_padre FROM `orders` c LEFT JOIN `customers` p ON c.`customer_id` = p.`customer_id` WHERE p.`customer_id` IS NULL
UNION ALL
SELECT 'order_items.order_id -> orders.order_id' AS relacion, COUNT(*) AS sin_padre FROM `order_items` c LEFT JOIN `orders` p ON c.`order_id` = p.`order_id` WHERE p.`order_id` IS NULL
UNION ALL
SELECT 'order_items.product_id -> products.product_id' AS relacion, COUNT(*) AS sin_padre FROM `order_items` c LEFT JOIN `products` p ON c.`product_id` = p.`product_id` WHERE p.`product_id` IS NULL
UNION ALL
SELECT 'order_items.seller_id -> sellers.seller_id' AS relacion, COUNT(*) AS sin_padre FROM `order_items` c LEFT JOIN `sellers` p ON c.`seller_id` = p.`seller_id` WHERE p.`seller_id` IS NULL
UNION ALL
SELECT 'order_payments.order_id -> orders.order_id' AS relacion, COUNT(*) AS sin_padre FROM `order_payments` c LEFT JOIN `orders` p ON c.`order_id` = p.`order_id` WHERE p.`order_id` IS NULL
UNION ALL
SELECT 'order_reviews.order_id -> orders.order_id' AS relacion, COUNT(*) AS sin_padre FROM `order_reviews` c LEFT JOIN `orders` p ON c.`order_id` = p.`order_id` WHERE p.`order_id` IS NULL;

-- 4. Claves primarias y foraneas instaladas.
SELECT table_name, constraint_name, constraint_type
FROM information_schema.table_constraints
WHERE constraint_schema = 'olist_analytics'
  AND constraint_type IN ('PRIMARY KEY','FOREIGN KEY')
ORDER BY table_name, constraint_type, constraint_name;

-- 5. Totales de control (no equivalen a ingresos realizados).
SELECT COUNT(*) AS items, SUM(price) AS importe_articulos_brl,
       SUM(freight_value) AS importe_fletes_brl FROM order_items;
SELECT COUNT(*) AS registros_pago, SUM(payment_value) AS importe_pagos_brl
FROM order_payments;

-- 6. Pedidos por estado, sin multiplicar filas mediante joins.
SELECT order_status, COUNT(*) AS pedidos FROM orders
GROUP BY order_status ORDER BY pedidos DESC;

-- 7. Cobertura de categorias, sin imponer traduccion obligatoria.
SELECT p.product_category_name, COUNT(*) AS productos
FROM products p LEFT JOIN category_translations t
  ON p.product_category_name = t.product_category_name
WHERE p.product_category_name IS NOT NULL AND t.product_category_name IS NULL
GROUP BY p.product_category_name ORDER BY productos DESC;
