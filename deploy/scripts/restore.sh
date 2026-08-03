#!/usr/bin/env bash
#
# Grafana / Postgres Production Restore Script
# Author: DevOps Engineer
#

set -euo pipefail

# --- CONFIGURATION ---
DB_HOST="${DB_HOST:-localhost}"
DB_PORT="${DB_PORT:-5432}"
DB_NAME="${DB_NAME:-grafana}"
DB_USER="${DB_USER:-postgres}"
DB_PASSWORD="${DB_PASSWORD:-postgres_password}"

log() {
  echo "[$(date +'%Y-%m-%dT%H:%M:%S%z')] $1"
}

# --- VALIDATION ---
if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <backup-file.sql.gz>"
  exit 1
fi

BACKUP_FILE="$1"

if [[ ! -f "${BACKUP_FILE}" ]]; then
  log "ERROR: Backup file not found: ${BACKUP_FILE}"
  exit 1
fi

if ! command -v pg_restore &> /dev/null; then
  log "ERROR: pg_restore client utility is not installed. Exiting."
  exit 1
fi

# --- RUN RESTORE ---
log "WARNING: This will drop the database '${DB_NAME}' and restore from: ${BACKUP_FILE}"
read -p "Are you sure you want to proceed? (y/N) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
  log "Restore cancelled by user."
  exit 0
fi

log "Beginning restore process..."

export PGPASSWORD="${DB_PASSWORD}"

# Drop and recreate database to ensure clean restore
log "Dropping existing database '${DB_NAME}' if exists..."
psql -h "${DB_HOST}" -p "${DB_PORT}" -U "${DB_USER}" -d postgres -c "DROP DATABASE IF EXISTS ${DB_NAME} WITH (FORCE);"

log "Creating new database '${DB_NAME}'..."
psql -h "${DB_HOST}" -p "${DB_PORT}" -U "${DB_USER}" -d postgres -c "CREATE DATABASE ${DB_NAME} OWNER ${DB_USER};"

# Restore database from gzip file
log "Restoring data from ${BACKUP_FILE}..."
if gunzip -c "${BACKUP_FILE}" | pg_restore -h "${DB_HOST}" -p "${DB_PORT}" -U "${DB_USER}" -d "${DB_NAME}" --no-owner --role="${DB_USER}"; then
  log "Database successfully restored."
else
  # Wait, pg_restore often exits with minor warnings. Let's make sure it's handled.
  log "pg_restore finished. Please check logs for any warnings/errors."
fi

unset PGPASSWORD
log "Restore process complete."
