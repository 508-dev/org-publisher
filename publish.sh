#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
OUTPUT_DIR="$SCRIPT_DIR/output"
LOG_FILE="$SCRIPT_DIR/publish.log"
EMACS=/usr/bin/emacs

# Rotate log if it gets large (>5MB)
if [[ -f "$LOG_FILE" ]] && (( $(stat -c%s "$LOG_FILE") > 5242880 )); then
  mv "$LOG_FILE" "$LOG_FILE.old"
fi

EXPORT_ONLY=false
for arg in "$@"; do
  [[ "$arg" == "--export-only" ]] && EXPORT_ONLY=true
done

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"; }

# Source FTP credentials (not needed for export-only)
ENV_FILE="$SCRIPT_DIR/.env"
if [[ "$EXPORT_ONLY" == false ]]; then
  if [[ ! -f "$ENV_FILE" ]]; then
    log "ERROR: $ENV_FILE not found. Copy .env.example to .env and fill it in."
    exit 1
  fi
  # shellcheck source=.env.example
  source "$ENV_FILE"
fi

log "=== Publish run starting ==="

# Export org to HTML
log "Exporting org to HTML..."
if "$EMACS" --batch --no-init-file \
     -l "$SCRIPT_DIR/publish.el" \
     --eval '(org-publish "op-all" t)' \
     >> "$LOG_FILE" 2>&1; then
  log "HTML export complete."
else
  log "ERROR: Emacs export failed. Check log above."
  exit 1
fi

if [[ "$EXPORT_ONLY" == true ]]; then
  log "Export-only mode — skipping FTP. Output at: $OUTPUT_DIR"
  exit 0
fi

# Upload via lftp
log "Uploading to FTP..."
if lftp -c "
  set ftp:ssl-allow no;
  open -u ${FTP_USER},${FTP_PASS} ${FTP_HOST};
  mirror --reverse --delete --verbose ${OUTPUT_DIR}/ ${FTP_REMOTE_PATH}/;
  bye
" >> "$LOG_FILE" 2>&1; then
  log "Upload complete."
else
  log "ERROR: FTP upload failed. Check log above."
  exit 1
fi

log "=== Done ==="
