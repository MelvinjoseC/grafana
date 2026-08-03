#!/usr/bin/env bash
#
# Grafana / Postgres Production Backup Script
# Author: DevOps Engineer
#

set -euo pipefail

# --- CONFIGURATION ---
DB_HOST="${DB_HOST:-localhost}"
DB_PORT="${DB_PORT:-5432}"
DB_NAME="${DB_NAME:-grafana}"
DB_USER="${DB_USER:-postgres}"
DB_PASSWORD="${DB_PASSWORD:-postgres_password}"
BACKUP_DIR="${BACKUP_DIR:-/tmp/grafana-backups}"
RETENTION_DAYS="${RETENTION_DAYS:-7}"
S3_BUCKET="${S3_BUCKET:-}" # Set this to enable AWS S3 uploads (e.g. s3://my-grafana-backups)

TIMESTAMP=$(date +"%Y%m%d%H%M%S")
BACKUP_FILENAME="${DB_NAME}_backup_${TIMESTAMP}.sql.gz"
BACKUP_PATH="${BACKUP_DIR}/${BACKUP_FILENAME}"

log() {
  echo "[$(date +'%Y-%m-%dT%H:%M:%S%z')] $1"
}

# --- PRE-REQUISITES ---
log "Starting backup process..."

# Ensure backup directory exists
mkdir -p "${BACKUP_DIR}"

# Check for pg_dump
if ! command -v pg_dump &> /dev/null; then
  log "ERROR: pg_dump client utility is not installed. Exiting."
  exit 1
fi

# --- RUN BACKUP ---
log "Dumping database '${DB_NAME}' from ${DB_HOST}:${DB_PORT}..."

# Run pg_dump with password provided via env
export PGPASSWORD="${DB_PASSWORD}"

if pg_dump -h "${DB_HOST}" -p "${DB_PORT}" -U "${DB_USER}" -F c -d "${DB_NAME}" | gzip > "${BACKUP_PATH}"; then
  log "Backup successfully created: ${BACKUP_PATH}"
else
  log "ERROR: Database dump failed!"
  unset PGPASSWORD
  exit 1
fi

unset PGPASSWORD

# --- UPLOAD TO S3 (OPTIONAL) ---
if [[ -n "${S3_BUCKET}" ]]; then
  if ! command -v aws &> /dev/null; then
    log "WARNING: aws-cli not found, skipping S3 upload."
  else
    log "Uploading backup to AWS S3 bucket: ${S3_BUCKET}..."
    if aws s3 cp "${BACKUP_PATH}" "${S3_BUCKET}/${BACKUP_FILENAME}"; then
      log "S3 upload successful."
    else
      log "WARNING: S3 upload failed!"
    fi
  fi
fi

# --- RETENTION ROTATION ---
log "Cleaning up backups older than ${RETENTION_DAYS} days in ${BACKUP_DIR}..."
find "${BACKUP_DIR}" -name "${DB_NAME}_backup_*.sql.gz" -mtime +"${RETENTION_DAYS}" -exec rm -v {} \;

log "Backup script finished successfully."
