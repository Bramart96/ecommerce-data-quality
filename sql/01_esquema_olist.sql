-- Olist: modelo relacional de quality_v1. MySQL 8.0.
-- No elimina ni modifica bases existentes. Ejecutar en un esquema nuevo.
CREATE DATABASE IF NOT EXISTS olist_analytics
  CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_bin;
USE olist_analytics;

CREATE TABLE IF NOT EXISTS `customers` (
  `customer_id` VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `customer_unique_id` VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `customer_zip_code_prefix` VARCHAR(32) NOT NULL,
  `customer_city` VARCHAR(255) NOT NULL,
  `customer_state` CHAR(2) NOT NULL,
  `dq_zip_invalid` TINYINT UNSIGNED NOT NULL CHECK (`dq_zip_invalid` IN (0, 1)),
  `dq_zip_missing` TINYINT UNSIGNED NOT NULL CHECK (`dq_zip_missing` IN (0, 1)),
  PRIMARY KEY (customer_id),
  KEY idx_customers_unique (customer_unique_id),
  KEY idx_customers_zip (customer_zip_code_prefix)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_bin;

CREATE TABLE IF NOT EXISTS `sellers` (
  `seller_id` VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `seller_zip_code_prefix` VARCHAR(32) NOT NULL,
  `seller_city` VARCHAR(255) NOT NULL,
  `seller_state` CHAR(2) NOT NULL,
  `dq_zip_invalid` TINYINT UNSIGNED NOT NULL CHECK (`dq_zip_invalid` IN (0, 1)),
  `dq_zip_missing` TINYINT UNSIGNED NOT NULL CHECK (`dq_zip_missing` IN (0, 1)),
  PRIMARY KEY (seller_id),
  KEY idx_sellers_zip (seller_zip_code_prefix)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_bin;

CREATE TABLE IF NOT EXISTS `products` (
  `product_id` VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `product_category_name` VARCHAR(255) NULL,
  `product_name_lenght` INT NULL,
  `product_description_lenght` INT NULL,
  `product_photos_qty` INT NULL,
  `product_weight_g` DECIMAL(18,6) NULL,
  `product_length_cm` DECIMAL(18,6) NULL,
  `product_height_cm` DECIMAL(18,6) NULL,
  `product_width_cm` DECIMAL(18,6) NULL,
  `dq_category_missing` TINYINT UNSIGNED NOT NULL CHECK (`dq_category_missing` IN (0, 1)),
  `dq_category_untranslated` TINYINT UNSIGNED NOT NULL CHECK (`dq_category_untranslated` IN (0, 1)),
  `category_for_analysis` VARCHAR(255) NOT NULL,
  `dq_physical_data_missing` TINYINT UNSIGNED NOT NULL CHECK (`dq_physical_data_missing` IN (0, 1)),
  PRIMARY KEY (product_id),
  KEY idx_products_category (product_category_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_bin;

CREATE TABLE IF NOT EXISTS `orders` (
  `order_id` VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `customer_id` VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `order_status` VARCHAR(32) NOT NULL,
  `order_purchase_timestamp` DATETIME NOT NULL,
  `order_approved_at` DATETIME NULL,
  `order_delivered_carrier_date` DATETIME NULL,
  `order_delivered_customer_date` DATETIME NULL,
  `order_estimated_delivery_date` DATETIME NOT NULL,
  `dq_invalid_order_purchase_timestamp` TINYINT UNSIGNED NOT NULL CHECK (`dq_invalid_order_purchase_timestamp` IN (0, 1)),
  `dq_invalid_order_approved_at` TINYINT UNSIGNED NOT NULL CHECK (`dq_invalid_order_approved_at` IN (0, 1)),
  `dq_invalid_order_delivered_carrier_date` TINYINT UNSIGNED NOT NULL CHECK (`dq_invalid_order_delivered_carrier_date` IN (0, 1)),
  `dq_invalid_order_delivered_customer_date` TINYINT UNSIGNED NOT NULL CHECK (`dq_invalid_order_delivered_customer_date` IN (0, 1)),
  `dq_invalid_order_estimated_delivery_date` TINYINT UNSIGNED NOT NULL CHECK (`dq_invalid_order_estimated_delivery_date` IN (0, 1)),
  `dq_approval_before_purchase` TINYINT UNSIGNED NOT NULL CHECK (`dq_approval_before_purchase` IN (0, 1)),
  `dq_dispatch_before_purchase` TINYINT UNSIGNED NOT NULL CHECK (`dq_dispatch_before_purchase` IN (0, 1)),
  `dq_dispatch_before_approval` TINYINT UNSIGNED NOT NULL CHECK (`dq_dispatch_before_approval` IN (0, 1)),
  `dq_delivery_before_purchase` TINYINT UNSIGNED NOT NULL CHECK (`dq_delivery_before_purchase` IN (0, 1)),
  `dq_delivery_before_dispatch` TINYINT UNSIGNED NOT NULL CHECK (`dq_delivery_before_dispatch` IN (0, 1)),
  `dq_any_chronology_anomaly` TINYINT UNSIGNED NOT NULL CHECK (`dq_any_chronology_anomaly` IN (0, 1)),
  `dq_without_items` TINYINT UNSIGNED NOT NULL CHECK (`dq_without_items` IN (0, 1)),
  `dq_without_payments` TINYINT UNSIGNED NOT NULL CHECK (`dq_without_payments` IN (0, 1)),
  `dq_without_reviews` TINYINT UNSIGNED NOT NULL CHECK (`dq_without_reviews` IN (0, 1)),
  `dq_delivered_missing_order_approved_at` TINYINT UNSIGNED NOT NULL CHECK (`dq_delivered_missing_order_approved_at` IN (0, 1)),
  `dq_delivered_missing_order_delivered_carrier_date` TINYINT UNSIGNED NOT NULL CHECK (`dq_delivered_missing_order_delivered_carrier_date` IN (0, 1)),
  `dq_delivered_missing_order_delivered_customer_date` TINYINT UNSIGNED NOT NULL CHECK (`dq_delivered_missing_order_delivered_customer_date` IN (0, 1)),
  PRIMARY KEY (order_id),
  KEY idx_orders_customer (customer_id),
  KEY idx_orders_purchase (order_purchase_timestamp),
  KEY idx_orders_status (order_status),
  CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_bin;

CREATE TABLE IF NOT EXISTS `order_items` (
  `order_id` VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `order_item_id` INT NOT NULL,
  `product_id` VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `seller_id` VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `shipping_limit_date` DATETIME NOT NULL,
  `price` DECIMAL(15,2) NOT NULL,
  `freight_value` DECIMAL(15,2) NOT NULL,
  `dq_nonpositive_price` TINYINT UNSIGNED NOT NULL CHECK (`dq_nonpositive_price` IN (0, 1)),
  `dq_negative_freight` TINYINT UNSIGNED NOT NULL CHECK (`dq_negative_freight` IN (0, 1)),
  PRIMARY KEY (order_id, order_item_id),
  KEY idx_items_product (product_id),
  KEY idx_items_seller (seller_id),
  CONSTRAINT fk_items_order FOREIGN KEY (order_id) REFERENCES orders(order_id),
  CONSTRAINT fk_items_product FOREIGN KEY (product_id) REFERENCES products(product_id),
  CONSTRAINT fk_items_seller FOREIGN KEY (seller_id) REFERENCES sellers(seller_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_bin;

CREATE TABLE IF NOT EXISTS `order_payments` (
  `order_id` VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `payment_sequential` INT NOT NULL,
  `payment_type` VARCHAR(32) NOT NULL,
  `payment_installments` INT NOT NULL,
  `payment_value` DECIMAL(15,2) NOT NULL,
  `dq_nonpositive_payment` TINYINT UNSIGNED NOT NULL CHECK (`dq_nonpositive_payment` IN (0, 1)),
  `dq_nonpositive_installments` TINYINT UNSIGNED NOT NULL CHECK (`dq_nonpositive_installments` IN (0, 1)),
  PRIMARY KEY (order_id, payment_sequential),
  CONSTRAINT fk_payments_order FOREIGN KEY (order_id) REFERENCES orders(order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_bin;

CREATE TABLE IF NOT EXISTS `order_reviews` (
  `review_id` VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `order_id` VARCHAR(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `review_score` INT NOT NULL,
  `review_comment_title` TEXT NULL,
  `review_comment_message` LONGTEXT NULL,
  `review_creation_date` DATETIME NOT NULL,
  `review_answer_timestamp` DATETIME NOT NULL,
  `dq_comment_missing` TINYINT UNSIGNED NOT NULL CHECK (`dq_comment_missing` IN (0, 1)),
  PRIMARY KEY (review_id, order_id),
  KEY idx_reviews_order (order_id),
  CONSTRAINT fk_reviews_order FOREIGN KEY (order_id) REFERENCES orders(order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_bin;

CREATE TABLE IF NOT EXISTS `geolocation` (
  geolocation_id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `geolocation_zip_code_prefix` VARCHAR(32) NOT NULL,
  `geolocation_lat` DOUBLE NOT NULL,
  `geolocation_lng` DOUBLE NOT NULL,
  `geolocation_city` VARCHAR(255) NOT NULL,
  `geolocation_state` CHAR(2) NOT NULL,
  `dq_zip_invalid` TINYINT UNSIGNED NOT NULL CHECK (`dq_zip_invalid` IN (0, 1)),
  `dq_zip_missing` TINYINT UNSIGNED NOT NULL CHECK (`dq_zip_missing` IN (0, 1)),
  PRIMARY KEY (geolocation_id),
  KEY idx_geo_zip (geolocation_zip_code_prefix)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_bin;

CREATE TABLE IF NOT EXISTS `category_translations` (
  `product_category_name` VARCHAR(255) NOT NULL,
  `product_category_name_english` VARCHAR(255) NOT NULL,
  PRIMARY KEY (product_category_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_bin;

