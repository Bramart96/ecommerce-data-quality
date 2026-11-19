-- Olist Business Analytics | MySQL 8.0
-- Requiere ejecutar previamente 03_vistas_analiticas.sql.
-- Moneda: BRL. Periodo: fecha de compra, no fecha de entrega ni de cobro.
-- Venta comercial (proxy): suma de precios de articulos de pedidos delivered.
-- No representa ingresos netos: no se dispone de devoluciones, comisiones o costos.
USE olist_analytics;

-- Materializar una sola vez la granularidad por pedido durante esta sesion.
-- La tabla temporal no modifica las tablas ni las vistas permanentes.
DROP TEMPORARY TABLE IF EXISTS tmp_olist_comercial;
CREATE TEMPORARY TABLE tmp_olist_comercial ENGINE=InnoDB AS
SELECT order_id, customer_unique_id, order_status, purchase_date,
       item_count, items_amount_brl, freight_amount_brl,
       items_with_freight_brl, payment_count, payments_amount_brl
FROM vw_orders_analytics;

-- 1. Resumen ejecutivo: separar universo de pedidos de ventas entregadas.
-- El ticket excluye pedidos entregados sin articulos; no imputa cero.
SELECT COUNT(*) AS pedidos_totales,
       COUNT(CASE WHEN order_status = 'delivered' THEN 1 END) AS pedidos_entregados,
       ROUND(100.0 * COUNT(CASE WHEN order_status = 'delivered' THEN 1 END)
             / NULLIF(COUNT(*), 0), 2) AS pct_entregados,
       COUNT(DISTINCT CASE WHEN order_status = 'delivered' THEN customer_unique_id END)
           AS clientes_con_entregas,
       COUNT(CASE WHEN order_status = 'delivered' AND item_count > 0 THEN 1 END)
           AS pedidos_entregados_con_articulos,
       SUM(CASE WHEN order_status = 'delivered' THEN item_count ELSE 0 END) AS articulos_entregados,
       SUM(CASE WHEN order_status = 'delivered' THEN items_amount_brl END) AS ventas_articulos_brl,
       SUM(CASE WHEN order_status = 'delivered' THEN freight_amount_brl END) AS fletes_entregados_brl,
       SUM(CASE WHEN order_status = 'delivered' THEN payments_amount_brl END) AS pagos_entregados_brl,
       ROUND(AVG(CASE WHEN order_status = 'delivered' AND item_count > 0
                      THEN items_amount_brl END), 2) AS ticket_articulos_brl,
       COUNT(CASE WHEN order_status = 'delivered' AND payment_count = 0 THEN 1 END)
           AS entregados_sin_pago
FROM tmp_olist_comercial;

-- 2. Evolucion mensual por fecha de compra y variacion intermensual.
-- Los meses extremos pueden tener cobertura parcial. No se imputan meses ausentes.
-- La variacion solo se calcula si existe el mes anterior consecutivo y su valor es positivo.
WITH monthly AS (
    SELECT YEAR(purchase_date) AS anio, MONTH(purchase_date) AS mes,
           COUNT(*) AS pedidos_totales,
           COUNT(CASE WHEN order_status = 'delivered' THEN 1 END) AS pedidos_entregados,
           COUNT(DISTINCT CASE WHEN order_status = 'delivered' THEN customer_unique_id END)
               AS clientes_con_entregas,
           SUM(CASE WHEN order_status = 'delivered' THEN item_count ELSE 0 END) AS articulos_entregados,
           SUM(CASE WHEN order_status = 'delivered' THEN items_amount_brl END) AS ventas_articulos_brl,
           SUM(CASE WHEN order_status = 'delivered' THEN freight_amount_brl END) AS fletes_entregados_brl,
           SUM(CASE WHEN order_status = 'delivered' THEN payments_amount_brl END) AS pagos_entregados_brl,
           ROUND(AVG(CASE WHEN order_status = 'delivered' AND item_count > 0
                          THEN items_amount_brl END), 2) AS ticket_articulos_brl
    FROM tmp_olist_comercial
    GROUP BY YEAR(purchase_date), MONTH(purchase_date)
), comparisons AS (
    SELECT monthly.*,
           LAG(anio * 12 + mes) OVER (ORDER BY anio, mes) AS periodo_anterior,
           LAG(ventas_articulos_brl) OVER (ORDER BY anio, mes) AS ventas_mes_anterior_brl,
           MIN(anio * 12 + mes) OVER () AS primer_periodo,
           MAX(anio * 12 + mes) OVER () AS ultimo_periodo
    FROM monthly
)
SELECT CONCAT(anio, '-', LPAD(mes, 2, '0')) AS periodo,
       pedidos_totales, pedidos_entregados, clientes_con_entregas, articulos_entregados,
       ventas_articulos_brl, fletes_entregados_brl, pagos_entregados_brl, ticket_articulos_brl,
       CASE WHEN periodo_anterior = anio * 12 + mes - 1 AND ventas_mes_anterior_brl > 0
            THEN ROUND(100.0 * (ventas_articulos_brl - ventas_mes_anterior_brl)
                       / ventas_mes_anterior_brl, 2) END AS variacion_ventas_mensual_pct,
       CASE WHEN anio * 12 + mes IN (primer_periodo, ultimo_periodo)
            THEN 'REVISAR COBERTURA' ELSE 'INTERIOR' END AS cobertura_periodo
