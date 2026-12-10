# 1_0_wf-tomasr: wf-rare con mejoras, una por experimento

`wf-tomasr.ipynb` se generó desde `wf-rare.ipynb`; las celdas que no se tocaron son iguales. Con todas las mejoras apagadas, la parte de 202106 corre igual que wf-rare. Se agregan:

- **Mejoras** que se prenden en `mejoras:` del config:
  - `fe_historico`: `<variable>_histmean`, promedio del cliente desde su primer mes hasta el actual, sin NA.
  - `fe_intrames`: 78 variables nuevas dentro del mes (de `fe_seleccionadas_produccion.R`), antes de los lags.
  - `meses_rotos`: meses que salen de todos los entrenamientos; con `lags_afectados: na` pasan a NA los lags/deltas que vienen de ellos.
  - `pesos_meses`: peso por mes, exponencial invertido (vida media 6, media 1).
- **Producción** (`produccion:`): entrena hasta 202106 con los hiperparámetros de la BO y predice 202108 con las primeras 10 semillas finales.

## Configs

Un config por experimento, con las 10 primigenias en `training.primigenias`: 911341, 474533, 835927, 140773, 554293, 727777, 773777, 775777, 777737, 787777.

| Config | Mejora | Corrido |
|---|---|---|
| `c0_base.yaml` | ninguna (= wf-rare) | no: la referencia es wf-rare |
| `c1_fe_historico.yaml` | `fe_historico` | sí → `1_0_fe_historico/` |
| `c2_fe_intrames.yaml` | `fe_intrames` | sí → `1_0_fe_intrames/` |
| `c3_meses_rotos.yaml` | `meses_rotos` | se cortó a mitad de corrida porque daba muy mal; sin resultados |
| `c4_pesos_meses.yaml` | `pesos_meses` | sí → `1_0_pesos_meses/` |

## Cómo se corrió

```bash
cd ~/buckets/b1/competencia_2/1_0_wf-tomasr
nohup bash correr.sh configs/c1_fe_historico.yaml > correr_c1.log 2>&1 &
```

Se corrieron de a uno (cada corrida usa casi toda la RAM y los núcleos), del 2026-12-04 al 2026-12-07. `correr.sh <config> [<config> ...]`, con varios configs, los corre en secuencia:

1. Descarga y descomprime el dataset si falta.
2. Por cada primigenia del config corre `wf-tomasr.ipynb` con `papermill` (pasa `CONFIG_PATH` y `SEMILLA_PRIMIGENIA`). Saltea las que tienen `TERMINADO`: si se corta, se relanza el mismo comando.
3. Corre `ensamble.R` y comprime todo en `<exp_name>_outputs.tar.gz`.
4. Avisa por ntfy cuando falla una corrida y cuando el ensamble está listo (el notebook avisa además la ganancia de cada corrida).

Salida en `~/buckets/b1/exp/<exp_name>/`. Tiempo por primigenia: unos 95 min (`fe_historico`), 125 min (`fe_intrames`) y 75 min (`pesos_meses`).

`ensamble.R <carpeta exp> [datasets]` puede correrse solo: mide en 202106 el ensamble de todas las corridas y promedia las 100 predicciones de 202108 (10 primigenias x 10 semillas).

## Salidas (`1_0_<experimento>/`)

- `resumen_primigenias.csv`: una fila por primigenia (columnas, hiperparámetros, AUC, ganancia máxima y envíos).
- `ensamble.log`: salida de `ensamble.R`.
- `ensamble/`: `ganancia_202106.txt` (ganancia del ensamble), `resumen_202106.csv` (cada primigenia y el ensamble), `ganancia_cortes_fijos_202106.csv` (ensamble vs media individual por corte). `prediccion_202106.csv` y `prediccion_202108.csv` (la que se sube a Kaggle) no están en el repo.
- `<exp_name>_s<primigenia>/`: el config usado, `corrida.txt` (config, primigenia, fecha), `TERMINADO`, y los archivos de wf-rare (`resumen.csv`, `BO_log.txt`, `ganancia_por_envios.csv`, `tabla_referencia_cortes_fijos.csv`, `feature_importance_promedio.csv`, `data_quality_correcciones.csv`, `bitacora.txt`, `tiempos_*.csv`, `consola.log`, `notebook_ejecutado.ipynb`).

No están en el repo: `prob_202106_por_semilla.rds`, `prob_202108_por_semilla.rds`, `prediccion_202108.csv`, `curva_ganancia.csv`, `feature_importance_por_semilla.csv`.

## Resultados en 202106

| Experimento | Media individual | Ensamble |
|---|---|---|
| wf-rare (referencia, 6 primigenias) | 492,0 M | 501,1 M |
| `fe_historico` | 495,5 M (desvío 3,4) | **505,7 M** (13.585 envíos) |
| `fe_intrames` | 493,3 M (desvío 2,7) | 494,8 M (11.671 envíos) |
| `pesos_meses` | 475,1 M (desvío 2,1) | 477,1 M (11.314 envíos) |

Solo `fe_historico` mejoró, y es la mejora que pasó a 2_0 y 3_0. `meses_rotos` se cortó antes de terminar porque daba muy mal.
