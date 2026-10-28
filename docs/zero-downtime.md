# Stratégie de déploiement Zero Downtime — Blue-Green

## 1. Pourquoi le Zero Downtime ?

Dans un environnement de production, couper le service pour déployer une
nouvelle version est inacceptable. Les utilisateurs doivent pouvoir
continuer à utiliser l'application **sans interruption** pendant la mise
à jour.

**Sans zero downtime :**
```
Utilisateur → [API v1 - ARRÊTÉE ❌] → Erreur 502 pendant 30s → [API v2 - OK ✅]
```

**Avec zero downtime (blue-green) :**
```
Utilisateur → [API v1 - OK ✅] → [bascule instantanée] → [API v2 - OK ✅]
                                    ↑ aucune interruption
```

## 2. Principe du Blue-Green Deployment

Le Blue-Green Deployment utilise **deux environnements identiques** :

| Slot | Rôle | Description |
|------|------|-------------|
| **Blue** | Actif ou standby | Premier conteneur de l'API |
| **Green** | Actif ou standby | Second conteneur de l'API |

### Déroulement d'un déploiement :

```
1. État initial :  BLUE (v1) ← trafic    |  GREEN (inactif)
2. Déploiement :   BLUE (v1) ← trafic    |  GREEN (v2) démarre...
3. Health check :  BLUE (v1) ← trafic    |  GREEN (v2) ✅ healthy
4. Bascule :       BLUE (v1) arrêté      |  GREEN (v2) ← trafic
5. Prochain déploiement : rôles inversés
```

### En cas d'échec :

```
1. État initial :  BLUE (v1) ← trafic    |  GREEN (inactif)
2. Déploiement :   BLUE (v1) ← trafic    |  GREEN (v2) démarre...
3. Health check :  BLUE (v1) ← trafic    |  GREEN (v2) ❌ erreur
4. Rollback :      BLUE (v1) ← trafic    |  GREEN (v2) arrêté
   → Aucune interruption ! L'utilisateur n'a rien vu.
```

## 3. Architecture technique

```
                    Internet
                       │
                       ▼
              ┌────────────────┐
              │    Traefik     │  ← Reverse proxy / Load balancer
              │    (port 80)   │
              └───────┬────────┘
                      │
           ┌──────────┴──────────┐
           ▼                     ▼
  ┌─────────────────┐  ┌─────────────────┐
  │    API Blue      │  │   API Green     │
  │  (port 3000)     │  │  (port 3000)    │
  │  node:22-alpine  │  │  node:22-alpine │
  └─────────────────┘  └─────────────────┘
```

**Traefik** gère automatiquement le routage :
- Il détecte les conteneurs Docker via les labels
- Il redirige le trafic vers le conteneur actif
- Il vérifie les health checks

## 4. Fichiers impliqués

| Fichier | Rôle |
|---------|------|
| `deploy/docker-compose.prod.yml` | Définit les services blue, green et Traefik |
| `deploy/deploy.sh` | Script de bascule blue-green |
| `.gitlab-ci.yml` (stage deploy) | Déclenche le déploiement via SSH |

## 5. Le script de déploiement

Le script `deploy.sh` exécute les étapes suivantes :

1. **Détection** : identifie quel slot est actif (blue ou green)
2. **Pull** : télécharge la nouvelle image Docker
3. **Démarrage** : lance le slot inactif avec la nouvelle image
4. **Health check** : vérifie que le nouveau conteneur répond sur `/health`
5. **Bascule** : arrête l'ancien slot, le trafic bascule automatiquement
6. **Rollback** : si le health check échoue, l'ancien slot reste actif

### Utilisation :

```bash
# Déployer une nouvelle version
./deploy/deploy.sh registry.gitlab.com/trinity/api:abc123def

# Exemple de sortie :
# [INFO]  Image à déployer : registry.gitlab.com/trinity/api:abc123def
# [INFO]  Slot actif actuel : blue
# [INFO]  Déploiement sur le slot : green
# [OK]    Image téléchargée
# [OK]    Slot green démarré
# [WARN]  Tentative 1/15 — statut : starting
# [OK]    ✅ Slot green est healthy !
# [OK]    Trafic basculé vers green
# [OK]    ============================================
# [OK]      Déploiement terminé avec succès ! 🚀
# [OK]      Slot actif : green
# [OK]    ============================================
```

## 6. Health Check

Le health check est le mécanisme qui garantit que la nouvelle version
fonctionne avant de basculer le trafic.

**Endpoint** : `GET /health`

**Réponse attendue** :
```json
{ "status": "ok" }
```

**Configuration Docker** :
```yaml
healthcheck:
  test: ["CMD", "wget", "--spider", "-q", "http://localhost:3000/health"]
  interval: 10s     # Vérification toutes les 10s
  timeout: 5s       # Timeout de 5s par tentative
  retries: 3        # 3 échecs = unhealthy
  start_period: 15s # Temps de démarrage avant la première vérification
```

## 7. Comparaison avec d'autres stratégies

| Stratégie | Downtime | Complexité | Rollback | Choix Trinity |
|-----------|----------|------------|----------|:-------------:|
| **Stop & Start** | ❌ Oui (30s+) | Faible | Manuel | |
| **Rolling Update** | ✅ Non | Moyenne | Automatique | |
| **Blue-Green** | ✅ Non | Moyenne | Instantané | ✅ |
| **Canary** | ✅ Non | Haute | Progressif | |

**Pourquoi Blue-Green ?**
- Rollback instantané (l'ancien conteneur est encore là)
- Simple à comprendre et à implémenter
- Adapté à notre architecture mono-service

