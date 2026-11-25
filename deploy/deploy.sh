#!/bin/bash
# =============================================================
# deploy.sh — Déploiement Blue-Green Zero Downtime
# =============================================================
# Ce script :
#   1. Détecte quel slot est actif (blue ou green)
#   2. Déploie la nouvelle image sur le slot inactif
#   3. Attend que le health check passe
#   4. Bascule le trafic Traefik vers le nouveau slot
#   5. Arrête l'ancien slot
#
# Usage : ./deploy.sh <image_docker>
# Exemple : ./deploy.sh registry.gitlab.com/trinity/api:abc123
# =============================================================

set -euo pipefail

# --- Configuration ---
COMPOSE_FILE="$(dirname "$0")/docker-compose.prod.yml"
HEALTH_ENDPOINT="http://localhost:3000/health"
MAX_RETRIES=15
RETRY_INTERVAL=5

# --- Couleurs pour les logs ---
GREEN='\033[0;32m'
BLUE='\033[0;34m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info()  { echo -e "${BLUE}[INFO]${NC}  $1"; }
log_ok()    { echo -e "${GREEN}[OK]${NC}    $1"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC}  $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# --- Vérifier l'argument ---
if [ -z "${1:-}" ]; then
  log_error "Usage : $0 <docker_image>"
  log_error "Exemple : $0 registry.gitlab.com/trinity/api:latest"
  exit 1
fi

NEW_IMAGE="$1"
log_info "Image à déployer : $NEW_IMAGE"

# --- Détecter le slot actif ---
detect_active_slot() {
  if docker ps --format '{{.Names}}' | grep -q "api-blue"; then
    BLUE_RUNNING=true
  else
    BLUE_RUNNING=false
  fi

  if docker ps --format '{{.Names}}' | grep -q "api-green"; then
    GREEN_RUNNING=true
  else
    GREEN_RUNNING=false
  fi

  # Si aucun ne tourne, on déploie sur blue
  if [ "$BLUE_RUNNING" = false ] && [ "$GREEN_RUNNING" = false ]; then
    echo "none"
  elif [ "$BLUE_RUNNING" = true ]; then
    echo "blue"
  else
    echo "green"
  fi
}

ACTIVE_SLOT=$(detect_active_slot)
log_info "Slot actif actuel : ${ACTIVE_SLOT:-aucun}"

if [ "$ACTIVE_SLOT" = "blue" ] || [ "$ACTIVE_SLOT" = "none" ]; then
  NEW_SLOT="green"
  OLD_SLOT="blue"
else
  NEW_SLOT="blue"
  OLD_SLOT="green"
fi

log_info "Déploiement sur le slot : $NEW_SLOT"

# --- Étape 1 : Pull de la nouvelle image ---
log_info "Pull de l'image..."
docker pull "$NEW_IMAGE"
log_ok "Image téléchargée"

# --- Étape 2 : Démarrer le nouveau slot ---
log_info "Démarrage du slot $NEW_SLOT..."
DOCKER_IMAGE="$NEW_IMAGE" docker compose -f "$COMPOSE_FILE" up -d "api-$NEW_SLOT" traefik
log_ok "Slot $NEW_SLOT démarré"

# --- Étape 3 : Health check ---
log_info "Vérification du health check sur api-$NEW_SLOT..."
HEALTHY=false

for i in $(seq 1 $MAX_RETRIES); do
  # Récupérer l'ID exact du conteneur via docker compose
  CONTAINER_ID=$(docker compose -f "$COMPOSE_FILE" ps -q "api-$NEW_SLOT")
  STATUS=$(docker inspect --format='{{.State.Health.Status}}' "$CONTAINER_ID" 2>/dev/null || echo "starting")

  if [ "$STATUS" = "healthy" ]; then
    HEALTHY=true
    break
  fi

  log_warn "Tentative $i/$MAX_RETRIES — statut : $STATUS"
  sleep $RETRY_INTERVAL
done

if [ "$HEALTHY" = false ]; then
  log_error "❌ Le nouveau slot $NEW_SLOT n'est pas healthy après $MAX_RETRIES tentatives"
  log_error "Rollback : arrêt du slot $NEW_SLOT"
  docker compose -f "$COMPOSE_FILE" stop "api-$NEW_SLOT"
  log_warn "L'ancien slot $OLD_SLOT reste actif"
  exit 1
fi

log_ok "✅ Slot $NEW_SLOT est healthy !"

# --- Étape 4 : Basculer le trafic ---
log_info "Bascule du trafic vers $NEW_SLOT..."

# Augmenter la priorité du nouveau slot et baisser l'ancien
docker compose -f "$COMPOSE_FILE" stop "api-$OLD_SLOT" 2>/dev/null || true

log_ok "Trafic basculé vers $NEW_SLOT"

# --- Étape 5 : Nettoyage ---
log_info "Nettoyage des anciennes images..."
docker image prune -f > /dev/null 2>&1 || true

echo ""
log_ok "============================================"
log_ok "  Déploiement terminé avec succès ! 🚀"
log_ok "  Slot actif : $NEW_SLOT"
log_ok "  Image : $NEW_IMAGE"
log_ok "============================================"

