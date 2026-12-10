# Competencia 2 - DMEyF 2026

Trabajo propio para la segunda competencia de Data Mining en Economía y Finanzas (Maestría, UBA): predecir **BAJA+2** en clientes premium de un banco.

- Se entrena con clase binaria: BAJA+1 y BAJA+2 = 1, CONTINUA = 0.
- Ganancia: BAJA+2 contactado = +1.072.500; cualquier otro contactado = -27.500. Se envía el top-N por probabilidad.
- 202106 es el mes de test (tiene clase); 202108 es el de la entrega en Kaggle.

Todo el modelado es en **R** (LightGBM + mlrMBO). Los workflows parten de los de la cátedra (Gustavo Denicolay, repo colaborativo `germandasr/DMEyF_Exp_Colaborativos`).

## Estructura

Cada carpeta tiene su README con cómo se corrió en la VM y qué salidas dejó.

| Carpeta | Qué es | Workflow |
|---|---|---|
| [`baseline/`](baseline/) | BF_nuevo, 6 primigenias | `BF_nuevo.ipynb` del colaborativo |
| [`wf-rare-tomasr/`](wf-rare-tomasr/) | réplica de wf-rare, 6 primigenias (referencia) | `wf-rare.ipynb` |
| [`1_0_wf-tomasr/`](1_0_wf-tomasr/) | wf-rare + una mejora por experimento, 10 primigenias | `wf-tomasr.ipynb` |
| [`2_0_wf-epic/`](2_0_wf-epic/) | wf-epic, con y sin promedio histórico, 6 primigenias | `wf-epic.ipynb` |
| [`3_0_bf_histmean/`](3_0_bf_histmean/) | BF_nuevo + promedio histórico, 1 primigenia | `BF_histmean.ipynb` |
| [`analisis/`](analisis/) | comparación de corridas, punto de corte y CSV de la entrega | `analisis_corridas.ipynb`, `entrega.ipynb` |
| `contexto/` | material de la cátedra y resumen de la competencia 1 | |

## Resultados en 202106

Ganancia máxima de la curva suavizada (ventana 1001). Es optimista porque el corte se elige mirando 202106; en cada `ensamble/ganancia_cortes_fijos_202106.csv` están también los cortes fijos.

| Experimento | Primigenias | Media individual | Ensamble |
|---|---|---|---|
| BF_nuevo (`baseline/`) | 6 | 492,0 M (desvío 5,2) | 499,3 M (12.250 envíos) |
| wf-rare (`wf-rare-tomasr/`) | 6 | 492,0 M (desvío 4,5) | 501,1 M (11.846 envíos) |
| 1_0 `fe_historico` | 10 | 495,5 M (desvío 3,4) | 505,7 M (13.585 envíos) |
| 1_0 `fe_intrames` | 10 | 493,3 M (desvío 2,7) | 494,8 M (11.671 envíos) |
| 1_0 `pesos_meses` | 10 | 475,1 M (desvío 2,1) | 477,1 M (11.314 envíos) |
| 2_0 `epic` | 6 | 503,8 M (desvío 3,5) | 503,2 M (11.220 envíos) |
| 2_0 `fe_historico` | 6 | 505,4 M (desvío 4,0) | **510,1 M** (13.330 envíos) |
| 3_0 `bf_histmean` | 1 (10 semillas) | | 511,0 M (12.145 envíos) |

La entrega (`analisis/tomasroel.csv`) ensambla por ranking `2_0_fe_historico` y `3_0_bf_histmean`, con 11.500 envíos.

## Cómo se corre

Se edita en local. La VM de Google Cloud es solo para correr: los archivos se suben a mano al bucket (`~/buckets/b1/`), se lanza con `nohup` y se baja la salida (cada script deja un `.tar.gz` para descargar).

- Datos en la VM: `~/buckets/b1/datasets/` (el script descarga `competencia_02_crudo.csv.gz` si no está).
- Salidas en la VM: `~/buckets/b1/exp/<experimento>/`.
- Avisos por ntfy cuando termina cada corrida.
- No se modifican los archivos del bucket mientras hay una corrida.

## Qué no está en el repo

Por peso o porque no se pueden subir (ver `.gitignore`), quedan solo en la compu:

- Datasets (`competencia_02*.csv`, `*.csv.gz`).
- Probabilidades por semilla y por cliente (`*.rds`): hacen falta para rearmar los ensambles.
- `curva_ganancia.csv`, `prediccion_202106.csv`, `prediccion_202108.csv`, `feature_importance_por_semilla.csv`, `*.tar.gz`.
- `analisis/cache/`.

`analisis/analisis_corridas.ipynb` se sube **sin salidas** (con los gráficos pesa unos 47 MB). Lo hace un filtro de git declarado en `.gitattributes`; en un clon nuevo hay que definirlo antes de hacer `git add` de ese notebook:

```bash
git config filter.nbstrip.clean 'jq --indent 1 "(.cells[] | select(.cell_type == \"code\") | .outputs) = [] | (.cells[] | select(.cell_type == \"code\") | .execution_count) = null"'
git config filter.nbstrip.smudge cat
git config filter.nbstrip.required true
```

`.venv` / `requirements.txt`: Python, solo para análisis.
