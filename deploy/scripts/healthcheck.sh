#!/usr/bin/env bash
#
# Grafana Deployment Healthcheck and Readiness Validator
# Author: DevOps Engineer
#

set -euo pipefail

# --- CONFIGURATION ---
GRAFANA_URL="${GRAFANA_URL:-http://localhost:3000}"
MAX_RETRIES="${MAX_RETRIES:-12}"
SLEEP_INTERVAL="${SLEEP_INTERVAL:-5}"

log() {
  echo "[$(date +'%Y-%m-%dT%H:%M:%S%z')] $1"
}

log "Starting Grafana health validation targets: ${GRAFANA_URL}"

check_health() {
  local url="$1/api/health"
  local response
  local http_status

  # Perform curl request and capture both body and status code
  response=$(curl -s -w "\n%{http_code}" "${url}" || true)
  
  if [[ -z "${response}" ]]; then
    log "Connection failed. Grafana may still be starting up."
    return 1
  fi

  http_status=$(echo "${response}" | tail -n1)
  body=$(echo "${response}" | sed '$d')

  if [[ "${http_status}" -ne 200 ]]; then
    log "Health check returned non-200 status: ${http_status}"
    return 1
  fi

  # Validate JSON structure contains database status is ok
  if echo "${body}" | grep -q '"database": "ok"'; then
    log "Database connectivity status is: OK"
  else
    log "WARNING: Database status is not reported as OK. Full response: ${body}"
    return 1
  fi

  log "Grafana health status: SUCCESS"
  return 0
}

# --- RETRY LOOP ---
for ((i=1; i<=MAX_RETRIES; i++)); do
  log "Attempt ${i} of ${MAX_RETRIES}..."
  if check_health "${GRAFANA_URL}"; then
    log "Success: Grafana is healthy and ready to serve traffic."
    exit 0
  fi
  
  if [[ $i -lt $MAX_RETRIES ]]; then
    log "Waiting ${SLEEP_INTERVAL}s before next attempt..."
    sleep "${SLEEP_INTERVAL}"
  fi
done

log "ERROR: Grafana failed health validations after $((MAX_RETRIES * SLEEP_INTERVAL)) seconds."
exit 1
