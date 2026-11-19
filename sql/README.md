# Carga y validacion MySQL — Olist

1. Ejecutar `sql/01_esquema_olist.sql` en MySQL Workbench 8.0 sobre un esquema nuevo `olist_analytics`. No elimina bases ni tablas existentes. No reutilizar un esquema homonimo de otro proyecto.
2. Desde la raiz del repositorio, instalar `python -m pip install -r requirements-sql.txt` y ejecutar `python src/load_mysql.py --user root`. La contrasena se solicita sin guardarla. El script usa exclusivamente los CSV de `data/processed/quality_v1/` y su informe JSON. No ejecutar otros procesos de carga simultaneos.
3. La carga exige tablas vacias, usa inserciones parametrizadas y una transaccion InnoDB; ante un error revierte sus inserciones. Los CSV, el esquema y las tablas vacias permanecen intactos. Los datos no se versionan.
4. Ejecutar `sql/02_validacion_olist.sql` en Workbench. Confirmar conteos, indicadores, integridad referencial y totales de control. El script de carga reconcilia los conteos e indicadores y las sumas monetarias con los CSV antes de confirmar.

Decisiones: se preservan los nombres de columnas del origen, incluidos `product_name_lenght` y `product_description_lenght`. Los importes se representan con DECIMAL; los prefijos postales como texto. La geolocalizacion tiene una PK artificial, sin unicidad del prefijo. La traduccion no es obligatoria para productos. Se conservan nulos y anomalias. Las fechas incompatibles o importes con precision no representable detienen la carga en lugar de convertirse silenciosamente.

Estado: codigo preparado; pendiente de ejecucion contra el servidor MySQL local y el dataset real. La version del conector se registrara tras la prueba.
