#!/bin/bash
# ============================================================
#  chatgpt_daemon.sh
#  Monitorea el repositorio Gantt y aplica automáticamente
#  parches generados por ChatGPT.
#  Julio Galindo — flujo de trabajo controlable tipo Codex local
# ============================================================
#  Uso rápido:
#     ./chatgpt_daemon.sh start    → inicia el monitoreo
#     ./chatgpt_daemon.sh stop     → detiene el monitoreo
#     ./chatgpt_daemon.sh status   → muestra el estado actual
#     ./chatgpt_daemon.sh help     → muestra ayuda detallada
# ============================================================

# --- CONFIGURACIÓN ---
PROYECTO_DIR="/Users/julio/Library/CloudStorage/OneDrive-EmpresasSK/Documentos/Inspeccion Correas/gantt"
PATCH_FILE="$PROYECTO_DIR/chatgpt_changes.patch"
PID_FILE="$PROYECTO_DIR/.chatgpt_daemon.pid"
LOG_FILE="$PROYECTO_DIR/chatgpt_daemon.log"

cd "$PROYECTO_DIR" || exit 1

# ============================================================
# FUNCIONES AUXILIARES
# ============================================================

notify_error() {
  local msg="$1"
  local diff_extract="$2"
  echo "🔔 Error detectado: $msg" | tee -a "$LOG_FILE"
  echo "$diff_extract" >>"$LOG_FILE"
  echo "--------------------------------------------------------" >>"$LOG_FILE"
  if command -v osascript >/dev/null 2>&1; then
    osascript -e "display notification \"$msg\n$diff_extract\" with title \"ChatGPT Daemon\" sound name \"Basso\""
  fi
}

apply_patch() {
  echo "🧩 Detectado nuevo parche: $PATCH_FILE" | tee -a "$LOG_FILE"
  if git apply --check "$PATCH_FILE" >/dev/null 2>&1; then
    git apply "$PATCH_FILE"
    git add .
    git commit -m "chore: parche automático aplicado por daemon ChatGPT"
    echo "✅ Parche aplicado y commit realizado correctamente." | tee -a "$LOG_FILE"
    rm -f "$PATCH_FILE"
    echo "🧹 Parche eliminado." | tee -a "$LOG_FILE"
  else
    local msg="El parche no se pudo aplicar limpiamente. Se movió a ${PATCH_FILE}.error"
    echo "❌ $msg" | tee -a "$LOG_FILE"
    # Captura las primeras 10 líneas del error de git apply
    local diff_extract
    diff_extract=$(git apply --check "$PATCH_FILE" 2>&1 | head -n 10)
    mv "$PATCH_FILE" "$PATCH_FILE.error"
    notify_error "$msg" "$diff_extract"
  fi
}

start_daemon() {
  if [ -f "$PID_FILE" ]; then
    echo "⚠️  El daemon ya está ejecutándose (PID=$(cat "$PID_FILE"))."
    exit 0
  fi

  echo "🚀 Iniciando daemon de monitoreo..."
  (
    echo $$ >"$PID_FILE"
    echo "🕓 [$(date)] Daemon iniciado. Esperando parches..." >>"$LOG_FILE"
    while true; do
      if [ -f "$PATCH_FILE" ]; then
        apply_patch
      fi
      sleep 5
    done
  ) &
  echo "✅ Daemon iniciado con PID $!"
}

stop_daemon() {
  if [ -f "$PID_FILE" ]; then
    PID=$(cat "$PID_FILE")
    echo "🛑 Deteniendo daemon (PID=$PID)..."
    kill "$PID" 2>/dev/null || echo "⚠️  No se pudo detener el proceso."
    rm -f "$PID_FILE"
    echo "Daemon detenido correctamente."
  else
    echo "ℹ️  No hay daemon activo."
  fi
}

status_daemon() {
  if [ -f "$PID_FILE" ]; then
    PID=$(cat "$PID_FILE")
    if ps -p "$PID" >/dev/null 2>&1; then
      echo "🟢 Daemon activo (PID=$PID)"
    else
      echo "⚠️  Archivo PID encontrado, pero el proceso no está corriendo."
    fi
  else
    echo "🔴 Daemon inactivo."
  fi
}

show_help() {
  cat <<EOF
📘 ChatGPT Daemon - Ayuda de uso
------------------------------------------------------------
Este script monitorea el archivo:
  $PATCH_FILE
y aplica automáticamente los parches generados por ChatGPT
cuando se detectan en el directorio del proyecto.

🔧 Comandos disponibles:

  start     Inicia el daemon de monitoreo.
             - Revisa cada 5 segundos si hay un parche nuevo.
             - Aplica automáticamente y borra el archivo tras commit.

  stop      Detiene el daemon activo y elimina su PID.

  status    Muestra si el daemon está corriendo actualmente.

  help      Muestra este mensaje de ayuda.

🔔 Notificaciones:
  - Solo se muestra una alerta si un parche falla.
  - Incluye un resumen (primeras 10 líneas del error de git apply).

🗂️  Archivos de referencia:
  PID:  $PID_FILE
  Log:  $LOG_FILE
  Parche esperado: $PATCH_FILE

🧠 Ejemplo de uso:
  ./chatgpt_daemon.sh start
  (edita archivos y guarda el parche)
  ./chatgpt_daemon.sh status
  ./chatgpt_daemon.sh stop

------------------------------------------------------------
💡 Consejo:
Combínalo con "sync_with_chatgpt.sh" para un flujo completo.
------------------------------------------------------------
EOF
}

# ============================================================
# CONTROL PRINCIPAL
# ============================================================
case "$1" in
  start) start_daemon ;;
  stop) stop_daemon ;;
  status) status_daemon ;;
  help|-h|--help) show_help ;;
  *)
    echo "Uso: $0 {start|stop|status|help}"
    ;;
esac
