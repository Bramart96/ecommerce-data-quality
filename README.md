# E-Commerce Data Quality — Olist

Proyecto de análisis y calidad de datos sobre el dataset público **Brazilian E-Commerce Public Dataset by Olist**. La primera etapa comprende inspección, validación estructural, limpieza controlada y comprobación de integridad con Python y pandas.

**Estado:** etapa Data Quality ejecutada y validada sobre los nueve CSV originales. El modelado relacional en MySQL, el análisis comercial y el dashboard de Power BI son etapas previstas, aún no implementadas.

## Tecnologías

- Python 3.14.2 y pandas 3.0.3 (entorno utilizado para las pruebas).
- Git y GitHub para control de versiones.
- CSV y JSON para datos e informes de auditoría.

## Estructura

```text
src/                      Scripts de inspección y validación
  clean_data.py            Pipeline de transformación
  validate_processed.py    Validador de datos procesados
data/
  raw/                     CSV originales (no versionados)
  processed/quality_v1/    CSV procesados e informe JSON (no versionados)
docs/
  data_quality.md          Hallazgos, reglas y resultados de verificación
requirements.txt           Dependencia de Python
```

## Preparación

1. Clonar el repositorio y situarse en su raíz.
2. Utilizar Python 3.14.2 e instalar la dependencia:

```powershell
python -m pip install -r requirements.txt
```

3. Obtener los nueve CSV del dataset Olist y colocarlos directamente en `data/raw/`. Los nombres requeridos se enumeran en [la documentación de calidad](docs/data_quality.md).

Los datos originales y generados no forman parte del repositorio. No incluir credenciales ni archivos de configuración privados.

## Ejecución

### Inspección y auditoría

```powershell
python src/inspect_data.py
python src/validate_relationships.py
python src/validate_order_dates.py
```

Los otros scripts de `src/` profundizan en pedidos, clientes, pagos, productos, reseñas, geolocalización y excepciones temporales.

### Transformación y validación

```powershell
python src/clean_data.py
python src/validate_processed.py
```

El pipeline genera nueve CSV y `audit_summary.json` en `data/processed/quality_v1/`. No modifica los originales ni sobrescribe una salida existente. Para repetir el procesamiento, conservar o renombrar previamente la carpeta de salida anterior.

El validador compara las columnas de origen, comprueba siete claves candidatas y seis relaciones, y verifica indicadores de calidad y conteos del informe.

## Resultados comprobados

- 11 scripts de auditoría ejecutados sin errores.
- 9 tablas procesadas; únicamente se eliminaron duplicados exactos de geolocalización (261.831 filas, 26,18 % de esa tabla).
- 99.441 pedidos conservados, incluidos 1.382 con anomalías cronológicas señalizadas.
- 610 productos sin categoría y 13 con categoría sin traducción identificados, sin descartarlos.
- 7 claves candidatas y 6 relaciones comprobadas mediante el validador.

Las anomalías identificadas no se consideran automáticamente registros inválidos. Se conservan las fechas, los pagos, las reseñas y los pedidos originales, añadiendo indicadores para el análisis posterior.

Ver [informe de Data Quality](docs/data_quality.md) para el detalle y las limitaciones.

## Próximas etapas

- Modelo relacional y carga controlada en MySQL.
- Consultas SQL y definición de indicadores comerciales y logísticos.
- Dashboard de Power BI y documentación de resultados.
