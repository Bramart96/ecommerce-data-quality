"""Carga transaccional de quality_v1 en MySQL, sin alterar los CSV ni otros esquemas."""
import argparse
import csv
import json
import math
from datetime import datetime
from decimal import Decimal
from getpass import getpass
from pathlib import Path

import mysql.connector

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "data" / "processed" / "quality_v1"
DATABASE = "olist_analytics"
BATCH_SIZE = 500
TABLES = {'customers': {'table': 'customers',
               'filename': 'olist_customers_dataset.csv',
               'columns': {'customer_id': {'type': 'str', 'nullable': False, 'scale': None},
                           'customer_unique_id': {'type': 'str', 'nullable': False, 'scale': None},
                           'customer_zip_code_prefix': {'type': 'str', 'nullable': False, 'scale': None},
                           'customer_city': {'type': 'str', 'nullable': False, 'scale': None},
                           'customer_state': {'type': 'str', 'nullable': False, 'scale': None},
                           'dq_zip_invalid': {'type': 'bool', 'nullable': False, 'scale': None},
                           'dq_zip_missing': {'type': 'bool', 'nullable': False, 'scale': None}}},
 'sellers': {'table': 'sellers',
             'filename': 'olist_sellers_dataset.csv',
             'columns': {'seller_id': {'type': 'str', 'nullable': False, 'scale': None},
                         'seller_zip_code_prefix': {'type': 'str', 'nullable': False, 'scale': None},
                         'seller_city': {'type': 'str', 'nullable': False, 'scale': None},
                         'seller_state': {'type': 'str', 'nullable': False, 'scale': None},
                         'dq_zip_invalid': {'type': 'bool', 'nullable': False, 'scale': None},
                         'dq_zip_missing': {'type': 'bool', 'nullable': False, 'scale': None}}},
 'products': {'table': 'products',
              'filename': 'olist_products_dataset.csv',
              'columns': {'product_id': {'type': 'str', 'nullable': False, 'scale': None},
                          'product_category_name': {'type': 'str', 'nullable': True, 'scale': None},
                          'product_name_lenght': {'type': 'int', 'nullable': True, 'scale': None},
                          'product_description_lenght': {'type': 'int', 'nullable': True, 'scale': None},
                          'product_photos_qty': {'type': 'int', 'nullable': True, 'scale': None},
                          'product_weight_g': {'type': 'decimal', 'nullable': True, 'scale': 6},
                          'product_length_cm': {'type': 'decimal', 'nullable': True, 'scale': 6},
                          'product_height_cm': {'type': 'decimal', 'nullable': True, 'scale': 6},
                          'product_width_cm': {'type': 'decimal', 'nullable': True, 'scale': 6},
                          'dq_category_missing': {'type': 'bool', 'nullable': False, 'scale': None},
                          'dq_category_untranslated': {'type': 'bool', 'nullable': False, 'scale': None},
                          'category_for_analysis': {'type': 'str', 'nullable': False, 'scale': None},
                          'dq_physical_data_missing': {'type': 'bool', 'nullable': False, 'scale': None}}},
 'orders': {'table': 'orders',
            'filename': 'olist_orders_dataset.csv',
            'columns': {'order_id': {'type': 'str', 'nullable': False, 'scale': None},
                        'customer_id': {'type': 'str', 'nullable': False, 'scale': None},
                        'order_status': {'type': 'str', 'nullable': False, 'scale': None},
                        'order_purchase_timestamp': {'type': 'datetime', 'nullable': False, 'scale': None},
                        'order_approved_at': {'type': 'datetime', 'nullable': True, 'scale': None},
                        'order_delivered_carrier_date': {'type': 'datetime', 'nullable': True, 'scale': None},
                        'order_delivered_customer_date': {'type': 'datetime',
                                                          'nullable': True,
                                                          'scale': None},
                        'order_estimated_delivery_date': {'type': 'datetime',
                                                          'nullable': False,
                                                          'scale': None},
                        'dq_invalid_order_purchase_timestamp': {'type': 'bool',
                                                                'nullable': False,
                                                                'scale': None},
                        'dq_invalid_order_approved_at': {'type': 'bool', 'nullable': False, 'scale': None},
                        'dq_invalid_order_delivered_carrier_date': {'type': 'bool',
                                                                    'nullable': False,
                                                                    'scale': None},
                        'dq_invalid_order_delivered_customer_date': {'type': 'bool',
                                                                     'nullable': False,
                                                                     'scale': None},
                        'dq_invalid_order_estimated_delivery_date': {'type': 'bool',
                                                                     'nullable': False,
                                                                     'scale': None},
                        'dq_approval_before_purchase': {'type': 'bool', 'nullable': False, 'scale': None},
                        'dq_dispatch_before_purchase': {'type': 'bool', 'nullable': False, 'scale': None},
                        'dq_dispatch_before_approval': {'type': 'bool', 'nullable': False, 'scale': None},
                        'dq_delivery_before_purchase': {'type': 'bool', 'nullable': False, 'scale': None},
                        'dq_delivery_before_dispatch': {'type': 'bool', 'nullable': False, 'scale': None},
                        'dq_any_chronology_anomaly': {'type': 'bool', 'nullable': False, 'scale': None},
                        'dq_without_items': {'type': 'bool', 'nullable': False, 'scale': None},
                        'dq_without_payments': {'type': 'bool', 'nullable': False, 'scale': None},
                        'dq_without_reviews': {'type': 'bool', 'nullable': False, 'scale': None},
                        'dq_delivered_missing_order_approved_at': {'type': 'bool',
                                                                   'nullable': False,
                                                                   'scale': None},
                        'dq_delivered_missing_order_delivered_carrier_date': {'type': 'bool',
                                                                              'nullable': False,
                                                                              'scale': None},
                        'dq_delivered_missing_order_delivered_customer_date': {'type': 'bool',
                                                                               'nullable': False,
                                                                               'scale': None}}},
 'items': {'table': 'order_items',
           'filename': 'olist_order_items_dataset.csv',
           'columns': {'order_id': {'type': 'str', 'nullable': False, 'scale': None},
                       'order_item_id': {'type': 'int', 'nullable': False, 'scale': None},
                       'product_id': {'type': 'str', 'nullable': False, 'scale': None},
                       'seller_id': {'type': 'str', 'nullable': False, 'scale': None},
                       'shipping_limit_date': {'type': 'datetime', 'nullable': False, 'scale': None},
                       'price': {'type': 'decimal', 'nullable': False, 'scale': 2},
                       'freight_value': {'type': 'decimal', 'nullable': False, 'scale': 2},
                       'dq_nonpositive_price': {'type': 'bool', 'nullable': False, 'scale': None},
                       'dq_negative_freight': {'type': 'bool', 'nullable': False, 'scale': None}}},
 'payments': {'table': 'order_payments',
              'filename': 'olist_order_payments_dataset.csv',
              'columns': {'order_id': {'type': 'str', 'nullable': False, 'scale': None},
                          'payment_sequential': {'type': 'int', 'nullable': False, 'scale': None},
                          'payment_type': {'type': 'str', 'nullable': False, 'scale': None},
                          'payment_installments': {'type': 'int', 'nullable': False, 'scale': None},
                          'payment_value': {'type': 'decimal', 'nullable': False, 'scale': 2},
                          'dq_nonpositive_payment': {'type': 'bool', 'nullable': False, 'scale': None},
                          'dq_nonpositive_installments': {'type': 'bool', 'nullable': False, 'scale': None}}},
 'reviews': {'table': 'order_reviews',
             'filename': 'olist_order_reviews_dataset.csv',
             'columns': {'review_id': {'type': 'str', 'nullable': False, 'scale': None},
                         'order_id': {'type': 'str', 'nullable': False, 'scale': None},
                         'review_score': {'type': 'int', 'nullable': False, 'scale': None},
                         'review_comment_title': {'type': 'str', 'nullable': True, 'scale': None},
                         'review_comment_message': {'type': 'str', 'nullable': True, 'scale': None},
                         'review_creation_date': {'type': 'datetime', 'nullable': False, 'scale': None},
                         'review_answer_timestamp': {'type': 'datetime', 'nullable': False, 'scale': None},
                         'dq_comment_missing': {'type': 'bool', 'nullable': False, 'scale': None}}},
 'geolocation': {'table': 'geolocation',
                 'filename': 'olist_geolocation_dataset.csv',
                 'columns': {'geolocation_zip_code_prefix': {'type': 'str', 'nullable': False, 'scale': None},
                             'geolocation_lat': {'type': 'float', 'nullable': False, 'scale': None},
                             'geolocation_lng': {'type': 'float', 'nullable': False, 'scale': None},
                             'geolocation_city': {'type': 'str', 'nullable': False, 'scale': None},
                             'geolocation_state': {'type': 'str', 'nullable': False, 'scale': None},
                             'dq_zip_invalid': {'type': 'bool', 'nullable': False, 'scale': None},
                             'dq_zip_missing': {'type': 'bool', 'nullable': False, 'scale': None}}},
 'translations': {'table': 'category_translations',
                  'filename': 'product_category_name_translation.csv',
                  'columns': {'product_category_name': {'type': 'str', 'nullable': False, 'scale': None},
                              'product_category_name_english': {'type': 'str',
                                                                'nullable': False,
                                                                'scale': None}}}}

