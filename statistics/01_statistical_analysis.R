# Olist Business Analytics | Estadistica aplicada
# Ejecutar desde la raiz del proyecto. Solo R base.
# Unidad de analisis: pedido; importes en BRL, duraciones en dias de 24 horas.
# Los CSV originales y los de quality_v1 se utilizan solo para lectura.

raw <- file.path("data", "processed", "quality_v1")
output <- file.path("data", "processed", "statistics_v1")

read_table <- function(filename, columns) {
  path <- file.path(raw, filename)
  if (!file.exists(path)) stop("Archivo faltante: ", path)
  # Leer solo las columnas utilizadas; no inferir identificadores numericos.
  header <- names(read.csv(path, nrows = 0, check.names = FALSE,
                           fileEncoding = "UTF-8"))
  if (!all(columns %in% header)) stop("Columnas faltantes en ", filename)
  classes <- ifelse(header %in% columns, "character", "NULL")
  read.csv(path, colClasses = classes, check.names = FALSE,
           na.strings = "", fileEncoding = "UTF-8", stringsAsFactors = FALSE)
}

require_ok <- function(condition, label) {
  if (!isTRUE(condition)) stop("ERROR: ", label, call. = FALSE)
  cat("OK:", label, "\n")
}

number <- function(x) {
  y <- suppressWarnings(as.numeric(x))
  if (any(!is.na(x) & !is.finite(y))) stop("Valor numerico invalido")
  y
}

parse_date <- function(x) {
  # UTC se usa como referencia neutra: el dataset no incluye zonas horarias.
  as.POSIXct(x, format = "%Y-%m-%d %H:%M:%S", tz = "UTC")
}

orders <- read_table("olist_orders_dataset.csv", c(
  "order_id", "order_status", "order_purchase_timestamp",
  "order_delivered_customer_date", "order_estimated_delivery_date",
  "dq_any_chronology_anomaly"))
items <- read_table("olist_order_items_dataset.csv", c("order_id", "price"))
reviews <- read_table("olist_order_reviews_dataset.csv", c("order_id", "review_score"))

require_ok(nrow(orders) == 99441L && !anyNA(orders$order_id) &&
           !anyDuplicated(orders$order_id), "99441 pedidos, identificadores unicos")
require_ok(nrow(items) == 112650L && nrow(reviews) == 99224L,
           "Conteos de articulos y resenas")
require_ok(all(items$order_id %in% orders$order_id) &&
           all(reviews$order_id %in% orders$order_id), "Integridad referencial")

# Agregar independientemente para no multiplicar articulos por resenas.
# Sumar centavos enteros antes de volver a expresar los importes en BRL.
price <- number(items$price)
score <- number(reviews$review_score)
require_ok(all(is.finite(price) & price > 0) &&
           all(abs(price * 100 - round(price * 100)) < 1e-6),
           "Precios positivos con precision de centavos")
require_ok(all(score %in% 1:5), "Puntuaciones individuales entre 1 y 5")
item_totals <- aggregate(round(price * 100), list(order_id = items$order_id), sum)
review_means <- aggregate(score, list(order_id = reviews$order_id), mean)
orders$amount <- item_totals$x[match(orders$order_id, item_totals$order_id)] / 100
orders$score <- review_means$x[match(orders$order_id, review_means$order_id)]
rm(items, reviews, item_totals, review_means, price, score)

delivered <- orders$order_status == "delivered"
flag <- tolower(orders$dq_any_chronology_anomaly)
require_ok(all(flag %in% c("true", "false", "1", "0")), "Indicador cronologico valido")
anomaly <- flag %in% c("true", "1")
purchase <- parse_date(orders$order_purchase_timestamp)
received <- parse_date(orders$order_delivered_customer_date)
estimated <- parse_date(orders$order_estimated_delivery_date)
eligible <- delivered & !anomaly & !is.na(purchase) & !is.na(received) & received >= purchase
# Duracion y puntualidad con los mismos criterios de 07_analisis_logistica.sql.
orders$delivery_days <- NA_real_
orders$delivery_days[eligible] <- as.numeric(difftime(received[eligible], purchase[eligible], units = "days"))
orders$delay_days <- NA_real_
orders$delay_days[eligible] <- as.numeric(as.Date(received[eligible], tz = "UTC") -
                                        as.Date(estimated[eligible], tz = "UTC"))

cat("\n=== CONTROLES DE RECONCILIACION CON SQL ===\n")
require_ok(sum(delivered) == 96478L, "96478 pedidos entregados")
require_ok(sum(anomaly) == 1382L, "1382 pedidos con anomalia cronologica")
require_ok(sum(delivered & !is.na(orders$amount)) == 96478L, "96478 entregados con articulos")
require_ok(round(sum(orders$amount[delivered], na.rm = TRUE) * 100) == 1322149811,
           "Ventas entregadas: 13221498.11 BRL")
