# analisis: comparación de corridas y entrega

Corre en local (no en la VM), sobre las salidas ya bajadas. Todo en R (kernel `ir`, `data.table` + `plotly`); los notebooks se corren desde esta carpeta.

- `corridas.R`: la lógica. Detecta solas las corridas de cada carpeta de experimentos de la raíz (`<n>_<n>_*`): si la carpeta tiene primigenias adentro es una corrida (`3_0_bf_histmean`); si no, lo es cada subcarpeta (`1_0_wf-tomasr/`, `2_0_wf-epic/`). Lee los dos formatos de probabilidades (por semilla en 1_0, promedio en 2_0).
- `analisis_corridas.ipynb`: compara BF_nuevo, wf-rare (referencia) y todas las corridas en 202106. La sección "Punto de corte" mide la meseta de la curva, hace bootstrap del óptimo y prueba combinaciones de corridas (`COMBINACIONES`, por ranking). En el repo está **sin salidas** (con los gráficos pesa unos 47 MB): ver el README de la raíz.
- `entrega.ipynb`: arma `tomasroel.csv`, los ids del top `ENVIOS` de 202108 (CSV sin encabezado, un id por línea). Promedia por ranking los ensambles de `CORRIDAS`.
- `tomasroel.csv`: la entrega. `2_0_fe_historico` + `3_0_bf_histmean`, por ranking, 11.500 envíos.

La clase de 202106 se arma desde el dataset crudo (BAJA+2 = está en 202106 y en 202107 y no en 202108) y reproduce exacto las ganancias informadas por cada corrida. Se cachea en `cache/` (no está en el repo). Necesita los `.rds` y `prediccion_202108.csv` de las corridas, que tampoco están en el repo.
