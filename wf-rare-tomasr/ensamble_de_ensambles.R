# Ensamble de ensambles: promedia las probabilidades de 202106 de las corridas de cada primigenia
# (cada una ya es el promedio de su semillerio final) y mide la ganancia en 202106.
#
#   Rscript ensamble_de_ensambles.R <carpeta con las corridas> [carpeta datasets]
#
# Sirve para wf-rare y para BF_nuevo: busca <carpeta>/*_s<semilla>/prob_202106_por_semilla.rds
suppressPackageStartupMessages(library(data.table))

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1) stop("Uso: Rscript ensamble_de_ensambles.R <carpeta corridas> [carpeta datasets]")
exp_dir  <- path.expand(args[1])
data_dir <- path.expand(if (length(args) >= 2) args[2] else "~/buckets/b1/datasets")
MES <- 202106

dirs <- list.dirs(exp_dir, recursive = FALSE)
dirs <- dirs[grepl("_s[0-9]+$", dirs) & file.exists(file.path(dirs, "prob_202106_por_semilla.rds")) &
             file.exists(file.path(dirs, "resumen.csv"))]
if (length(dirs) == 0) stop("No hay corridas terminadas en ", exp_dir)
semillas <- sub(".*_s([0-9]+)$", "\\1", dirs)
cat("Corridas:", length(dirs), "->", paste(semillas, collapse = ", "), "\n")

# clientes de 202106 en el mismo orden que dfuture en el notebook
dfuture <- fread(file.path(data_dir, "competencia_02.csv"),
                 select = c("numero_de_cliente", "foto_mes", "clase_ternaria"))[foto_mes == MES]
setorder(dfuture, numero_de_cliente, foto_mes)
gan <- ifelse(dfuture$clase_ternaria == "BAJA+2", 1072500, -27500)

# misma cuenta que el notebook: maximo de la ganancia acumulada suavizada (ventana 1001)
medir <- function(prob) {
  acum  <- cumsum(gan[order(-prob)])
  suave <- frollmean(acum, n = 1001, align = "center", na.rm = TRUE)
  list(acum = acum, gan_max = max(suave, na.rm = TRUE), envios = which.max(suave))
}

probs <- sapply(dirs, function(d) {
  m <- readRDS(file.path(d, "prob_202106_por_semilla.rds"))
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
  data.table(modelo = "ENSAMBLE_DE_ENSAMBLES", ganancia_max_M = ens$gan_max / 1e6, envios = ens$envios))
print(resumen)
g <- sapply(med, `[[`, "gan_max") / 1e6
cat(sprintf("\nCorridas individuales: media %.2f M | desvio %.2f M\nEnsamble de ensambles: %.2f M con %d envios\n\n",
            mean(g), sd(g), ens$gan_max / 1e6, ens$envios))

# ganancia en cortes fijos: no depende de elegir el mejor corte mirando 202106
cortes <- seq(9000, 15000, by = 500)
indiv  <- sapply(med, function(m) m$acum[cortes]) / 1e6
tabla  <- data.table(envios = cortes, ensamble_M = ens$acum[cortes] / 1e6,
                     individual_media_M = rowMeans(indiv), individual_sd_M = apply(indiv, 1, sd))
print(tabla)

out <- file.path(exp_dir, "ensamble_de_ensambles")
dir.create(out, showWarnings = FALSE)
fwrite(resumen, file.path(out, "resumen.csv"))
fwrite(tabla, file.path(out, "ganancia_cortes_fijos.csv"))
fwrite(data.table(numero_de_cliente = dfuture$numero_de_cliente, prob = prob_ens)[order(-prob)],
       file.path(out, "prediccion_202106.csv"))
cat("\nArchivos en", out, "\n")
