"""
Validación temporal de los pedidos del dataset Olist.

Objetivos:
- convertir las columnas de fecha desde texto a datetime;
- verificar la secuencia cronológica del proceso de compra y entrega;
- detectar posibles inconsistencias temporales;
- identificar el período real cubierto por el dataset.
"""

from pathlib import Path

import pandas as pd


# ============================================================
# CONFIGURACIÓN DE RUTAS
# ============================================================

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DATA_PATH = PROJECT_ROOT / "data" / "raw"


# Columnas que contienen fechas
DATE_COLUMNS = [
    "order_purchase_timestamp",
    "order_approved_at",
    "order_delivered_carrier_date",
    "order_delivered_customer_date",
    "order_estimated_delivery_date",
]


def main():
    """Ejecuta la validación temporal de la tabla de pedidos."""

    # ========================================================
    # 1. CARGA DEL DATASET
    # ========================================================

    orders = pd.read_csv(
        RAW_DATA_PATH / "olist_orders_dataset.csv"
    )

    # ========================================================
    # 2. CONVERSIÓN DE FECHAS
    # ========================================================

    for column in DATE_COLUMNS:
        orders[column] = pd.to_datetime(
            orders[column],
            errors="coerce",
        )

    # ========================================================
    # 3. VERIFICACIÓN DE TIPOS
    # ========================================================

    print("=" * 90)
    print("TIPOS DE DATOS DESPUÉS DE LA CONVERSIÓN")
    print("=" * 90)
    print()

    print(orders[DATE_COLUMNS].dtypes)
    print()

    # ========================================================
    # 4. VALIDACIÓN TEMPORAL
    # ========================================================

    validations = {
        "Aprobación anterior a la compra":
            orders["order_approved_at"]
            < orders["order_purchase_timestamp"],

        "Despacho anterior a la compra":
            orders["order_delivered_carrier_date"]
            < orders["order_purchase_timestamp"],

        "Despacho anterior a la aprobación":
            orders["order_delivered_carrier_date"]
            < orders["order_approved_at"],

        "Entrega anterior a la compra":
            orders["order_delivered_customer_date"]
            < orders["order_purchase_timestamp"],

        "Entrega anterior al despacho":
            orders["order_delivered_customer_date"]
            < orders["order_delivered_carrier_date"],
    }

    print("=" * 90)
    print("INCONSISTENCIAS TEMPORALES")
    print("=" * 90)
    print()

    for description, condition in validations.items():
        count = condition.fillna(False).sum()
        print(f"{description}: {count:,}")

    # ========================================================
    # 5. PERÍODO DEL DATASET
    # ========================================================

    print()
    print("=" * 90)
    print("PERÍODO DE COMPRAS")
    print("=" * 90)
    print()

    first_purchase = orders["order_purchase_timestamp"].min()
    last_purchase = orders["order_purchase_timestamp"].max()

    print(f"Primera compra: {first_purchase}")
    print(f"Última compra:  {last_purchase}")


if __name__ == "__main__":
    main()