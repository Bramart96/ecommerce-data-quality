"""
Inspección inicial y validación estructural del dataset
Brazilian E-Commerce Public Dataset by Olist.
"""

from pathlib import Path

import pandas as pd


PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DATA_PATH = PROJECT_ROOT / "data" / "raw"


# Columnas candidatas a clave por archivo
KEY_COLUMNS = {
    "olist_customers_dataset.csv": ["customer_id"],
    "olist_orders_dataset.csv": ["order_id"],
    "olist_products_dataset.csv": ["product_id"],
    "olist_sellers_dataset.csv": ["seller_id"],
    "olist_order_reviews_dataset.csv": ["review_id"],
}


def inspect_csv_files():
    """Muestra estructura, nulos, duplicados y unicidad de claves candidatas."""

    csv_files = sorted(RAW_DATA_PATH.glob("*.csv"))

    print(f"Archivos CSV encontrados: {len(csv_files)}\n")

    for csv_file in csv_files:
        df = pd.read_csv(csv_file)

        print("=" * 80)
        print(f"Archivo: {csv_file.name}")
        print(f"Filas: {df.shape[0]:,}")
        print(f"Columnas: {df.shape[1]}")
        print()

        print("TIPOS DE DATOS")
        print(df.dtypes)
        print()

        print("VALORES NULOS")
        nulls = df.isna().sum()
        nulls = nulls[nulls > 0]

        if nulls.empty:
            print("No se encontraron valores nulos.")
        else:
            print(nulls)

        print()

        print("FILAS DUPLICADAS")
        duplicated_rows = df.duplicated().sum()
        print(f"Cantidad: {duplicated_rows:,}")
        print()

        if csv_file.name in KEY_COLUMNS:
            print("VALIDACIÓN DE CLAVES CANDIDATAS")

            for key in KEY_COLUMNS[csv_file.name]:
                unique_values = df[key].nunique(dropna=False)
                duplicated_keys = df[key].duplicated().sum()

                print(f"Columna: {key}")
                print(f"  Valores únicos: {unique_values:,}")
                print(f"  Valores duplicados: {duplicated_keys:,}")

            print()

        print("VALORES ÚNICOS POR COLUMNA")

        for column in df.columns:
            print(f"  {column}: {df[column].nunique(dropna=False):,}")

        print()


if __name__ == "__main__":
    inspect_csv_files()