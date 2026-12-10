# baseline: BF_nuevo con 6 primigenias

Baseline de la cátedra (`BF_nuevo.ipynb`, `config_nuevo.yaml`) corrido con las 6 primigenias del experimento colaborativo v3: 911341, 727777, 773777, 775777, 777737, 787777.

## Cómo se corrió

Desde el repo colaborativo (`DMEyF_Exp_Colaborativos`, rama `tomasr`), no desde este. Ahí están el script y los configs:

- `correr_semillas.sh`: corre `BF_nuevo.ipynb` una vez por primigenia, en secuencia, saltea las que ya tienen `resumen.csv` y comprime todo al final.
- `configs_tomasr/baseline_s<primigenia>.yaml`: copia de `config_nuevo.yaml`; cambian solo los directorios de la VM, `semilla_primigenia`, `exp_name` y `notify`.

En la VM:

```bash
cd ~/buckets/b1/DMEyF_Exp_Colaborativos
nohup ./correr_semillas.sh > correr_semillas.log 2>&1 &
```

Salida en `~/buckets/b1/exp/BF_nuevo_semillas/` y `BF_nuevo_semillas_outputs.tar.gz`. Tardó unas 9,5 h por primigenia.

Resumen del workflow: BO de 12 evaluaciones al azar sobre `num_iterations` (64-4096), `num_leaves` (16-2048) y `min_sum_hessian_in_leaf`, con AUC en un 30% al azar de los meses de train (hasta 202104); learning rate 0.005, `feature_fraction_bynode` 0.2; modelo final con 10 semillas, predice 202106. No predice 202108.

## Salidas

`BF_nuevo_semillas/resumen_6_semillas.csv`: una fila por primigenia (AUC, hiperparámetros, ganancia máxima y envíos). Por primigenia, en `BF_nuevo_s<primigenia>/`:

| Archivo | Contenido |
|---|---|
| `resumen.csv` | columnas, AUC de la BO y en 202106, mejores hiperparámetros, ganancia máxima y envíos |
| `BO_log.txt` | cada evaluación de la BO |
| `ganancia_por_envios.csv`, `tabla_referencia_cortes_fijos.csv` | ganancia en 202106 por corte |
| `feature_importance_promedio.csv`, `feature_importance_por_semilla.csv` | importancia de variables |
| `data_quality_correcciones.csv` | variables pasadas a NA por mes |
| `bitacora.txt`, `tiempos_*.csv`, `consola.log` | log y tiempos |
| `notebook_ejecutado.ipynb` | el notebook con todas sus salidas |

No están en el repo: `curva_ganancia.csv`, `prediccion_202106.csv` y los `.rds` de probabilidades.

`analisis_BF_nuevo.ipynb` analiza las 6 corridas. Resultado: media individual 492,0 M (desvío 5,2); ensamble de las 6, 499,3 M con 12.250 envíos (se calcula con `wf-rare-tomasr/ensamble_de_ensambles.R`).
