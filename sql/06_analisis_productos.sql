-- Olist Business Analytics | MySQL 8.0
-- Requiere 03_vistas_analiticas.sql.
-- Universo: articulos de pedidos delivered. Moneda: BRL.
-- Venta de articulos = SUM(price); no incluye flete, comisiones ni costos.
-- Cada fila representa un articulo de pedido; no se unen pagos ni resenas.
USE olist_analytics;

DROP TEMPORARY TABLE IF EXISTS tmp_olist_productos;
CREATE TEMPORARY TABLE tmp_olist_productos ENGINE=InnoDB AS
SELECT order_id, order_item_id, product_id, seller_id, seller_state,
       product_category_name, category_label, item_amount_brl,
       freight_amount_brl, dq_category_missing, dq_category_untranslated
FROM vw_items_analytics
WHERE order_status = 'delivered';

-- 1. Resumen comercial del catalogo y vendedores activos.
SELECT COUNT(*) AS articulos_entregados,
       COUNT(DISTINCT order_id) AS pedidos_con_articulos,
       COUNT(DISTINCT product_id) AS productos_con_entregas,
       COUNT(DISTINCT seller_id) AS vendedores_con_entregas,
       SUM(item_amount_brl) AS ventas_articulos_brl,
       SUM(freight_amount_brl) AS fletes_brl,
       ROUND(AVG(item_amount_brl), 2) AS precio_medio_articulo_brl,
       SUM(dq_category_missing) AS articulos_sin_categoria,
       SUM(dq_category_untranslated) AS articulos_sin_traduccion
FROM tmp_olist_productos;

-- 2. Categorias: ranking por ventas y participacion en el total.
-- Agrupar por categoria original y etiqueta evita fusionar categorias distintas.
-- Los pedidos por categoria no son aditivos entre categorias.
WITH category_totals AS (
    SELECT product_category_name, category_label,
           COUNT(*) AS articulos,
           COUNT(DISTINCT order_id) AS pedidos,
           COUNT(DISTINCT product_id) AS productos,
           SUM(item_amount_brl) AS ventas_brl,
           SUM(freight_amount_brl) AS fletes_brl,
           ROUND(AVG(item_amount_brl), 2) AS precio_medio_brl
    FROM tmp_olist_productos
    GROUP BY product_category_name, category_label
), ranked AS (
    SELECT category_totals.*,
           DENSE_RANK() OVER (ORDER BY ventas_brl DESC) AS ranking_ventas,
           ROUND(100.0 * ventas_brl / NULLIF(SUM(ventas_brl) OVER (), 0), 2) AS pct_ventas
    FROM category_totals
)
SELECT ranking_ventas, product_category_name, category_label,
       articulos, pedidos, productos, ventas_brl, fletes_brl,
       precio_medio_brl, pct_ventas
FROM ranked
ORDER BY ranking_ventas, category_label, product_category_name;

-- 3. Productos con mayor importe de articulos entregados (top 20).
-- Los identificadores anonimizados son los disponibles en Olist.
SELECT product_id, category_label,
       COUNT(*) AS articulos,
       COUNT(DISTINCT order_id) AS pedidos,
       COUNT(DISTINCT seller_id) AS vendedores,
       SUM(item_amount_brl) AS ventas_brl,
       ROUND(AVG(item_amount_brl), 2) AS precio_medio_brl
FROM tmp_olist_productos
GROUP BY product_id, category_label
ORDER BY ventas_brl DESC, product_id
LIMIT 20;

