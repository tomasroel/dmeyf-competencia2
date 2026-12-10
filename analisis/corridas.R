# Carga y medición de corridas para analisis_corridas.ipynb (se hace source desde analisis/).
#
# Una corrida es un experimento con varias primigenias (BF_nuevo, wf-rare o una carpeta de 1_0_wf-tomasr o 2_0_wf-epic).
# Cada primigenia aporta el promedio de su semillerio final en 202106: rowMeans de prob_202106_por_semilla.rds
# (wf-rare y 1_0) o $prob de prob_202106.rds (2_0, que ya guarda solo el promedio).
# El ensamble de una corrida es el promedio de esos promedios, igual que ensamble_de_ensambles.R y ensamble.R.
suppressPackageStartupMessages({
  library(data.table)
  library(plotly)
})

RAIZ   <- normalizePath("..")
CACHE  <- file.path(RAIZ, "analisis", "cache")
CRUDO  <- file.path(dirname(RAIZ), "experimentos_colaborativos", "repo_experimentos", "data", "competencia_02_crudo.csv.gz")

MES         <- 202106
GAN_ACIERTO <- 1072500
GAN_ERROR   <- -27500
VENTANA     <- 1001                       # suavizado de la ganancia acumulada, igual que los workflows
CORTES      <- seq(9000, 15000, by = 500)

# Corridas que no están en 1_0_wf-tomasr ni en 2_0_wf-epic. Las de esas carpetas se descubren solas.
CORRIDAS_FIJAS <- c(
  "BF_nuevo" = file.path(RAIZ, "baseline", "BF_nuevo_semillas"),
  "wf-rare"  = file.path(RAIZ, "wf-rare-tomasr", "wf_rare_semillas")
)
# Carpetas de experimentos: las de la raíz que empiezan con <n>_<n>_ (1_0_wf-tomasr, 2_0_wf-epic, 3_0_bf_histmean...).
# Una carpeta con primigenias adentro es una corrida (3_0_bf_histmean); si no, cada subcarpeta con primigenias lo es (1_0, 2_0).
CARPETAS_EXP <- list.dirs(RAIZ, recursive = FALSE)
CARPETAS_EXP <- CARPETAS_EXP[grepl("^[0-9]+_[0-9]+_", basename(CARPETAS_EXP))]

# Color y símbolo fijos por corrida: una corrida nueva no repinta a las anteriores.
# BF_nuevo en gris (baseline viejo), wf-rare en azul (referencia), las de 1_0 en el orden de los configs.
.PALETA   <- c("#f47230", "#00b894", "#f2a600", "#ee7fac", "#008a17", "#6a4ce2", "#ec4647")
.SIMBOLOS <- c("circle", "square", "diamond", "triangle-up", "triangle-down", "cross", "x", "pentagon", "hexagon")
.ORDEN    <- c("BF_nuevo", "wf-rare", "1_0_fe_historico", "1_0_fe_intrames", "1_0_meses_rotos", "1_0_pesos_meses", "2_0_epic", "2_0_fe_historico", "3_0_bf_histmean")
.FIJOS    <- c("BF_nuevo" = "#8c8c8c", "wf-rare" = "#257de0")


# ---------------------------------------------------------------- descubrimiento

# Subcarpetas *_s<semilla> con resumen.csv y un .rds de 202106 (cualquiera de los dos formatos). Vector con nombres = semilla.
primigenias_terminadas <- function(carpeta) {
  d <- list.dirs(carpeta, recursive = FALSE)
  d <- d[grepl("_s[0-9]+$", d) & file.exists(file.path(d, "resumen.csv")) &
         (file.exists(file.path(d, "prob_202106_por_semilla.rds")) | file.exists(file.path(d, "prob_202106.rds")))]
  setNames(d, sub(".*_s([0-9]+)$", "\\1", d))
}

# BF_nuevo, wf-rare y cada corrida de las carpetas de experimentos con al menos una primigenia terminada.
descubrir_corridas <- function() {
  out <- CORRIDAS_FIJAS[dir.exists(CORRIDAS_FIJAS)]
  for (carpeta in sort(CARPETAS_EXP)) {
    if (length(primigenias_terminadas(carpeta))) { out[basename(carpeta)] <- carpeta; next }
    for (d in sort(list.dirs(carpeta, recursive = FALSE)))
      if (length(primigenias_terminadas(d))) out[basename(d)] <- d
  }
  out
}

