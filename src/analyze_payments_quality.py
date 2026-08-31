"""
Análisis de calidad de la tabla de pagos de Olist.

Objetivos:
- analizar métodos de pago;
- estudiar cantidad de cuotas;
- detectar pagos con valor cero o negativo;
- analizar pedidos con múltiples registros de pago;
- detectar posibles valores extremos.
"""

from pathlib import Path

import pandas as pd


# ============================================================
# CONFIGURACIÓN
# ============================================================

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DATA_PATH = PROJECT_ROOT / "data" / "raw"


def main():
    """Ejecuta el análisis de calidad de pagos."""

    payments = pd.read_csv(
        RAW_DATA_PATH / "olist_order_payments_dataset.csv"
    )

    # ========================================================
    # 1. INFORMACIÓN GENERAL
    # ========================================================

    print("=" * 90)
    print("INFORMACIÓN GENERAL DE PAGOS")
    print("=" * 90)
    print()

    print(f"Total de registros de pago: {len(payments):,}")
    print(f"Pedidos únicos: {payments['order_id'].nunique():,}")
    print()

    # ========================================================
    # 2. TIPOS DE PAGO
    # ========================================================

    print("=" * 90)
    print("DISTRIBUCIÓN POR TIPO DE PAGO")
    print("=" * 90)
    print()

    print(
        payments["payment_type"]
        .value_counts()
    )
    print()

    # ========================================================
    # 3. CUOTAS
    # ========================================================

    print("=" * 90)
    print("DISTRIBUCIÓN DE CUOTAS")
    print("=" * 90)
    print()

    print(
        payments["payment_installments"]
        .value_counts()
        .sort_index()
    )
    print()

    # ========================================================
    # 4. VALORES DE PAGO
    # ========================================================

    print("=" * 90)
    print("ESTADÍSTICAS DE PAYMENT_VALUE")
    print("=" * 90)
    print()

    print(payments["payment_value"].describe())
    print()

    zero_or_negative = payments[
        payments["payment_value"] <= 0
    ]

    print(
        "Pagos con valor <= 0:",
        f"{len(zero_or_negative):,}"
    )
    print()

    # ========================================================
    # 5. PAGOS MÚLTIPLES POR PEDIDO
    # ========================================================

    payments_per_order = (
        payments["order_id"]
        .value_counts()
    )

    multiple_payments = payments_per_order[
        payments_per_order > 1
    ]

    print("=" * 90)
    print("PEDIDOS CON MÚLTIPLES PAGOS")
    print("=" * 90)
    print()

    print(
        "Cantidad de pedidos con más de un pago:",
        f"{len(multiple_payments):,}"
    )

    if not multiple_payments.empty:
        print(
            "Máximo de registros de pago para un pedido:",
            f"{multiple_payments.max():,}"
        )

    print()

    # ========================================================
    # 6. VALORES EXTREMOS
    # ========================================================

    print("=" * 90)
    print("MAYORES VALORES DE PAGO")
    print("=" * 90)
    print()

    print(
        payments[
            [
                "order_id",
                "payment_type",
                "payment_installments",
                "payment_value",
            ]
        ]
        .sort_values(
            "payment_value",
            ascending=False,
        )
        .head(10)
        .to_string(index=False)
    )


if __name__ == "__main__":
    main()