require_ok(sum(eligible) == 95097L && all(orders$delivery_days[eligible] >= 0),
           "95097 duraciones evaluables, ninguna negativa")
require_ok(sum(!is.na(orders$delay_days)) == 95097L &&
           sum(orders$delay_days <= 0, na.rm = TRUE) == 88587L &&
           sum(orders$delay_days > 0, na.rm = TRUE) == 6510L,
           "Puntualidad: 88587 a tiempo y 6510 tardias")
require_ok(sum(!is.na(orders$score)) == 98673L, "98673 pedidos con resena")

# 1. Descriptiva y dispersion: universo observado, varianza poblacional (n).
# Cuartiles con interpolacion tipo 7 de R; IQR identifica candidatos, no errores.
describe <- function(x, variable, unit) {
  x <- x[is.finite(x)]
  if (length(x) < 2L) stop("Observaciones insuficientes: ", variable)
  q <- quantile(x, c(.25, .50, .75, .90, .95), names = FALSE, type = 7)
  iqr <- q[3] - q[1]
  lower <- q[1] - 1.5 * iqr
  upper <- q[3] + 1.5 * iqr
  variance <- mean((x - mean(x))^2)
  data.frame(variable = variable, unit = unit, n = length(x),
             minimum = min(x), maximum = max(x), range = diff(range(x)),
             mean = mean(x), median = q[2], variance_population = variance,
             sd_population = sqrt(variance), q1 = q[1], q3 = q[3],
             p90 = q[4], p95 = q[5], iqr = iqr,
             cv_pct = if (mean(x) > 0) 100 * sqrt(variance) / mean(x) else NA_real_,
             lower_fence = lower, upper_fence = upper,
             outliers_iqr = sum(x < lower | x > upper))
}
amounts <- orders$amount[delivered]
durations <- orders$delivery_days[eligible]
late <- orders$delay_days[!is.na(orders$delay_days) & orders$delay_days > 0]
summary <- rbind(describe(amounts, "Importe de articulos por pedido entregado", "BRL"),
                 describe(durations, "Tiempo de entrega", "dias"),
                 describe(late, "Demora de pedidos tardios", "dias"))
cat("\n=== 1. ESTADISTICA DESCRIPTIVA Y DISPERSION ===\n")
print(summary, row.names = FALSE, digits = 6)

# 2. Satisfaccion por puntualidad. Cada pedido pesa una sola vez.
# No imputar puntuaciones faltantes; reportar cobertura de resenas.
evaluable <- !is.na(orders$delay_days)
group <- ifelse(orders$delay_days <= 0, "A tiempo", "Tardia")
satisfaction <- do.call(rbind, lapply(c("A tiempo", "Tardia"), function(g) {
  selected <- which(evaluable & group == g)
  scores <- orders$score[selected]
  observed <- scores[!is.na(scores)]
  data.frame(group = g, orders = length(selected), reviewed = length(observed),
             coverage_pct = 100 * length(observed) / length(selected),
             mean_score = mean(observed), median_score = median(observed),
             low_score_pct = 100 * mean(observed <= 2))
}))
cat("\n=== 2. SATISFACCION SEGUN PUNTUALIDAD ===\n")
print(satisfaction, row.names = FALSE, digits = 6)

# 3. Correlacion descriptiva. Spearman es apropiada para una escala ordinal
# y relaciones monotonas; Pearson se informa solo como contraste lineal.
# No se infiere causalidad ni se generaliza fuera de este dataset.
paired <- evaluable & !is.na(orders$score)
require_ok(sum(paired) > 1L && length(unique(orders$score[paired])) > 1L &&
           length(unique(orders$delay_days[paired])) > 1L, "Pares validos para correlacion")
correlations <- data.frame(n = sum(paired),
  spearman_delay_score = cor(orders$delay_days[paired], orders$score[paired], method = "spearman"),
  pearson_delay_score = cor(orders$delay_days[paired], orders$score[paired], method = "pearson"))
cat("\n=== 3. CORRELACION DEMORA - SATISFACCION ===\n")
print(correlations, row.names = FALSE, digits = 6)

# Salidas pequenas y reproducibles, excluidas del control de versiones.
# No se guardan identificadores ni comentarios individuales.
dir.create(output, recursive = TRUE, showWarnings = FALSE)
write.csv(summary, file.path(output, "descriptive_statistics.csv"), row.names = FALSE)
write.csv(satisfaction, file.path(output, "satisfaction_by_punctuality.csv"), row.names = FALSE)
write.csv(correlations, file.path(output, "delay_score_correlation.csv"), row.names = FALSE)
cat("\nInformes:", output, "\n")
cat("ANALISIS ESTADISTICO: CORRECTO\n")
