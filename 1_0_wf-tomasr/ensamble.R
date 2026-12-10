# Ensamble de las corridas de un experimento (una por primigenia):
#   1. 202106 (test): promedia las probabilidades de todas las corridas, mide la ganancia
#      (igual que ensamble_de_ensambles.R de wf-rare-tomasr) y la compara con cada corrida.
#   2. Produccion 202108: junta las predicciones de todas las corridas (10 primigenias x 10 semillas = 100),
#      las promedia y graba prediccion_202108.csv: numero_de_cliente, prob, de mayor a menor.
#
#   Rscript ensamble.R <carpeta del experimento> [carpeta datasets]
#
# Busca <carpeta>/*_s<semilla>/prob_202106_por_semilla.rds y prob_202108_por_semilla.rds.
# Deja todo en <carpeta>/ensamble/.
suppressPackageStartupMessages(library(data.table))

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1) stop("Uso: Rscript ensamble.R <carpeta experimento> [carpeta datasets]")
exp_dir  <- path.expand(args[1])
data_dir <- path.expand(if (length(args) >= 2) args[2] else "~/buckets/b1/datasets")
MES_TEST <- 202106
MES_PROD <- 202108

out <- file.path(exp_dir, "ensamble")
dir.create(out, showWarnings = FALSE)

dirs <- list.dirs(exp_dir, recursive = FALSE)
dirs <- dirs[grepl("_s[0-9]+$", dirs) & file.exists(file.path(dirs, "TERMINADO"))]
if (length(dirs) == 0) stop("No hay corridas terminadas en ", exp_dir)
semillas <- sub(".*_s([0-9]+)$", "\\1", dirs)
cat("Corridas:", length(dirs), "->", paste(semillas, collapse = ", "), "\n\n")

# ============================== 1. 202106 ==============================
cat("==================== 202106 (test) ====================\n")
# clientes de 202106 en el mismo orden que dfuture en el notebook
dfuture <- fread(file.path(data_dir, "competencia_02.csv"),
                 select = c("numero_de_cliente", "foto_mes", "clase_ternaria"))[foto_mes == MES_TEST]
setorder(dfuture, numero_de_cliente, foto_mes)
gan <- ifelse(dfuture$clase_ternaria == "BAJA+2", 1072500, -27500)

# misma cuenta que el notebook: maximo de la ganancia acumulada suavizada (ventana 1001)
medir <- function(prob) {
  acum  <- cumsum(gan[order(-prob)])
  suave <- frollmean(acum, n = 1001, align = "center", na.rm = TRUE)
  list(acum = acum, gan_max = max(suave, na.rm = TRUE), envios = which.max(suave))
}

probs <- sapply(dirs, function(d) {
  m <- readRDS(file.path(d, paste0("prob_", MES_TEST, "_por_semilla.rds")))
  if (nrow(m) != nrow(dfuture)) stop("Distinta cantidad de clientes en ", d)
  rowMeans(m)
})
med <- lapply(seq_along(dirs), function(i) medir(probs[, i]))

# control: tengo que reproducir la ganancia que informo cada corrida (si no, el orden no coincide)
for (i in seq_along(dirs)) {
  informada <- fread(file.path(dirs[i], "resumen.csv"))$ganancia_maxima
  if (abs(informada - med[[i]]$gan_max) > 1)
    stop("Semilla ", semillas[i], ": no reproduzco su ganancia (", informada, " vs ", med[[i]]$gan_max, ")")
}
cat("Control OK: reproduzco la ganancia informada por cada corrida\n\n")

prob_ens <- rowMeans(probs)
ens <- medir(prob_ens)

resumen <- rbind(
  data.table(modelo = paste0("s", semillas),
             ganancia_max_M = sapply(med, `[[`, "gan_max") / 1e6,
             envios = sapply(med, `[[`, "envios")),
  data.table(modelo = "ENSAMBLE", ganancia_max_M = ens$gan_max / 1e6, envios = ens$envios))
print(resumen)
g <- sapply(med, `[[`, "gan_max") / 1e6
cat(sprintf("\nCorridas individuales: media %.2f M | desvio %.2f M\nEnsamble: %.2f M con %d envios\n\n",
            mean(g), sd(g), ens$gan_max / 1e6, ens$envios))

# ganancia en cortes fijos: no depende de elegir el mejor corte mirando 202106
cortes <- seq(9000, 15000, by = 500)
indiv  <- sapply(med, function(m) m$acum[cortes]) / 1e6
tabla  <- data.table(envios = cortes, ensamble_M = ens$acum[cortes] / 1e6,
                     individual_media_M = rowMeans(indiv), individual_sd_M = apply(indiv, 1, sd))
print(tabla)

fwrite(resumen, file.path(out, "resumen_202106.csv"))
fwrite(tabla, file.path(out, "ganancia_cortes_fijos_202106.csv"))
fwrite(data.table(numero_de_cliente = dfuture$numero_de_cliente, prob = prob_ens)[order(-prob)],
       file.path(out, "prediccion_202106.csv"))
writeLines(sprintf("%.2f M con %d envios", ens$gan_max / 1e6, ens$envios), file.path(out, "ganancia_202106.txt"))

# ============================== 2. Produccion 202108 ==============================
arch_prod <- file.path(dirs, paste0("prob_", MES_PROD, "_por_semilla.rds"))
if (!all(file.exists(arch_prod))) {
  cat("\nProduccion: faltan", sum(!file.exists(arch_prod)), "archivos prob_", MES_PROD,
      "_por_semilla.rds (produccion apagada?). No armo el ensamble de", MES_PROD, "\n")
} else {
  cat("\n==================== Produccion", MES_PROD, "====================\n")
  lst <- lapply(arch_prod, readRDS)
  ids <- lst[[1]]$numero_de_cliente
  for (i in seq_along(lst)) {
    if (!identical(lst[[i]]$numero_de_cliente, ids)) stop("Clientes de ", MES_PROD, " distintos en ", dirs[i])
    if (!identical(as.integer(lst[[i]]$foto_mes), as.integer(MES_PROD))) stop("Mes distinto en ", dirs[i])
  }
  todas <- do.call(cbind, lapply(lst, `[[`, "prob"))
  cat("Predicciones promediadas:", ncol(todas), "(", length(lst), "primigenias x",
      paste(unique(sapply(lst, function(x) ncol(x$prob))), collapse = "/"), "semillas ) |", nrow(todas), "clientes\n")

  pred <- data.table(numero_de_cliente = ids, prob = rowMeans(todas))
  setorder(pred, -prob)
  fwrite(pred, file.path(out, paste0("prediccion_", MES_PROD, ".csv")))
  print(head(pred, 10))
  cat("\nEl corte de envios se elige a mano (ver cortes fijos de 202106 arriba).\n")
}
cat("\nArchivos en", out, "\n")
