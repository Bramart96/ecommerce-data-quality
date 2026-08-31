"""
Análisis de calidad de la tabla de productos de Olist.

Objetivos:
- estudiar los valores nulos de los atributos de producto;
- comprobar si los campos faltantes pertenecen a los mismos registros;
- analizar la cobertura de categorías;
- evitar eliminar productos sin conocer su participación en ventas.
"""

from pathlib import Path

import pandas as pd


# ============================================================
# CONFIGURACIÓN
# ============================================================

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DATA_PATH = PROJECT_ROOT / "data" / "raw"


def main():
    """Ejecuta el análisis inicial de calidad de productos."""

    products = pd.read_csv(
        RAW_DATA_PATH / "olist_products_dataset.csv"
    )

    items = pd.read_csv(
        RAW_DATA_PATH / "olist_order_items_dataset.csv"
    )

    # ========================================================
    # 1. INFORMACIÓN GENERAL
    # ========================================================

    print("=" * 90)
    print("INFORMACIÓN GENERAL DE PRODUCTOS")
    print("=" * 90)
    print()

    print(f"Total de productos: {len(products):,}")
    print()


    # ========================================================
    # 2. NULOS POR COLUMNA
    # ========================================================

    print("=" * 90)
    print("VALORES NULOS")
    print("=" * 90)
    print()

    nulls = products.isna().sum()
    print(nulls[nulls > 0])
    print()


    # ========================================================
    # 3. PRODUCTOS SIN INFORMACIÓN DE CATEGORÍA
    # ========================================================

    missing_category = products[
        products["product_category_name"].isna()
    ]

    print("=" * 90)
    print("PRODUCTOS SIN CATEGORÍA")
    print("=" * 90)
    print()

    print(f"Cantidad: {len(missing_category):,}")

    # Comprobar si los mismos registros carecen también
    # de nombre, descripción y fotografías.
    related_columns = [
        "product_category_name",
        "product_name_lenght",
        "product_description_lenght",
        "product_photos_qty",
    ]

    completely_missing_metadata = (
        products[related_columns]
        .isna()
        .all(axis=1)
        .sum()
    )

    print(
        "Productos sin los cuatro campos de metadata:",
        f"{completely_missing_metadata:,}",
    )

    print()


    # ========================================================
    # 4. PRODUCTOS SIN DIMENSIONES / PESO
    # ========================================================

    physical_columns = [
        "product_weight_g",
        "product_length_cm",
        "product_height_cm",
        "product_width_cm",
    ]

    missing_physical = (
        products[physical_columns]
        .isna()
        .any(axis=1)
    )

    print("=" * 90)
    print("PRODUCTOS CON DATOS FÍSICOS FALTANTES")
    print("=" * 90)
    print()

    print(f"Cantidad: {missing_physical.sum():,}")

    if missing_physical.any():
        print()
        print(
            products.loc[
                missing_physical,
                ["product_id"] + physical_columns,
            ].to_string(index=False)
        )

    print()


    # ========================================================
    # 5. IMPACTO DE PRODUCTOS SIN CATEGORÍA EN LAS VENTAS
    # ========================================================

    products_without_category = set(
        missing_category["product_id"]
    )

    affected_items = items[
        items["product_id"].isin(products_without_category)
    ]

    affected_orders = affected_items["order_id"].nunique()
    affected_sales = affected_items["price"].sum()

    print("=" * 90)
    print("IMPACTO COMERCIAL DE PRODUCTOS SIN CATEGORÍA")
    print("=" * 90)
    print()

    print(
        f"Ítems vendidos sin categoría: "
        f"{len(affected_items):,}"
    )

    print(
        f"Pedidos afectados: "
        f"{affected_orders:,}"
    )

    print(
        f"Valor de productos vendidos sin categoría: "
        f"{affected_sales:,.2f}"
    )


if __name__ == "__main__":
    main()