#!/bin/sh

set -eu

BASE_URL="${BASE_URL:-http://localhost:8080}"

echo "===== TASK DOCKER VALIDATION ====="
date -u

echo
echo "===== FRONTEND HEALTH ====="
curl --fail --silent --show-error "$BASE_URL/healthz"

echo
echo "===== API HEALTH ====="
curl --fail --silent --show-error "$BASE_URL/api/health"

echo
echo
echo "===== CONTAINER STATUS ====="
docker compose ps

echo
echo "===== VALIDATION PASSED ====="
