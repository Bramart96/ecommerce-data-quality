"""
Análisis de calidad de la tabla de clientes de Olist.

Objetivos:
- comprender la diferencia entre customer_id y customer_unique_id;
- detectar clientes que realizaron más de una compra;
- analizar la distribución geográfica;
- comprobar consistencia básica de ciudad, estado y código postal.
"""

from pathlib import Path

import pandas as pd


# ============================================================
# CONFIGURACIÓN
# ============================================================

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DATA_PATH = PROJECT_ROOT / "data" / "raw"


def main():
    """Ejecuta el análisis de calidad de clientes."""

    customers = pd.read_csv(
        RAW_DATA_PATH / "olist_customers_dataset.csv"
    )

    # ========================================================
    # 1. INFORMACIÓN GENERAL
    # ========================================================

    print("=" * 90)
    print("INFORMACIÓN GENERAL DE CLIENTES")
    print("=" * 90)
    print()

    print(f"Total de registros: {len(customers):,}")
    print(
        "customer_id únicos:",
        f"{customers['customer_id'].nunique():,}"
    )
    print(
        "customer_unique_id únicos:",
        f"{customers['customer_unique_id'].nunique():,}"
    )
    print()

    # ========================================================
    # 2. CLIENTES CON MÚLTIPLES REGISTROS
    # ========================================================

    customer_frequency = (
        customers["customer_unique_id"]
        .value_counts()
    )

    repeat_customers = customer_frequency[
        customer_frequency > 1
    ]

    print("=" * 90)
    print("CLIENTES CON MÁS DE UN REGISTRO")
    print("=" * 90)
    print()

    print(
        "Clientes únicos con más de un registro:",
        f"{len(repeat_customers):,}"
    )

    if not repeat_customers.empty:
        print(
            "Máximo de registros para un mismo cliente:",
            f"{repeat_customers.max():,}"
        )

    print()

    # ========================================================
    # 3. DISTRIBUCIÓN POR ESTADO
    # ========================================================

    print("=" * 90)
    print("DISTRIBUCIÓN DE CLIENTES POR ESTADO")
    print("=" * 90)
    print()

    print(
        customers["customer_state"]
        .value_counts()
    )
    print()

    # ========================================================
    # 4. CONSISTENCIA GEOGRÁFICA POR CLIENTE ÚNICO
    # ========================================================

    geo_consistency = (
        customers
        .groupby("customer_unique_id")
        .agg(
            zip_codes=("customer_zip_code_prefix", "nunique"),
            cities=("customer_city", "nunique"),
            states=("customer_state", "nunique"),
        )
    )

    print("=" * 90)
    print("CONSISTENCIA GEOGRÁFICA POR CUSTOMER_UNIQUE_ID")
    print("=" * 90)
    print()

    print(
        "Clientes asociados a más de un ZIP:",
        f"{(geo_consistency['zip_codes'] > 1).sum():,}"
    )

    print(
        "Clientes asociados a más de una ciudad:",
        f"{(geo_consistency['cities'] > 1).sum():,}"
    )

    print(
        "Clientes asociados a más de un estado:",
        f"{(geo_consistency['states'] > 1).sum():,}"
    )
    print()

    # ========================================================
    # 5. TOP DE CLIENTES CON MÁS REGISTROS
    # ========================================================

    print("=" * 90)
    print("CLIENTES CON MAYOR CANTIDAD DE REGISTROS")
    print("=" * 90)
    print()

    print(
        customer_frequency
        .head(10)
    )


if __name__ == "__main__":
    main()