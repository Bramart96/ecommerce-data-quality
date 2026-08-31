"""
Análisis detallado de anomalías temporales en los pedidos de Olist.

Objetivos:
- cuantificar la magnitud de las inconsistencias temporales detectadas;
- distinguir pequeñas diferencias de registro de anomalías importantes;
- estudiar los casos extremos antes de tomar decisiones de limpieza.
"""

from pathlib import Path

import pandas as pd


# ============================================================
# CONFIGURACIÓN
# ============================================================

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DATA_PATH = PROJECT_ROOT / "data" / "raw"

DATE_COLUMNS = [
    "order_purchase_timestamp",
    "order_approved_at",
    "order_delivered_carrier_date",
    "order_delivered_customer_date",
    "order_estimated_delivery_date",
]


def show_anomaly_summary(
    df,
    condition,
    start_column,
    end_column,
    title,
):
    """
    Analiza una inconsistencia temporal.

    Calcula cuánto tiempo separa a los eventos involucrados
    y muestra estadísticas y casos extremos.
    """

    anomalies = df.loc[condition].copy()

    print("=" * 100)
    print(title)
    print("=" * 100)
    print()

    print(f"Cantidad de casos: {len(anomalies):,}")

    if anomalies.empty:
        print("No se encontraron anomalías.")
        print()
        return

    # Diferencia temporal expresada en horas
    anomalies["difference_hours"] = (
        anomalies[start_column] - anomalies[end_column]
    ).dt.total_seconds() / 3600

    difference = anomalies["difference_hours"]

    print()
    print("DIFERENCIA TEMPORAL EN HORAS")
    print(f"Mínimo:  {difference.min():,.2f}")
    print(f"Mediana: {difference.median():,.2f}")
    print(f"Promedio: {difference.mean():,.2f}")
    print(f"Máximo:  {difference.max():,.2f}")

    print()
    print("CASOS MÁS EXTREMOS")
    print()

    extreme_cases = (
        anomalies
        .sort_values("difference_hours", ascending=False)
        .head(10)
    )

    columns_to_show = [
        "order_id",
        "order_status",
        start_column,
        end_column,
        "difference_hours",
    ]

    print(
        extreme_cases[columns_to_show]
        .to_string(index=False)
    )

    print()


def main():
    """Ejecuta el análisis de anomalías temporales."""

    orders = pd.read_csv(
        RAW_DATA_PATH / "olist_orders_dataset.csv"
    )

    # ========================================================
    # CONVERSIÓN DE FECHAS
    # ========================================================

    for column in DATE_COLUMNS:
        orders[column] = pd.to_datetime(
            orders[column],
            errors="coerce",
        )

    # ========================================================
    # 1. DESPACHO ANTERIOR A LA COMPRA
    # ========================================================

    condition = (
        orders["order_delivered_carrier_date"]
        < orders["order_purchase_timestamp"]
    )

    show_anomaly_summary(
        orders,
        condition,
        "order_purchase_timestamp",
        "order_delivered_carrier_date",
        "DESPACHO ANTERIOR A LA COMPRA",
    )

    # ========================================================
    # 2. DESPACHO ANTERIOR A LA APROBACIÓN
    # ========================================================

    condition = (
        orders["order_delivered_carrier_date"]
        < orders["order_approved_at"]
    )

    show_anomaly_summary(
        orders,
        condition,
        "order_approved_at",
        "order_delivered_carrier_date",
        "DESPACHO ANTERIOR A LA APROBACIÓN",
    )

    # ========================================================
    # 3. ENTREGA ANTERIOR AL DESPACHO
    # ========================================================

    condition = (
        orders["order_delivered_customer_date"]
        < orders["order_delivered_carrier_date"]
    )

    show_anomaly_summary(
        orders,
        condition,
        "order_delivered_carrier_date",
        "order_delivered_customer_date",
        "ENTREGA ANTERIOR AL DESPACHO",
    )


if __name__ == "__main__":
    main()