FROM comparisons
ORDER BY anio, mes;

-- 3. Distribucion por estado: importes de todos los estados, no ventas netas.
WITH status_totals AS (
    SELECT order_status, COUNT(*) AS pedidos,
           SUM(item_count) AS articulos,
           SUM(items_amount_brl) AS importe_articulos_brl,
           SUM(freight_amount_brl) AS importe_fletes_brl,
           SUM(payments_amount_brl) AS importe_pagos_brl,
           COUNT(CASE WHEN item_count = 0 THEN 1 END) AS pedidos_sin_articulos,
           COUNT(CASE WHEN payment_count = 0 THEN 1 END) AS pedidos_sin_pagos
    FROM tmp_olist_comercial
    GROUP BY order_status
)
SELECT status_totals.*,
       ROUND(100.0 * pedidos / NULLIF(SUM(pedidos) OVER (), 0), 2) AS pct_pedidos
FROM status_totals
ORDER BY pedidos DESC, order_status;

-- 4. Metodos de pago de pedidos entregados (granularidad: registro de pago).
-- Un pedido puede utilizar varios medios; los conteos por medio no son aditivos.
WITH payment_methods AS (
    SELECT p.payment_type, COUNT(*) AS registros_pago,
           COUNT(DISTINCT p.order_id) AS pedidos_con_medio,
           SUM(p.payment_value) AS importe_pago_brl
    FROM order_payments AS p
    JOIN orders AS o ON o.order_id = p.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY p.payment_type
)
SELECT payment_methods.*,
       ROUND(100.0 * importe_pago_brl / NULLIF(SUM(importe_pago_brl) OVER (), 0), 2)
           AS pct_importe_pagos
FROM payment_methods
ORDER BY importe_pago_brl DESC, payment_type;

-- 5. Reconciliacion comercial por estado. No equiparar precio + flete con pago.
-- Solo se comparan importes cuando ambos existen; diferencia = pagos - articulos - fletes.
SELECT order_status,
       COUNT(*) AS pedidos,
       COUNT(CASE WHEN items_with_freight_brl IS NOT NULL AND payments_amount_brl IS NOT NULL THEN 1 END)
           AS pedidos_comparables,
       COUNT(CASE WHEN items_with_freight_brl IS NULL OR payments_amount_brl IS NULL THEN 1 END)
           AS pedidos_no_comparables,
       COUNT(CASE WHEN ABS(payments_amount_brl - items_with_freight_brl) > 0.01 THEN 1 END)
           AS pedidos_diferencia_mayor_un_centavo,
       SUM(payments_amount_brl - items_with_freight_brl) AS diferencia_neta_brl,
       SUM(ABS(payments_amount_brl - items_with_freight_brl)) AS diferencia_absoluta_brl
FROM tmp_olist_comercial
GROUP BY order_status
ORDER BY pedidos DESC, order_status;

-- 6. Controles contra los resultados previamente validados (dataset quality_v1).
-- Debe devolver OK en los seis casos. No certifica por si solo todas las metricas.
-- Una unica referencia a la tabla temporal evita el error 1137 de MySQL.
WITH totals AS (
    SELECT COUNT(*) AS pedidos, COUNT(DISTINCT order_id) AS pedidos_unicos,
           COUNT(CASE WHEN order_status = 'delivered' THEN 1 END) AS entregados,
           SUM(items_amount_brl) AS articulos_brl,
           SUM(freight_amount_brl) AS fletes_brl,
           SUM(payments_amount_brl) AS pagos_brl
    FROM tmp_olist_comercial
), control_catalog AS (
    SELECT 1 AS control_id, 'Pedidos' AS control_name, 99441.00 AS expected_value
    UNION ALL SELECT 2, 'Pedidos unicos', 99441.00
    UNION ALL SELECT 3, 'Pedidos entregados', 96478.00
    UNION ALL SELECT 4, 'Articulos BRL (todos los estados)', 13591643.70
    UNION ALL SELECT 5, 'Fletes BRL (todos los estados)', 2251909.54
    UNION ALL SELECT 6, 'Pagos BRL (todos los estados)', 16008872.12
), checks_data AS (
    SELECT c.control_id, c.control_name, c.expected_value,
           CASE c.control_id
               WHEN 1 THEN t.pedidos
               WHEN 2 THEN t.pedidos_unicos
               WHEN 3 THEN t.entregados
               WHEN 4 THEN t.articulos_brl
               WHEN 5 THEN t.fletes_brl
               WHEN 6 THEN t.pagos_brl
           END AS observed_value
    FROM totals AS t CROSS JOIN control_catalog AS c
)
SELECT control_name, expected_value, observed_value,
       CASE WHEN expected_value = observed_value THEN 'OK' ELSE 'ERROR' END AS result
FROM checks_data
ORDER BY control_id;

DROP TEMPORARY TABLE tmp_olist_comercial;
