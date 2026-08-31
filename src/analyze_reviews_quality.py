"""
Análisis de calidad de la tabla de reseñas de Olist.

Objetivos:
- analizar la distribución de puntuaciones;
- estudiar la presencia o ausencia de comentarios;
- comprobar si los comentarios faltantes son coherentes;
- analizar pedidos con múltiples reseñas;
- comprender la repetición de review_id.
"""

from pathlib import Path

import pandas as pd


# ============================================================
# CONFIGURACIÓN
# ============================================================

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DATA_PATH = PROJECT_ROOT / "data" / "raw"


def main():
    """Ejecuta el análisis de calidad de las reseñas."""

    reviews = pd.read_csv(
        RAW_DATA_PATH / "olist_order_reviews_dataset.csv"
    )

    # ========================================================
    # 1. INFORMACIÓN GENERAL
    # ========================================================

    print("=" * 90)
    print("INFORMACIÓN GENERAL DE RESEÑAS")
    print("=" * 90)
    print()

    print(f"Total de reseñas: {len(reviews):,}")
    print(f"Review ID únicos: {reviews['review_id'].nunique():,}")
    print(f"Order ID únicos: {reviews['order_id'].nunique():,}")
    print()

    # ========================================================
    # 2. DISTRIBUCIÓN DE PUNTUACIONES
    # ========================================================

    print("=" * 90)
    print("DISTRIBUCIÓN DE REVIEW SCORE")
    print("=" * 90)
    print()

    score_distribution = (
        reviews["review_score"]
        .value_counts()
        .sort_index()
    )

    print(score_distribution)
    print()

    # ========================================================
    # 3. PRESENCIA DE COMENTARIOS
    # ========================================================

    reviews["has_title"] = reviews["review_comment_title"].notna()
    reviews["has_message"] = reviews["review_comment_message"].notna()

    print("=" * 90)
    print("PRESENCIA DE COMENTARIOS")
    print("=" * 90)
    print()

    print(
        "Reseñas con título:",
        f"{reviews['has_title'].sum():,}"
    )

    print(
        "Reseñas con mensaje:",
        f"{reviews['has_message'].sum():,}"
    )

    print(
        "Reseñas sin mensaje:",
        f"{(~reviews['has_message']).sum():,}"
    )

    print()

    # ========================================================
    # 4. COMENTARIOS SEGÚN PUNTUACIÓN
    # ========================================================

    comment_by_score = (
        reviews
        .groupby("review_score")["has_message"]
        .agg(["sum", "count"])
    )

    comment_by_score["percentage_with_message"] = (
        comment_by_score["sum"]
        / comment_by_score["count"]
        * 100
    ).round(2)

    print("=" * 90)
    print("COMENTARIOS SEGÚN PUNTUACIÓN")
    print("=" * 90)
    print()

    print(comment_by_score)
    print()

    # ========================================================
    # 5. PEDIDOS CON MÁS DE UNA RESEÑA
    # ========================================================

    reviews_per_order = reviews["order_id"].value_counts()

    multiple_reviews = reviews_per_order[
        reviews_per_order > 1
    ]

    print("=" * 90)
    print("PEDIDOS CON MÚLTIPLES RESEÑAS")
    print("=" * 90)
    print()

    print(
        "Pedidos con más de una reseña:",
        f"{len(multiple_reviews):,}"
    )

    if not multiple_reviews.empty:
        print(
            "Máximo de reseñas para un pedido:",
            f"{multiple_reviews.max():,}"
        )

    print()

    # ========================================================
    # 6. REVIEW_ID REPETIDOS
    # ========================================================

    duplicated_review_ids = (
        reviews[
            reviews["review_id"].duplicated(keep=False)
        ]
        .sort_values("review_id")
    )

    print("=" * 90)
    print("REVIEW_ID REPETIDOS")
    print("=" * 90)
    print()

    print(
        "Filas involucradas:",
        f"{len(duplicated_review_ids):,}"
    )

    print(
        "Review ID repetidos distintos:",
        f"{duplicated_review_ids['review_id'].nunique():,}"
    )


if __name__ == "__main__":
    main()