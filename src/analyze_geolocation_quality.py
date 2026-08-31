"""
Análisis de calidad de la tabla de geolocalización de Olist.

Objetivos:
- cuantificar duplicados exactos;
- estudiar cuántas coordenadas distintas existen por código postal;
- detectar códigos postales asociados a múltiples ciudades o estados;
- preparar una estrategia de limpieza adecuada para análisis geográfico.
"""

from pathlib import Path

import pandas as pd


# ============================================================
# CONFIGURACIÓN
# ============================================================

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DATA_PATH = PROJECT_ROOT / "data" / "raw"


def main():
    """Ejecuta el análisis inicial de calidad geográfica."""

    geolocation = pd.read_csv(
        RAW_DATA_PATH / "olist_geolocation_dataset.csv"
    )

    print("=" * 90)
    print("INFORMACIÓN GENERAL")
    print("=" * 90)
    print()

    print(f"Filas totales: {len(geolocation):,}")
    print(
        "Códigos postales únicos:",
        f"{geolocation['geolocation_zip_code_prefix'].nunique():,}"
    )
    print()

    # ========================================================
    # 1. DUPLICADOS EXACTOS
    # ========================================================

    exact_duplicates = geolocation.duplicated().sum()

    print("=" * 90)
    print("DUPLICADOS EXACTOS")
    print("=" * 90)
    print()

    print(f"Duplicados exactos: {exact_duplicates:,}")
    print(
        f"Porcentaje sobre el total: "
        f"{exact_duplicates / len(geolocation) * 100:.2f}%"
    )
    print()

    # Dataset temporal sin duplicados exactos
    geo_unique_rows = geolocation.drop_duplicates()

    print(
        "Filas después de eliminar únicamente duplicados exactos:",
        f"{len(geo_unique_rows):,}"
    )
    print()

    # ========================================================
    # 2. COORDENADAS DISTINTAS POR CÓDIGO POSTAL
    # ========================================================

    coordinate_counts = (
        geo_unique_rows
        .groupby("geolocation_zip_code_prefix")
        .apply(
            lambda group: group[
                ["geolocation_lat", "geolocation_lng"]
            ]
            .drop_duplicates()
            .shape[0],
            include_groups=False,
        )
    )

    print("=" * 90)
    print("COORDENADAS DISTINTAS POR CÓDIGO POSTAL")
    print("=" * 90)
    print()

    print(coordinate_counts.describe())
    print()

    print(
        "ZIP con una sola coordenada:",
        f"{(coordinate_counts == 1).sum():,}"
    )

    print(
        "ZIP con más de una coordenada:",
        f"{(coordinate_counts > 1).sum():,}"
    )

    print(
        "Máximo de coordenadas distintas para un ZIP:",
        f"{coordinate_counts.max():,}"
    )
    print()

    # ========================================================
    # 3. CIUDADES DISTINTAS POR CÓDIGO POSTAL
    # ========================================================

    city_counts = (
        geo_unique_rows
        .groupby("geolocation_zip_code_prefix")["geolocation_city"]
        .nunique()
    )

    state_counts = (
        geo_unique_rows
        .groupby("geolocation_zip_code_prefix")["geolocation_state"]
        .nunique()
    )

    print("=" * 90)
    print("CONSISTENCIA DE CIUDAD Y ESTADO")
    print("=" * 90)
    print()

    print(
        "ZIP asociados a más de una ciudad:",
        f"{(city_counts > 1).sum():,}"
    )

    print(
        "ZIP asociados a más de un estado:",
        f"{(state_counts > 1).sum():,}"
    )
    print()

    # ========================================================
    # 4. CASOS MÁS COMPLEJOS
    # ========================================================

    print("=" * 90)
    print("ZIP CON MAYOR CANTIDAD DE COORDENADAS")
    print("=" * 90)
    print()

    top_zip = coordinate_counts.sort_values(
        ascending=False
    ).head(10)

    print(top_zip)
    print()


if __name__ == "__main__":
    main()