-- 4. Vendedores: ranking y concentracion de ventas.
-- Se desempata por seller_id para obtener un orden reproducible.
-- Un pedido con varios vendedores cuenta una vez para cada vendedor.
WITH seller_totals AS (
    SELECT seller_id, seller_state,
           COUNT(*) AS articulos,
           COUNT(DISTINCT order_id) AS pedidos,
           COUNT(DISTINCT product_id) AS productos,
           SUM(item_amount_brl) AS ventas_brl,
           SUM(freight_amount_brl) AS fletes_brl
    FROM tmp_olist_productos
    GROUP BY seller_id, seller_state
), ranked AS (
    SELECT seller_totals.*,
           ROW_NUMBER() OVER (ORDER BY ventas_brl DESC, seller_id) AS posicion,
           SUM(ventas_brl) OVER () AS total_brl,
           SUM(ventas_brl) OVER (ORDER BY ventas_brl DESC, seller_id
               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS acumulado_brl
    FROM seller_totals
)
SELECT posicion, seller_id, seller_state, articulos, pedidos, productos,
       ventas_brl, fletes_brl,
       ROUND(100.0 * ventas_brl / NULLIF(total_brl, 0), 2) AS pct_ventas,
       ROUND(100.0 * acumulado_brl / NULLIF(total_brl, 0), 2) AS pct_acumulado
FROM ranked
ORDER BY posicion
LIMIT 20;

-- 5. Distribucion geografica de la oferta (estado del vendedor).
-- No confundir ubicacion del vendedor con ubicacion del cliente.
SELECT seller_state, COUNT(DISTINCT seller_id) AS vendedores,
       COUNT(*) AS articulos, COUNT(DISTINCT order_id) AS pedidos,
       SUM(item_amount_brl) AS ventas_brl,
       SUM(freight_amount_brl) AS fletes_brl
FROM tmp_olist_productos
GROUP BY seller_state
ORDER BY ventas_brl DESC, seller_state;

-- 6. Impacto comercial de las categorias faltantes o sin traduccion.
-- Las tres clasificaciones son mutuamente excluyentes.
WITH classified AS (
    SELECT CASE WHEN dq_category_missing = 1 THEN 'Sin categoria'
                WHEN dq_category_untranslated = 1 THEN 'Sin traduccion'
                ELSE 'Con traduccion' END AS calidad_categoria,
           order_id, product_id, item_amount_brl
    FROM tmp_olist_productos
)
SELECT calidad_categoria, COUNT(*) AS articulos,
       COUNT(DISTINCT order_id) AS pedidos,
       COUNT(DISTINCT product_id) AS productos,
       SUM(item_amount_brl) AS ventas_brl
FROM classified
GROUP BY calidad_categoria
ORDER BY ventas_brl DESC;

-- 7. Controles: reconciliar contra las cifras verificadas en 04.
-- Una sola referencia a la tabla temporal por sentencia (evita error 1137).
-- Primero agrupar por clave compuesta para detectar duplicaciones.
WITH by_item AS (
    SELECT order_id, order_item_id, COUNT(*) AS row_count,
           SUM(item_amount_brl) AS ventas_brl,
           SUM(freight_amount_brl) AS fletes_brl,
           SUM(CASE WHEN category_label IS NULL OR TRIM(category_label) = ''
                    THEN 1 ELSE 0 END) AS without_label,
           SUM(CASE WHEN product_id IS NULL OR seller_id IS NULL
                    OR order_id IS NULL OR order_item_id IS NULL
                    THEN 1 ELSE 0 END) AS without_key,
           SUM(CASE WHEN item_amount_brl IS NULL OR item_amount_brl <= 0
                    OR freight_amount_brl IS NULL OR freight_amount_brl < 0
                    THEN 1 ELSE 0 END) AS invalid_amount,
           SUM(CASE WHEN dq_category_missing = 1 AND dq_category_untranslated = 1
                    THEN 1 ELSE 0 END) AS conflicting_flags
    FROM tmp_olist_productos
    GROUP BY order_id, order_item_id
), totals AS (
    SELECT SUM(row_count) AS articles_count,
           COUNT(*) AS unique_items,
           COUNT(DISTINCT order_id) AS orders_count,
           ROUND(SUM(ventas_brl), 2) AS ventas_brl,
           ROUND(SUM(fletes_brl), 2) AS fletes_brl,
           SUM(without_label) AS without_label,
           SUM(without_key) AS without_key,
           SUM(invalid_amount) AS invalid_amount,
           SUM(conflicting_flags) AS conflicting_flags
    FROM by_item
), control_catalog AS (
    SELECT 1 AS control_id, 'Articulos entregados' AS control_name, 110197.00 AS expected_value
    UNION ALL SELECT 2, 'Claves compuestas distintas', 110197.00
    UNION ALL SELECT 3, 'Pedidos entregados con articulos', 96478.00
    UNION ALL SELECT 4, 'Ventas articulos BRL', 13221498.11
    UNION ALL SELECT 5, 'Fletes entregados BRL', 2198275.64
    UNION ALL SELECT 6, 'Articulos sin etiqueta de categoria', 0.00
    UNION ALL SELECT 7, 'Articulos con identificador nulo', 0.00
    UNION ALL SELECT 8, 'Articulos con importe invalido', 0.00
    UNION ALL SELECT 9, 'Indicadores de categoria incompatibles', 0.00
), checks_data AS (
    SELECT c.control_id, c.control_name, c.expected_value,
           CASE c.control_id
               WHEN 1 THEN t.articles_count
               WHEN 2 THEN t.unique_items
               WHEN 3 THEN t.orders_count
               WHEN 4 THEN t.ventas_brl
               WHEN 5 THEN t.fletes_brl
               WHEN 6 THEN t.without_label
               WHEN 7 THEN t.without_key
               WHEN 8 THEN t.invalid_amount
               WHEN 9 THEN t.conflicting_flags
           END AS observed_value
    FROM totals AS t CROSS JOIN control_catalog AS c
)
SELECT control_name, expected_value, observed_value,
       CASE WHEN expected_value = observed_value THEN 'OK' ELSE 'ERROR' END AS result
FROM checks_data
ORDER BY control_id;

DROP TEMPORARY TABLE tmp_olist_productos;
