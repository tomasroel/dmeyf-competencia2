# Ensamble final para Kaggle (2026-12-09): junta varias prediccion_202108.csv (numero_de_cliente, prob)
# promediando RANKINGS, no probabilidades: BF (lr 0.005, arboles grandes) y epic (32 arboles, lr alto)
# tienen escalas de probabilidad distintas y el promedio crudo le daria mas peso a una.
# Graba un archivo por corte: numero_de_cliente,Predicted (1 = enviar), para los N con mejor ranking.
#
#   Rscript ensamble_final.R <salida> <pred1.csv> <pred2.csv> [...]
#   Rscript ensamble_final.R ~/entrega ~/buckets/b1/exp/2_0_fe_historico/ensamble/prediccion_202108.csv \
#                                      ~/buckets/b1/exp/3_0_bf_histmean/prediccion_202108.csv
#
# Pesos (opcional): PESOS=0.5,0.5 (en el orden de los archivos). Cortes: CORTES=11000,11500,12000,12500,13000
suppressPackageStartupMessages(library(data.table))
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 3) stop("Uso: Rscript ensamble_final.R <salida> <pred1.csv> <pred2.csv> [...]")
salida <- path.expand(args[1]); archivos <- path.expand(args[-1])
pesos <- as.numeric(strsplit(Sys.getenv("PESOS", paste(rep(1, length(archivos)), collapse = ",")), ",")[[1]])
cortes <- as.integer(strsplit(Sys.getenv("CORTES", "11000,11500,12000,12500,13000,13500"), ",")[[1]])
stopifnot(length(pesos) == length(archivos))
dir.create(salida, showWarnings = FALSE, recursive = TRUE)

preds <- lapply(archivos, fread)
ids <- sort(preds[[1]]$numero_de_cliente)
rk <- sapply(seq_along(preds), function(i) {
  p <- preds[[i]]
  if (!setequal(p$numero_de_cliente, ids)) stop("Clientes distintos en ", archivos[i])
  p <- p[match(ids, numero_de_cliente)]
  frank(p$prob, ties.method = "average") / nrow(p)      # percentil: 1 = mas probable
})
score <- as.vector(rk %*% (pesos / sum(pesos)))

cat("Clientes:", length(ids), "| archivos:", length(archivos), "\n")
for (i in seq_along(archivos)) cat(sprintf("  peso %.2f  %s\n", pesos[i] / sum(pesos), archivos[i]))
top <- function(x, n) order(-x)[seq_len(n)]
cat("\nCoincidencia del top 12000 entre archivos y con el ensamble:\n")
for (i in seq_along(archivos)) cat(sprintf("  archivo %d vs ensamble: %.1f%%\n", i,
  100 * length(intersect(top(rk[, i], 12000), top(score, 12000))) / 12000))

orden <- order(-score)
for (n in cortes) {
  out <- data.table(numero_de_cliente = ids, Predicted = 0L)
  out[orden[seq_len(n)], Predicted := 1L]
  f <- file.path(salida, sprintf("entrega_%d.csv", n))
  fwrite(out, f)
  cat("Grabado", f, "(", sum(out$Predicted), "envios )\n")
}
fwrite(data.table(numero_de_cliente = ids, score = score)[order(-score)], file.path(salida, "ensamble_final_score.csv"))