def convert(value, spec):
    if value == "":
        if spec["nullable"]:
            return None
        raise ValueError("Campo obligatorio vacio")
    kind = spec["type"]
    if kind == "bool":
        if value not in ("True", "False"):
            raise ValueError("Indicador no booleano")
        return int(value == "True")
    if kind in ("int", "decimal"):
        number = Decimal(value)
        if not number.is_finite():
            raise ValueError("Numero no finito")
        if kind == "int":
            if number != number.to_integral_value():
                raise ValueError("Entero no exacto")
            return int(number)
        if number != number.quantize(Decimal(1).scaleb(-spec["scale"])):
            raise ValueError("Precision decimal superior a la permitida")
        return number
    if kind == "float":
        number = float(value)
        if not math.isfinite(number):
            raise ValueError("Coordenada no finita")
        return number
    if kind == "datetime":
        return datetime.strptime(value, "%Y-%m-%d %H:%M:%S")
    return value


def load_table(cursor, name, config, audit):
    table = config["table"]
    specs = config["columns"]
    columns = list(specs)
    path = SOURCE / config["filename"]
    quoted = ", ".join(f"`{col}`" for col in columns)
    placeholders = ", ".join(["%s"] * len(columns))
    query = f"INSERT INTO `{table}` ({quoted}) VALUES ({placeholders})"
    flags = {col: 0 for col in columns if col.startswith("dq_")}
    totals = {col: Decimal(0) for col in columns if col in ("price", "freight_value", "payment_value")}
    batch = []
    count = 0
    with path.open(encoding="utf-8", newline="") as stream:
        reader = csv.DictReader(stream)
        if reader.fieldnames is None or len(reader.fieldnames) != len(columns) or set(reader.fieldnames) != set(columns):
            raise ValueError(f"Encabezado inesperado: {path.name}")
        for row in reader:
            try:
                if None in row or any(row[col] is None for col in columns):
                    raise ValueError("Cantidad de campos incorrecta")
                values = tuple(convert(row[col], specs[col]) for col in columns)
            except Exception as error:
                raise ValueError(f"{path.name}: registro {count + 1}: {error}") from error
            for col in flags:
                flags[col] += values[columns.index(col)]
            for col in totals:
                totals[col] += values[columns.index(col)]
            batch.append(values)
            count += 1
            if len(batch) >= BATCH_SIZE:
                cursor.executemany(query, batch)
                batch.clear()
        if batch:
            cursor.executemany(query, batch)
    if count != audit["output_rows"] or flags != audit["flags"]:
        raise ValueError(f"CSV no coincide con audit_summary.json: {name}")
    metrics = [f"COALESCE(SUM(`{col}`), 0)" for col in (*flags, *totals)]
    cursor.execute(f"SELECT COUNT(*){', ' + ', '.join(metrics) if metrics else ''} FROM `{table}`")
    actual = cursor.fetchone()
    expected = (count, *flags.values(), *totals.values())
    if tuple(actual) != expected:
        raise ValueError(f"Reconciliacion SQL incorrecta: {name}")
    print(f"OK {table}: {count:,} filas", flush=True)
    for col, total in totals.items():
        print(f"  {col}: {total:.2f} BRL", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=3306)
    parser.add_argument("--user", default="root")
    args = parser.parse_args()
    audit = json.loads((SOURCE / "audit_summary.json").read_text(encoding="utf-8"))["tables"]
    for config in TABLES.values():
        if not (SOURCE / config["filename"]).is_file():
            raise FileNotFoundError(config["filename"])
    connection = mysql.connector.connect(
        host=args.host, port=args.port, user=args.user,
        password=getpass("Contrasena de MySQL: "), database=DATABASE,
        charset="utf8mb4", autocommit=False, raise_on_warnings=True,
    )
    cursor = connection.cursor(buffered=True)
    try:
        cursor.execute(
            "SET SESSION sql_mode = "
            "'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION,"
            "NO_ZERO_DATE,NO_ZERO_IN_DATE,"
            "ERROR_FOR_DIVISION_BY_ZERO,ONLY_FULL_GROUP_BY'"
)
        cursor.execute("SET SESSION foreign_key_checks = 1")
        # Comprobar esquema completo, motor transaccional y tablas vacias.
        for config in TABLES.values():
            table = config["table"]
            cursor.execute("SELECT ENGINE FROM information_schema.TABLES WHERE TABLE_SCHEMA = %s AND TABLE_NAME = %s", (DATABASE, table))
            row = cursor.fetchone()
            if not row or row[0] != "InnoDB":
                raise ValueError(f"Tabla inexistente o no transaccional: {table}")
            cursor.execute(f"SHOW COLUMNS FROM `{table}`")
            actual = {row[0] for row in cursor.fetchall()}
            expected = set(config["columns"]) | ({"geolocation_id"} if table == "geolocation" else set())
            if actual != expected:
                raise ValueError(f"Columnas inesperadas: {table}")
            cursor.execute(f"SELECT 1 FROM `{table}` LIMIT 1")
            if cursor.fetchone():
                raise ValueError(f"Tabla no vacia: {table}. No se sobrescribiran datos.")
        connection.rollback()
        connection.start_transaction()
        for name, config in TABLES.items():
            load_table(cursor, name, config, audit[name])
        connection.commit()
        print("CARGA MYSQL COMPLETA: CORRECTA")
    except Exception:
        connection.rollback()
        print("Carga cancelada. Se revirtieron las inserciones de esta ejecucion.")
        raise
    finally:
        cursor.close()
        connection.close()


if __name__ == "__main__":
    main()
