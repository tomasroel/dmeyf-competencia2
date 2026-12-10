#!/usr/bin/env bash
# =============================================================================
# Corre wf-tomasr.ipynb una vez por primigenia (las de training.primigenias del config),
# en secuencia, y al final arma los ensambles (202106 y produccion 202108).
#
#   nohup bash correr.sh configs/c1_fe_historico.yaml > correr_c1.log 2>&1 &
#   nohup bash correr.sh configs/c1_fe_historico.yaml configs/c2_fe_intrames.yaml > correr.log 2>&1 &
#
# Cada config deja todo en <exp>/<exp_name>/ (una carpeta <exp_name>_s<primigenia> por corrida y
# ensamble/) y un <exp_name>_outputs.tar.gz al lado.
# Si se corta: volver a lanzar el mismo comando. Saltea las corridas que tienen el archivo TERMINADO.
# =============================================================================
set -uo pipefail
cd "$(dirname "$0")"

[ $# -ge 1 ] || { echo "Uso: bash correr.sh <config.yaml> [<config.yaml> ...]"; exit 1; }

DATASETS="${DATASETS:-$HOME/buckets/b1/datasets}"   # se puede pisar con la variable de entorno
URL="https://storage.googleapis.com/open-courses/dmeyf2026-9c6f/competencia_02_crudo.csv.gz"
mkdir -p "$DATASETS"

# ---- dataset: el notebook busca competencia_02.csv o competencia_02_crudo.csv (sin comprimir) ----
if [ ! -f "$DATASETS/competencia_02.csv" ] && [ ! -f "$DATASETS/competencia_02_crudo.csv" ]; then
  if [ ! -f "$DATASETS/competencia_02_crudo.csv.gz" ]; then
    echo "$(date '+%F %T') Descargando dataset..."
    wget -q -O "$DATASETS/competencia_02_crudo.csv.gz" "$URL" || { echo "No pude descargar el dataset"; exit 1; }
  fi
  echo "$(date '+%F %T') Descomprimiendo dataset..."
  gunzip -k "$DATASETS/competencia_02_crudo.csv.gz" || { echo "No pude descomprimir el dataset"; exit 1; }
fi

# lee un campo del config (sin evaluar los !expr)
leer() { Rscript -e "x <- yaml::read_yaml('$1', eval.expr = FALSE); cat($2)" 2>/dev/null; }

notificar() { [ -n "$NOTIFY" ] && curl -s -o /dev/null -d "$1" "$NOTIFY"; true; }

for cfg_rel in "$@"; do
  cfg="$(realpath "$cfg_rel")" || { echo "No existe $cfg_rel"; continue; }
  nombre="$(basename "$cfg" .yaml)"
  EXP_NAME="$(leer "$cfg" 'x$bayesian$exp_name')"
  EXP_ROOT="$(leer "$cfg" 'x$directorios$exp')"; EXP_ROOT="${EXP_ROOT/#\~/$HOME}"
  NOTIFY="$(leer "$cfg" 'x$notify')"
  read -r -a SEMILLAS <<< "$(leer "$cfg" 'x$training$primigenias')"
  PROD="$(leer "$cfg" 'isTRUE(x$produccion$activo)')"
  N=${#SEMILLAS[@]}
  [ -n "$EXP_NAME" ] && [ "$N" -gt 0 ] || { echo "No pude leer exp_name/primigenias de $cfg"; continue; }

  EXP="$EXP_ROOT/$EXP_NAME"
  mkdir -p "$EXP"
  echo "$(date '+%F %T') ==== $nombre -> $EXP ($N primigenias: ${SEMILLAS[*]}) ===="

  k=0
  for sem in "${SEMILLAS[@]}"; do
    k=$((k + 1))
    dir="$EXP/${EXP_NAME}_s${sem}"
    mkdir -p "$dir"
    if [ -f "$dir/TERMINADO" ]; then
      echo "$(date '+%F %T') $nombre prim $sem ($k/$N) ya terminada, la salteo"
      continue
    fi

    echo "$(date '+%F %T') $nombre prim $sem ($k/$N): arranca"
    export CONFIG_PATH="$cfg" SEMILLA_PRIMIGENIA="$sem" PRIMIGENIA_IDX="$k" PRIMIGENIA_TOTAL="$N"
    if command -v papermill >/dev/null 2>&1; then
      # papermill graba el notebook despues de cada celda: se puede abrir mientras corre
      papermill wf-tomasr.ipynb "$dir/notebook_ejecutado.ipynb" -k ir \
        --log-output --request-save-on-cell-execute > "$dir/consola.log" 2>&1
    else
      jupyter nbconvert --to notebook --execute wf-tomasr.ipynb \
        --ExecutePreprocessor.timeout=-1 --ExecutePreprocessor.kernel_name=ir \
        --output-dir "$dir" --output notebook_ejecutado > "$dir/consola.log" 2>&1
    fi

    if [ -f "$dir/TERMINADO" ]; then
      echo "$(date '+%F %T') $nombre prim $sem ($k/$N): OK"
    else
      echo "$(date '+%F %T') $nombre prim $sem ($k/$N): FALLO (ver $dir/consola.log)"
      notificar "FALLO $nombre | prim $sem ($k/$N) | ver consola.log"
    fi
  done

  # ---- resumen: una fila por primigenia ----
  out="$EXP/resumen_primigenias.csv"
  rm -f "$out"
  for sem in "${SEMILLAS[@]}"; do
    f="$EXP/${EXP_NAME}_s${sem}/resumen.csv"
    [ -f "$f" ] || continue
    [ -f "$out" ] || echo "semilla_primigenia_dir,$(head -1 "$f")" > "$out"
    echo "${sem},$(sed -n 2p "$f")" >> "$out"
  done
  [ -f "$out" ] && { echo; cat "$out"; echo; }

  # ---- ensambles (solo si estan todas) ----
  listas=$(ls "$EXP"/"${EXP_NAME}"_s*/TERMINADO 2>/dev/null | wc -l)
  if [ "$listas" -eq "$N" ]; then
    if Rscript ensamble.R "$EXP" "$DATASETS" > "$EXP/ensamble.log" 2>&1; then
      cat "$EXP/ensamble.log"
      gan=$(cat "$EXP/ensamble/ganancia_202106.txt" 2>/dev/null)
      msg="ENSAMBLE $nombre listo | $N primigenias | 202106: $gan"
      [ "$PROD" = "TRUE" ] && msg="$msg | prediccion_202108.csv lista"
      notificar "$msg"
    else
      cat "$EXP/ensamble.log"
      echo "FALLO el ensamble de $nombre"
      notificar "FALLO ensamble $nombre | ver ensamble.log"
    fi
  else
    echo "$nombre: hay $listas de $N corridas terminadas, no armo el ensamble. Relanzar el script."
    notificar "$nombre: termino con $listas de $N corridas OK, sin ensamble"
  fi

  # ---- todo comprimido para descargar (sin modelito.txt, el modelo temporal de la BO) ----
  TAR="$EXP_ROOT/${EXP_NAME}_outputs.tar.gz"
  tar -czf "$TAR" -C "$EXP_ROOT" --exclude="modelito.txt" "$EXP_NAME"
  echo "$(date '+%F %T') Fin $nombre. Para descargar: $TAR"
done
