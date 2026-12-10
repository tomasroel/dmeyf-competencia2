# 3_0_bf_histmean: BF_nuevo + promedio histórico, con predicción de 202108

`BF_histmean.ipynb` es una copia de `DMEyF_Exp_Colaborativos/BF_nuevo.ipynb`; las celdas que no se tocaron son iguales. Cambios:

- `mejoras.fe_historico`: `<variable>_histmean`, igual que 1_0 y 2_0.
- `training.campos_eliminados`: se borra `internet` al leer.
- BO: `init_design_size` = `bayesian.init` (10 evaluaciones al azar; BF_nuevo hace 12).
- Por cada semilla final, además del modelo de 202106 (entrena hasta 202104), entrena el de **producción** (hasta 202106) y predice 202108.
- Graba salidas parciales después de cada semilla, para poder cortar la corrida y usar lo que haya. No calcula importancia de variables.

`config_bf_histmean_s773777.yaml`: copia de `configs_tomasr/baseline_s773777.yaml` (la corrida de BF_nuevo con esa primigenia); cambian `exp`, `exp_name`, `init`, `campos_eliminados`, `mejoras` y `produccion`. Una sola primigenia (773777), 10 semillas finales, 908 columnas.

## Cómo se corrió

Sin script: una sola corrida, lanzada a mano en la VM con el config por `CONFIG_PATH`. El comando exacto no quedó registrado; uno equivalente:

```bash
cd ~/buckets/b1/competencia_2/3_0_bf_histmean
CONFIG_PATH=config_bf_histmean_s773777.yaml nohup papermill BF_histmean.ipynb \
  ~/buckets/b1/exp/3_0_bf_histmean/3_0_bf_histmean_s773777/notebook_ejecutado.ipynb -k ir > consola.log 2>&1 &
```

Corrió el 2026-12-09: 57 min de BO y 4 h 10 min para las 10 semillas (unos 25 min cada una, test y producción). Salida en `~/buckets/b1/exp/3_0_bf_histmean/3_0_bf_histmean_s773777/`.

## Salidas (`3_0_bf_histmean_s773777/`)

| Archivo | Contenido |
|---|---|
| `resumen.csv` | columnas, AUC de la BO y en 202106, hiperparámetros, ganancia máxima y envíos |
| `parcial_202106.csv` | ganancia del ensamble con las primeras 1, 2, ..., 10 semillas (máxima y a 11.000, 12.000 y 13.000 envíos) |
| `BO_log.txt` | cada evaluación de la BO |
| `ganancia_por_envios.csv`, `tabla_referencia_cortes_fijos.csv` | ganancia en 202106 por corte |
| `data_quality_correcciones.csv`, `bitacora.txt`, `tiempos_*.csv` | data quality, log y tiempos |
| `notebook_ejecutado.ipynb` | el notebook con todas sus salidas |

No están en el repo: `prediccion_202106.csv`, `prediccion_202108.csv`, `curva_ganancia.csv` y los `.rds` (`prob_202106_por_semilla.rds`, `prob_202106_parcial.rds`, `prob_202108_parcial.rds`).

Resultado: 511,0 M con 12.145 envíos (ensamble de las 10 semillas). Para comparar, BF_nuevo con la misma primigenia dio 501,3 M.

## Ensamble final

`ensamble_final.R` junta varias `prediccion_202108.csv` promediando **rankings**, no probabilidades (BF y epic tienen escalas distintas), y graba un CSV por corte:

```bash
Rscript ensamble_final.R <salida> <pred1.csv> <pred2.csv> [...]
# pesos y cortes opcionales: PESOS=0.5,0.5 CORTES=11000,11500,12000
```

La entrega final se terminó armando con `analisis/entrega.ipynb`, con la misma lógica.
