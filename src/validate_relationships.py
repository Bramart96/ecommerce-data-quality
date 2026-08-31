"""
Validación de claves compuestas e integridad referencial
del dataset Brazilian E-Commerce Public Dataset by Olist.
"""

from pathlib import Path

import pandas as pd


PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DATA_PATH = PROJECT_ROOT / "data" / "raw"


def load_dataset(filename):
    """Carga un archivo CSV desde la carpeta de datos originales."""
    return pd.read_csv(RAW_DATA_PATH / filename)


def validate_composite_key(df, columns, table_name):
    """Comprueba si una combinación de columnas identifica filas de forma única."""

    duplicated = df.duplicated(subset=columns).sum()

    print(f"{table_name}")
    print(f"Clave candidata: {' + '.join(columns)}")
    print(f"Combinaciones duplicadas: {duplicated:,}")

    if duplicated == 0:
        print("Resultado: combinación única.")
    else:
        print("Resultado: la combinación NO es única.")

    print()


def validate_foreign_key(
    child_df,
    child_column,
    parent_df,
    parent_column,
    relationship_name,
):
    """Comprueba si los valores de una FK existen en la tabla padre."""

    child_values = set(child_df[child_column].dropna())
    parent_values = set(parent_df[parent_column].dropna())

    missing = child_values - parent_values

    print(relationship_name)
    print(f"Valores sin correspondencia: {len(missing):,}")

    if len(missing) == 0:
        print("Resultado: integridad referencial correcta.")
    else:
        print("Resultado: existen valores sin correspondencia.")

    print()


def main():

    customers = load_dataset("olist_customers_dataset.csv")
    orders = load_dataset("olist_orders_dataset.csv")
    items = load_dataset("olist_order_items_dataset.csv")
    payments = load_dataset("olist_order_payments_dataset.csv")
    reviews = load_dataset("olist_order_reviews_dataset.csv")
    products = load_dataset("olist_products_dataset.csv")
    sellers = load_dataset("olist_sellers_dataset.csv")

    print("=" * 80)
    print("VALIDACIÓN DE CLAVES COMPUESTAS")
    print("=" * 80)
    print()

    validate_composite_key(
        items,
        ["order_id", "order_item_id"],
        "ORDER ITEMS",
    )

    validate_composite_key(
        payments,
        ["order_id", "payment_sequential"],
        "PAYMENTS",
    )

    validate_composite_key(
        reviews,
        ["review_id", "order_id"],
        "REVIEWS",
    )

    print("=" * 80)
    print("VALIDACIÓN DE INTEGRIDAD REFERENCIAL")
    print("=" * 80)
    print()

    validate_foreign_key(
        orders,
        "customer_id",
        customers,
        "customer_id",
        "ORDERS.customer_id -> CUSTOMERS.customer_id",
    )

    validate_foreign_key(
        items,
        "order_id",
        orders,
        "order_id",
        "ORDER_ITEMS.order_id -> ORDERS.order_id",
    )

    validate_foreign_key(
        items,
        "product_id",
        products,
        "product_id",
        "ORDER_ITEMS.product_id -> PRODUCTS.product_id",
    )

    validate_foreign_key(
        items,
        "seller_id",
        sellers,
        "seller_id",
        "ORDER_ITEMS.seller_id -> SELLERS.seller_id",
    )

    validate_foreign_key(
        payments,
        "order_id",
        orders,
        "order_id",
        "PAYMENTS.order_id -> ORDERS.order_id",
    )

    validate_foreign_key(
        reviews,
        "order_id",
        orders,
        "order_id",
        "REVIEWS.order_id -> ORDERS.order_id",
    )


if __name__ == "__main__":
    main()