estilos <- function(nombres) {
  orden <- c(.ORDEN, sort(setdiff(nombres, .ORDEN)))
  libres <- .PALETA
  out <- list()
  for (i in seq_along(orden)) {
    n <- orden[i]
    if (n %in% names(.FIJOS)) color <- .FIJOS[[n]]
    else if (length(libres)) { color <- libres[1]; libres <- libres[-1] }
    else color <- "#555555"
    if (n %in% nombres) out[[n]] <- list(color = color, simbolo = .SIMBOLOS[(i - 1) %% length(.SIMBOLOS) + 1])
  }
  out
}


# ---------------------------------------------------------------- datos

# Ganancia de contactar a cada cliente de 202106, ordenados por numero_de_cliente (el orden de los .rds).
# No hay competencia_02.csv con la clase en local: BAJA+2 se arma con el crudo, que llega a 202108.
# BAJA+2 en 202106 = está en 202106 y en 202107, y no está en 202108.
ganancia_por_cliente <- function() {
  cache <- file.path(CACHE, "ganancia_202106.rds")
  if (file.exists(cache)) return(readRDS(cache))
  dt <- fread(CRUDO, select = c("numero_de_cliente", "foto_mes"))
  d6 <- sort(unique(dt[foto_mes == 202106, numero_de_cliente]))
  baja2 <- d6 %in% dt[foto_mes == 202107, numero_de_cliente] & !(d6 %in% dt[foto_mes == 202108, numero_de_cliente])
  out <- data.table(numero_de_cliente = d6, baja2 = baja2, gan = ifelse(baja2, GAN_ACIERTO, GAN_ERROR))
  dir.create(CACHE, showWarnings = FALSE, recursive = TRUE)
  saveRDS(out, cache)
  out
}

# Matriz clientes x primigenias con el promedio del semillerio de cada una; attr "n_semillas" con las finales.
probs_corrida <- function(carpeta) {
  prims <- primigenias_terminadas(carpeta)
  n_sem <- integer(0)
  m <- sapply(names(prims), function(s) {
    f <- file.path(prims[[s]], "prob_202106.rds")
    if (file.exists(f)) {               # 2_0: promedio ya hecho
      x <- readRDS(f)
      n_sem[s] <<- x$n_semillas
      return(x$prob)
    }
    x <- readRDS(file.path(prims[[s]], "prob_202106_por_semilla.rds"))
    n_sem[s] <<- ncol(x)
    rowMeans(x)
  })
  attr(m, "n_semillas") <- n_sem
  m
}

resumen_primigenias <- function(nombre, carpeta) {
  prims <- primigenias_terminadas(carpeta)
  rbindlist(lapply(names(prims), function(s) {
    d <- prims[[s]]
    r <- fread(file.path(d, "resumen.csv"))
    ft <- file.path(d, "tiempos_ejecucion.csv")
    minutos <- if (file.exists(ft)) fread(ft)[etapa == "TOTAL", minutos] else NA_real_
    data.table(corrida = nombre, semilla = s, columnas = r$columnas, auc_202106 = r$auc_202106,
               num_iterations = r$num_iterations, num_leaves = r$num_leaves,
               min_sum_hessian_in_leaf = r$min_sum_hessian_in_leaf,
               ganancia_informada = r$ganancia_maxima, envios_informados = r$envios_en_el_maximo,
               minutos_total = if (length(minutos)) minutos else NA_real_)
  }))
}


# ---------------------------------------------------------------- medición

# Misma cuenta que los workflows: máximo de la ganancia acumulada suavizada (ventana 1001, centrada).
medir <- function(prob, gan) {
  acum  <- cumsum(gan[order(-prob)])
  suave <- frollmean(acum, n = VENTANA, align = "center", na.rm = TRUE)
  i <- which.max(suave)
  list(acum = acum, suave = suave, ganancia_max = suave[i], envios = i)
}

# Ganancia máxima del ensamble de k primigenias, k = 1..N, sobre hasta max_combos subconjuntos al azar.
ganancia_subconjuntos <- function(probs, gan, max_combos = 30, seed = 0) {
  set.seed(seed)
  cols <- colnames(probs)
  rbindlist(lapply(seq_along(cols), function(k) {
    todos <- combn(cols, k, simplify = FALSE)
    if (length(todos) > max_combos) todos <- todos[sample(length(todos), max_combos)]
    rbindlist(lapply(todos, function(cc) {
      m <- medir(rowMeans(probs[, cc, drop = FALSE]), gan)
      data.table(k = k, ganancia_max = m$ganancia_max, envios = m$envios)
    }))
  }))
}
