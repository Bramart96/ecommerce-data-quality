"""Genera una primera versión procesada del dataset Olist sin alterar los CSV originales."""

import json
import shutil
import tempfile
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data" / "raw"
OUTPUT = ROOT / "data" / "processed" / "quality_v1"

FILES = {
    "customers": "olist_customers_dataset.csv",
    "geolocation": "olist_geolocation_dataset.csv",
    "items": "olist_order_items_dataset.csv",
    "payments": "olist_order_payments_dataset.csv",
    "reviews": "olist_order_reviews_dataset.csv",
    "orders": "olist_orders_dataset.csv",
    "products": "olist_products_dataset.csv",
    "sellers": "olist_sellers_dataset.csv",
    "translations": "product_category_name_translation.csv",
}
ZIP_COLUMNS = {
    "customers": "customer_zip_code_prefix",
    "sellers": "seller_zip_code_prefix",
    "geolocation": "geolocation_zip_code_prefix",
}
DATE_COLUMNS = [
    "order_purchase_timestamp", "order_approved_at",
    "order_delivered_carrier_date", "order_delivered_customer_date",
    "order_estimated_delivery_date",
]
DATE_RULES = {
    "dq_approval_before_purchase": ("order_approved_at", "order_purchase_timestamp"),
    "dq_dispatch_before_purchase": ("order_delivered_carrier_date", "order_purchase_timestamp"),
    "dq_dispatch_before_approval": ("order_delivered_carrier_date", "order_approved_at"),
    "dq_delivery_before_purchase": ("order_delivered_customer_date", "order_purchase_timestamp"),
    "dq_delivery_before_dispatch": ("order_delivered_customer_date", "order_delivered_carrier_date"),
}


def load_table(name):
    """Conserva los prefijos postales como texto desde la lectura."""
    dtype = {ZIP_COLUMNS[name]: "string"} if name in ZIP_COLUMNS else None
    return pd.read_csv(RAW / FILES[name], dtype=dtype)


def normalize_zip(df, column):
    """Completa prefijos válidos; conserva y señala valores inválidos o ausentes."""
    original = df[column].astype("string")
    valid = original.str.fullmatch(r"[0-9]{1,5}").fillna(False)
    normalized = original.where(~valid, original.str.zfill(5))
    df[column] = normalized
    df["dq_zip_invalid"] = original.notna() & ~valid
    df["dq_zip_missing"] = original.isna()
    return {"zip_normalized": int((original.notna() & normalized.ne(original).fillna(False)).sum())}


def clean_orders(df, tables):
    """Marca anomalías sin inventar fechas ni descartar pedidos."""
    dates = pd.DataFrame(index=df.index)
    for col in DATE_COLUMNS:
        dates[col] = pd.to_datetime(df[col], format="%Y-%m-%d %H:%M:%S", errors="coerce")
        df[f"dq_invalid_{col}"] = df[col].notna() & dates[col].isna()
    for flag, (left, right) in DATE_RULES.items():
        df[flag] = dates[left].lt(dates[right])
    df["dq_any_chronology_anomaly"] = df[list(DATE_RULES)].any(axis=1)
    for name in ("items", "payments", "reviews"):
        df[f"dq_without_{name}"] = ~df["order_id"].isin(tables[name]["order_id"].dropna())
    for col in DATE_COLUMNS[1:4]:
        df[f"dq_delivered_missing_{col}"] = df["order_status"].eq("delivered") & df[col].isna()


def clean_products(df, translations):
    """Añade etiquetas de análisis sin reemplazar la categoría de origen."""
    category = df["product_category_name"]
    df["dq_category_missing"] = category.isna()
    df["dq_category_untranslated"] = category.notna() & ~category.isin(
        translations["product_category_name"].dropna()
    )
    df["category_for_analysis"] = category.fillna("Sin categoria")
    physical = ["product_weight_g", "product_length_cm", "product_height_cm", "product_width_cm"]
    df["dq_physical_data_missing"] = df[physical].isna().any(axis=1)


def run_pipeline():
    missing = [filename for filename in FILES.values() if not (RAW / filename).is_file()]
    if missing:
        raise FileNotFoundError("CSV faltantes: " + ", ".join(missing))
    if OUTPUT.exists():
        raise FileExistsError(f"Ya existe {OUTPUT}. No se sobrescribiran sus resultados.")

    tables = {name: load_table(name) for name in FILES}
    counts = {name: len(df) for name, df in tables.items()}
    extras = {}

    # Eliminar solamente duplicados exactos antes de normalizar los prefijos.
    geo = tables["geolocation"]
    tables["geolocation"] = geo.drop_duplicates().copy()
    del geo
    for name, col in ZIP_COLUMNS.items():
        extras[name] = normalize_zip(tables[name], col)

    clean_orders(tables["orders"], tables)
    clean_products(tables["products"], tables["translations"])
    payments = tables["payments"]
    payments["dq_nonpositive_payment"] = payments["payment_value"].le(0)
    payments["dq_nonpositive_installments"] = payments["payment_installments"].le(0)
    reviews = tables["reviews"]
    reviews["dq_comment_missing"] = reviews["review_comment_message"].isna()
    items = tables["items"]
    items["dq_nonpositive_price"] = items["price"].le(0)
    items["dq_negative_freight"] = items["freight_value"].lt(0)

    summary = {"pandas_version": pd.__version__, "tables": {}}
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    # Preparar todos los resultados antes de publicar la carpeta de salida.
    staging = Path(tempfile.mkdtemp(prefix=".quality_", dir=OUTPUT.parent))
    try:
        for name, df in tables.items():
            if name != "geolocation" and len(df) != counts[name]:
                raise ValueError(f"Cantidad de filas inesperada: {name}")
            df.to_csv(staging / FILES[name], index=False, encoding="utf-8")
            flags = {col: int(df[col].fillna(False).sum()) for col in df.columns if col.startswith("dq_")}
            summary["tables"][name] = {
                "input_rows": counts[name], "output_rows": len(df),
                "removed_rows": counts[name] - len(df),
                **extras.get(name, {}), "flags": flags,
            }
        (staging / "audit_summary.json").write_text(
            json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        staging.rename(OUTPUT)
    except Exception:
        shutil.rmtree(staging, ignore_errors=True)
        raise
    print("Procesamiento finalizado:", OUTPUT)
    for name, info in summary["tables"].items():
        print(f"{name}: {info['input_rows']:,} -> {info['output_rows']:,} filas")
    print("Informe:", OUTPUT / "audit_summary.json")


if __name__ == "__main__":
    run_pipeline()
