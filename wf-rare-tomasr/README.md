# wf-rare-tomasr: réplica de wf-rare con 6 primigenias

Réplica del wf-rare de Gustavo, sin cambios de modelado. Es la **referencia** contra la que se comparan los experimentos. No se modifica: es el registro de lo que se corrió.

- `wf-rare.ipynb`: igual al original salvo una línea (`yaml_parametros` sale de `CONFIG_PATH`).
- `configs/rare_s<primigenia>.yaml`: igual a `config-rare.yaml` salvo rutas, primigenia, `exp_name` y `notify`.
- Primigenias: 911341, 474533, 835927, 140773, 554293, 727777.

Resumen del workflow: BO de 8 + 4 evaluaciones sobre `learning_rate` (0.1-1.5) y `min_sum_hessian_in_leaf` (1-100), con ganancia suavizada en 202104; modelos de 32 árboles de 32 hojas, semillerio de 32 y `kmaldicion` 3; modelo final de 64 semillas, predice 202106. No predice 202108.

Problemas conocidos del original, dejados a propósito: el modelo final entrena hasta 202102 (`train_final` no se usa), `hp_conversion` no tiene efecto, la BO entrena con el 70% y `auc_validacion_BO` es en realidad ganancia.

## Cómo se corrió

```bash
cd ~/buckets/b1/competencia_2/wf-rare-tomasr
nohup bash correr_rare.sh > correr_rare.log 2>&1 &
```

`correr_rare.sh` descarga el dataset si falta, corre las 6 primigenias en secuencia (`papermill` con `CONFIG_PATH`), saltea las que ya tienen `resumen.csv`, arma el ensamble con `ensamble_de_ensambles.R` y comprime. Salida en `~/buckets/b1/exp/wf_rare_semillas/` y `wf_rare_semillas_outputs.tar.gz`. Tardó unos 70 min por primigenia.

`ensamble_de_ensambles.R` promedia las probabilidades de las corridas y mide la ganancia en 202106. Sirve también para BF_nuevo:

```bash
Rscript ensamble_de_ensambles.R <carpeta corridas> <carpeta datasets>
```

## Salidas (`wf_rare_semillas/`)

- `resumen_6_semillas.csv`: una fila por primigenia.
- `ensamble_de_ensambles/`: `resumen.csv` (ganancia de cada primigenia y del ensamble) y `ganancia_cortes_fijos.csv` (ensamble vs media individual por corte).
- `wf_rare_s<primigenia>/`: los mismos archivos que BF_nuevo (ver `baseline/README.md`): `resumen.csv`, `BO_log.txt`, `ganancia_por_envios.csv`, `tabla_referencia_cortes_fijos.csv`, `feature_importance_promedio.csv`, `data_quality_correcciones.csv`, `bitacora.txt`, `tiempos_*.csv`, `consola.log`, `notebook_ejecutado.ipynb`.

No están en el repo: `prob_202106_por_semilla.rds`, `curva_ganancia.csv`, `prediccion_202106.csv`, `feature_importance_por_semilla.csv`.

Resultado: media individual 492,0 M (desvío 4,5); ensamble 501,1 M con 11.846 envíos.
