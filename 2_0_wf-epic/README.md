# 2_0_wf-epic: wf-epic de Gustavo, con y sin promedio histórico

`wf-epic.ipynb` se genera desde `DMEyF_Exp_Colaborativos/wf-epic/wf-epic.ipynb`; las celdas que no se tocaron son iguales y la parte de 202106 hace lo mismo que el original. `config-epic.yaml` es el config original, de referencia.

Respecto de wf-rare, epic entrena la BO con el 100% de train, el modelo final hasta 202104 (`train_final`), busca `min_sum_hessian_in_leaf` en escala log, usa `feature_fraction_bynode` 0.2, hace 8 + 10 evaluaciones y 128 semillas finales.

Cambios sobre el original:

- Config por `CONFIG_PATH`, primigenia por `SEMILLA_PRIMIGENIA`, carpeta `<exp>/<exp_name>/<exp_name>_s<primigenia>`.
- Undersampling sorteado sobre índices (mismas filas que el original, verificado; ahorra memoria).
- Solo se usa el mejor de la BO y no se graban los modelitos.
- Sección de **entrega**: entrena hasta 202106 y predice 202108 con las mismas 128 semillas.
- Opciones nuevas del config, por defecto igual a epic: `training.campos_eliminados` (se borran al leer), `etapa.FEhistlags_ordenes` (órdenes de lags), `mejoras.fe_intrames` (las 78 FE de 1_0) y `mejoras.fe_historico` (`_histmean`, igual que 1_0).
- Salida liviana (unos 3 MB por primigenia): `prob_202106.rds` y `prob_202108.rds` guardan solo el promedio del semillerio.

## Configs

Las 6 primigenias de wf-rare: 911341, 474533, 835927, 140773, 554293, 727777 (6 x 128 = 768 predicciones de 202108).

| Config | `exp_name` | Qué cambia | Columnas | Corrido |
|---|---|---|---|---|
| `e0_epic.yaml` | `2_0_epic` | `config-epic.yaml` con lags 1 y 2 (el 12 no funcionó) y sin `internet` | 757 | sí |
| `e1_fe_historico.yaml` | `2_0_fe_historico` | e0 + `fe_historico` | 908 | sí |
| `e2_fe_hist_intrames.yaml` | `2_0_fe_hist_intrames` | e0 + `fe_historico` + `fe_intrames` | 1376 | falló en la VM y no se reintentó por falta de tiempo; sin resultados |

## Cómo se corrió

```bash
cd ~/buckets/b1/competencia_2/2_0_wf-epic
nohup bash correr.sh configs/e0_epic.yaml configs/e1_fe_historico.yaml > correr.log 2>&1 &
```

`correr.sh` y `ensamble.R` son los de 1_0 (ver `1_0_wf-tomasr/README.md`), adaptados: `correr.sh` lee `exp_name` de la raíz del config y `entrega.activo`, y corre `wf-epic.ipynb`; `ensamble.R` lee los dos formatos de probabilidades. Si una corrida se corta, la BO retoma desde `BO_log.txt`.

Se corrió del 2026-12-07 al 2026-12-08, unas 2,5 h por primigenia. Las primeras iteraciones fueron lentas porque `gnome-remote-desktop` ocupaba un núcleo y LightGBM usa todos (`num_threads: 0`); se cerró el escritorio remoto.

Salida en `~/buckets/b1/exp/<exp_name>/` y `<exp_name>_outputs.tar.gz`.

## Salidas (`2_0_<experimento>/`)

- `resumen_primigenias.csv`: una fila por primigenia; al final, `learning_rate` y `auc_BO`.
- `ensamble.log` y `ensamble/` (`ganancia_202106.txt`, `resumen_202106.csv`, `ganancia_cortes_fijos_202106.csv`), como en 1_0.
- `<exp_name>_s<primigenia>/`: el config usado, `corrida.txt`, `TERMINADO`, `resumen.csv`, `BO_log.txt`, `ganancia_por_envios.csv`, `tabla_referencia_cortes_fijos.csv` (también tiene las estadísticas por semilla), `feature_importance_promedio.csv`, `data_quality_correcciones.csv`, `bitacora.txt`, `tiempos_*.csv`, `consola.log`, `notebook_ejecutado.ipynb`.

No están en el repo: `prob_202106.rds`, `prob_202108.rds`, `ensamble/prediccion_202106.csv` y `ensamble/prediccion_202108.csv`.

## Resultados en 202106

| Experimento | Media individual | Ensamble |
|---|---|---|
| wf-rare (referencia, mismas primigenias) | 492,0 M | 501,1 M |
| `2_0_epic` | 503,8 M (desvío 3,5) | 503,2 M (11.220 envíos) |
| `2_0_fe_historico` | 505,4 M (desvío 4,0) | **510,1 M** (13.330 envíos) |

`2_0_fe_historico` es una de las dos corridas de la entrega (ver `analisis/`).
