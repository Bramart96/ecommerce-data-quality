"""
Análisis de calidad de la tabla de pedidos.

Objetivo:
- estudiar la relación entre el estado del pedido
  y los valores nulos presentes en las fechas;
- evitar eliminar datos válidos por interpretar
  los nulos fuera de contexto.
"""

from pathlib import Path

import pandas as pd


PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DATA_PATH = PROJECT_ROOT / "data" / "raw"


def main():
    orders = pd.read_csv(
        RAW_DATA_PATH / "olist_orders_dataset.csv"
    )

    date_columns = [
        "order_approved_at",
        "order_delivered_carrier_date",
        "order_delivered_customer_date",
    ]

    print("=" * 90)
    print("DISTRIBUCIÓN DE ESTADOS DE PEDIDO")
    print("=" * 90)
    print()

    print(orders["order_status"].value_counts())
    print()

    print("=" * 90)
    print("NULOS POR ESTADO DEL PEDIDO")
    print("=" * 90)
    print()

    for column in date_columns:
        print(f"CAMPO: {column}")

        null_by_status = (
            orders.loc[orders[column].isna(), "order_status"]
            .value_counts()
        )

        print(null_by_status)
        print()

    print("=" * 90)
    print("PORCENTAJE DE NULOS POR ESTADO")
    print("=" * 90)
    print()

    for column in date_columns:
        analysis = (
            orders
            .assign(is_null=orders[column].isna())
            .groupby("order_status")["is_null"]
            .agg(["sum", "count"])
        )

        analysis["percentage"] = (
            analysis["sum"] / analysis["count"] * 100
        ).round(2)

        print(f"CAMPO: {column}")
        print(analysis)
        print()


if __name__ == "__main__":
    main()