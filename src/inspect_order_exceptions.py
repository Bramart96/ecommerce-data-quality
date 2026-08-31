"""
Inspección de casos excepcionales en la tabla de pedidos de Olist.

Objetivo:
- analizar pedidos entregados con fechas faltantes;
- estudiar pedidos cancelados que avanzaron en el proceso logístico;
- evitar tomar decisiones de limpieza sin contexto.
"""

from pathlib import Path

import pandas as pd


PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DATA_PATH = PROJECT_ROOT / "data" / "raw"


def main():

    orders = pd.read_csv(
        RAW_DATA_PATH / "olist_orders_dataset.csv"
    )

    # ---------------------------------------------------------
    # PEDIDOS ENTREGADOS CON DATOS FALTANTES
    # ---------------------------------------------------------

    delivered = orders[
        orders["order_status"] == "delivered"
    ]

    print("=" * 100)
    print("PEDIDOS DELIVERED CON FECHAS FALTANTES")
    print("=" * 100)

    columns_to_check = [
        "order_approved_at",
        "order_delivered_carrier_date",
        "order_delivered_customer_date",
    ]

    for column in columns_to_check:

        exceptions = delivered[
            delivered[column].isna()
        ]

        print()
        print(f"{column}: {len(exceptions)} casos")

        if not exceptions.empty:
            print(
                exceptions[
                    [
                        "order_id",
                        "order_purchase_timestamp",
                        "order_approved_at",
                        "order_delivered_carrier_date",
                        "order_delivered_customer_date",
                        "order_estimated_delivery_date",
                    ]
                ].to_string(index=False)
            )

    # ---------------------------------------------------------
    # PEDIDOS CANCELADOS QUE FUERON DESPACHADOS
    # ---------------------------------------------------------

    canceled = orders[
        orders["order_status"] == "canceled"
    ]

    canceled_shipped = canceled[
        canceled["order_delivered_carrier_date"].notna()
    ]

    print()
    print("=" * 100)
    print("PEDIDOS CANCELADOS CON FECHA DE DESPACHO")
    print("=" * 100)
    print(f"Cantidad: {len(canceled_shipped)}")

    # ---------------------------------------------------------
    # PEDIDOS CANCELADOS QUE FIGURAN COMO ENTREGADOS
    # ---------------------------------------------------------

    canceled_delivered = canceled[
        canceled["order_delivered_customer_date"].notna()
    ]

    print()
    print("=" * 100)
    print("PEDIDOS CANCELADOS CON FECHA DE ENTREGA AL CLIENTE")
    print("=" * 100)
    print(f"Cantidad: {len(canceled_delivered)}")

    if not canceled_delivered.empty:
        print(
            canceled_delivered[
                [
                    "order_id",
                    "order_purchase_timestamp",
                    "order_approved_at",
                    "order_delivered_carrier_date",
                    "order_delivered_customer_date",
                    "order_estimated_delivery_date",
                ]
            ].to_string(index=False)
        )


if __name__ == "__main__":
    main()