"""Verifica la primera version procesada de Olist frente a los CSV originales."""

import json
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data" / "raw"
PROCESSED = ROOT / "data" / "processed" / "quality_v1"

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
    "geolocation": "geolocation_zip_code_prefix",
    "sellers": "seller_zip_code_prefix",
}
KEYS = {
    "customers": ["customer_id"],
    "orders": ["order_id"],
    "products": ["product_id"],
    "sellers": ["seller_id"],
    "items": ["order_id", "order_item_id"],
    "payments": ["order_id", "payment_sequential"],
    "reviews": ["review_id", "order_id"],
}
RELATIONSHIPS = [
    ("orders", "customer_id", "customers", "customer_id"),
    ("items", "order_id", "orders", "order_id"),
    ("items", "product_id", "products", "product_id"),
    ("items", "seller_id", "sellers", "seller_id"),
    ("payments", "order_id", "orders", "order_id"),
    ("reviews", "order_id", "orders", "order_id"),
]
DATE_RULES = {
    "dq_approval_before_purchase": ("order_approved_at", "order_purchase_timestamp"),
    "dq_dispatch_before_purchase": ("order_delivered_carrier_date", "order_purchase_timestamp"),
    "dq_dispatch_before_approval": ("order_delivered_carrier_date", "order_approved_at"),
    "dq_delivery_before_purchase": ("order_delivered_customer_date", "order_purchase_timestamp"),
    "dq_delivery_before_dispatch": ("order_delivered_customer_date", "order_delivered_carrier_date"),
}


def require(condition, message):
    """Detiene la validacion si una comprobacion falla."""
    if not condition:
        raise ValueError(message)


def read_table(directory, name):
    dtype = {ZIP_COLUMNS[name]: "string"} if name in ZIP_COLUMNS else None
    return pd.read_csv(directory / FILES[name], dtype=dtype)


def check_flag(df, name, expected):
    """Comprueba los valores de un indicador, no solo su cantidad."""
    require(name in df.columns, f"Falta indicador: {name}")
    require(pd.api.types.is_bool_dtype(df[name]) and not df[name].isna().any(),
            f"Indicador no booleano o nulo: {name}")
    require(df[name].eq(expected).fillna(False).all(), f"Indicador incorrecto: {name}")


def main():
    report = json.loads((PROCESSED / "audit_summary.json").read_text(encoding="utf-8"))
    tables = {}
    for name in FILES:
        original = read_table(RAW, name)
        processed = read_table(PROCESSED, name)
        expected = original.drop_duplicates().copy() if name == "geolocation" else original.copy()
        if name in ZIP_COLUMNS:
            col = ZIP_COLUMNS[name]
            valid = expected[col].str.fullmatch(r"[0-9]{1,5}").fillna(False)
            expected[col] = expected[col].where(~valid, expected[col].str.zfill(5))
            check_flag(processed, "dq_zip_invalid", (expected[col].notna() & ~valid).reset_index(drop=True))
            check_flag(processed, "dq_zip_missing", expected[col].isna().reset_index(drop=True))
        # Compara todas las columnas originales. Solo admite el cambio postal
        # previsto y la eliminacion exacta de duplicados en geolocalizacion.
        pd.testing.assert_frame_equal(
            expected.reset_index(drop=True),
            processed[original.columns].reset_index(drop=True),
            check_exact=False, rtol=1e-12, atol=1e-12,
        )
        info = report["tables"][name]
        require(info["input_rows"] == len(original) and info["output_rows"] == len(processed)
                and info["removed_rows"] == len(original) - len(processed),
                f"Conteos inconsistentes: {name}")
        flags = {col: int(processed[col].sum()) for col in processed if col.startswith("dq_")}
        require(flags == info["flags"], f"Informe de indicadores inconsistente: {name}")
        tables[name] = processed
        print(f"OK contenido y auditoria: {name}")

    for name, columns in KEYS.items():
        df = tables[name]
        require(not df[columns].isna().any().any(), f"Clave nula: {name}")
        require(not df.duplicated(subset=columns).any(), f"Clave duplicada: {name}")
    print("OK 7 claves candidatas: sin nulos ni duplicados")

    for child, col, parent, parent_col in RELATIONSHIPS:
        df = tables[child]
        require(df[col].notna().all() and df[col].isin(tables[parent][parent_col]).all(),
                f"Referencia ausente: {child}.{col} -> {parent}.{parent_col}")
    print("OK 6 relaciones: sin referencias nulas o inexistentes")

    orders = tables["orders"]
    dates = {col: pd.to_datetime(orders[col], format="%Y-%m-%d %H:%M:%S", errors="coerce")
             for col in {c for pair in DATE_RULES.values() for c in pair} | {"order_estimated_delivery_date"}}
    for col, date in dates.items():
        check_flag(orders, f"dq_invalid_{col}", orders[col].notna() & date.isna())
    for flag, (left, right) in DATE_RULES.items():
        check_flag(orders, flag, dates[left] < dates[right])
    check_flag(orders, "dq_any_chronology_anomaly", orders[list(DATE_RULES)].any(axis=1))
    for name in ("items", "payments", "reviews"):
        check_flag(orders, f"dq_without_{name}", ~orders["order_id"].isin(tables[name]["order_id"]))
    for col in ("order_approved_at", "order_delivered_carrier_date", "order_delivered_customer_date"):
        check_flag(orders, f"dq_delivered_missing_{col}", orders["order_status"].eq("delivered") & orders[col].isna())
    products = tables["products"]
    category = products["product_category_name"]
    check_flag(products, "dq_category_missing", category.isna())
    check_flag(products, "dq_category_untranslated", category.notna() & ~category.isin(tables["translations"]["product_category_name"].dropna()))
    require(products["category_for_analysis"].eq(category.fillna("Sin categoria")).all(), "Etiqueta de categoria incorrecta")
    check_flag(products, "dq_physical_data_missing", products[["product_weight_g", "product_length_cm", "product_height_cm", "product_width_cm"]].isna().any(axis=1))
    payments = tables["payments"]
    check_flag(payments, "dq_nonpositive_payment", payments["payment_value"].le(0))
    check_flag(payments, "dq_nonpositive_installments", payments["payment_installments"].le(0))
    check_flag(tables["reviews"], "dq_comment_missing", tables["reviews"]["review_comment_message"].isna())
    check_flag(tables["items"], "dq_nonpositive_price", tables["items"]["price"].le(0))
    check_flag(tables["items"], "dq_negative_freight", tables["items"]["freight_value"].lt(0))
    print("OK indicadores de calidad y etiquetas")
    print("VALIDACION COMPLETA: CORRECTA")


if __name__ == "__main__":
    main()
