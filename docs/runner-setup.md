# Guide d'installation du GitLab Runner

## Prérequis

| Composant | Version | Statut |
|-----------|---------|--------|
| VM Azure | Standard B2als v2 (2 vCPU, 4 Go) | ✅ |
| OS | Linux (Ubuntu) | ✅ |
| Docker | 29.8.1 | ✅ |
| Réseau | Ports 22, 80, 443, 3000 ouverts | ✅ |

## 1. Installation du GitLab Runner

```bash
# Télécharger le binaire officiel
sudo curl -L --output /usr/local/bin/gitlab-runner \
  "https://s3.dualstack.us-east-1.amazonaws.com/gitlab-runner-downloads/latest/binaries/gitlab-runner-linux-amd64"

# Rendre exécutable
sudo chmod +x /usr/local/bin/gitlab-runner

# Créer l'utilisateur système dédié
sudo useradd --comment 'GitLab Runner' --create-home gitlab-runner --shell /bin/bash

# Donner accès à Docker (pour exécuter les jobs)
sudo usermod -aG docker gitlab-runner

# Installer en tant que service systemd
sudo gitlab-runner install --user=gitlab-runner --working-directory=/home/gitlab-runner

# Démarrer le service
sudo gitlab-runner start
```

## 2. Enregistrement du Runner

### Obtenir le token d'enregistrement

1. Aller dans le projet GitLab
2. **Settings → CI/CD → Runners → Expand**
3. Cliquer sur **"New project runner"**
4. Sélectionner **Linux** comme plateforme
5. Ajouter les tags : `trinity, docker`
6. Cocher **"Run untagged jobs"**
7. Cliquer sur **"Create runner"**
8. Copier le **token d'authentification** affiché

### Enregistrer le Runner

```bash
sudo gitlab-runner register \
  --non-interactive \
  --url "https://gitlab.com/" \
  --token "<COLLER_LE_TOKEN_ICI>" \
  --executor "docker" \
  --docker-image "node:22-alpine" \
  --description "trinity-runner-azure" \
  --tag-list "trinity,docker" \
  --run-untagged="true"
```

> **Note** : L'executor `docker` signifie que chaque job CI/CD tourne dans un
> conteneur Docker isolé. L'image par défaut `node:22-alpine` sera utilisée
> si le job ne précise pas d'image.

## 3. Vérification

```bash
# Vérifier que le Runner est actif
sudo gitlab-runner status

# Vérifier qu'il est enregistré
sudo gitlab-runner list

# Voir les logs en temps réel
sudo gitlab-runner --debug run
```

### Dans GitLab :
- Aller dans **Settings → CI/CD → Runners**
- Le runner doit apparaître avec un point **vert** (online)

## 4. Commandes utiles

```bash
# Redémarrer le Runner
sudo gitlab-runner restart

# Arrêter le Runner
sudo gitlab-runner stop

# Désinscrire un Runner
sudo gitlab-runner unregister --all-runners

# Mettre à jour le Runner
sudo gitlab-runner stop
sudo curl -L --output /usr/local/bin/gitlab-runner \
  "https://s3.dualstack.us-east-1.amazonaws.com/gitlab-runner-downloads/latest/binaries/gitlab-runner-linux-amd64"
sudo chmod +x /usr/local/bin/gitlab-runner
sudo gitlab-runner start
```

## 5. Configuration avancée

Le fichier de configuration se trouve dans `/etc/gitlab-runner/config.toml` :

```toml
concurrent = 2           # Nombre de jobs en parallèle
check_interval = 3       # Vérification toutes les 3 secondes

[[runners]]
  name = "trinity-runner-azure"
  url = "https://gitlab.com/"
  executor = "docker"
  [runners.docker]
    image = "node:22-alpine"
    privileged = true       # Nécessaire pour Docker-in-Docker (dind)
    volumes = ["/cache", "/certs/client"]
    shm_size = 0
```

> **Important** : `privileged = true` est nécessaire pour le job `build:docker:api`
> qui utilise `docker:27-dind` (Docker-in-Docker).

