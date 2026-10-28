# Stratégie de sécurité CI/CD — Projet Trinity

## 1. Vue d'ensemble

La sécurité du pipeline CI/CD repose sur **5 piliers** :

| Pilier | Mesure | Statut |
|--------|--------|--------|
| Secrets | Variables CI/CD protégées et masquées | ✅ |
| Code | Scan Gitleaks anti-fuites de secrets | ✅ |
| Images | Dockerfile avec USER non-root | ✅ |
| Accès | Branches protégées + déploiement restreint | ✅ |
| Réseau | NSG Azure (firewall) | ✅ |

## 2. Variables CI/CD — Protégées et masquées

### Configuration dans GitLab

Chemin : **Settings → CI/CD → Variables → Add variable**

| Variable | Type | Protected | Masked | Description |
|----------|------|-----------|--------|-------------|
| `DEPLOY_SSH_KEY` | File | ✅ | ✅ | Clé SSH privée pour accéder à la VM |
| `DEPLOY_HOST` | Variable | ✅ | ❌ | IP publique de la VM Azure |
| `DEPLOY_USER` | Variable | ✅ | ❌ | Utilisateur SSH (azureuser) |
| `CI_REGISTRY_PASSWORD` | Variable | ✅ | ✅ | Token du registre Docker GitLab |
| `CI_REGISTRY_USER` | Variable | ✅ | ❌ | Utilisateur du registre |

### Explication des options

- **Protected** : la variable n'est accessible que sur les branches protégées
  (`main`, `production`). Un développeur sur une branche feature ne peut pas
  lire la clé SSH de production.

- **Masked** : la valeur est remplacée par `[MASKED]` dans les logs de pipeline.
  Même si un script fait `echo $DEPLOY_SSH_KEY`, la valeur réelle n'apparaît
  jamais.

### Pourquoi c'est important ?

Sans ces protections, un développeur malveillant pourrait :
1. Créer une branche avec un job `echo $DEPLOY_SSH_KEY`
2. Lire la clé SSH dans les logs de la pipeline
3. Se connecter directement à la VM de production

Avec **Protected + Masked**, c'est impossible.

## 3. Scan de secrets — Gitleaks

Le job `gitleaks` dans la pipeline scanne **tout l'historique Git** pour détecter :
- Clés API
- Mots de passe en dur
- Tokens d'accès
- Clés SSH

```yaml
gitleaks:
  stage: lint
  image:
    name: zricethezav/gitleaks:latest
    entrypoint: [""]
  script:
    - gitleaks detect --source=. --verbose --redact
```

Si un secret est détecté, **la pipeline échoue** → le code ne peut pas être mergé.

## 4. Sécurité des images Docker

| Mesure | Fichier | Description |
|--------|---------|-------------|
| `USER node` | Dockerfile | Le conteneur tourne en tant qu'utilisateur non-root |
| Multi-stage build | Dockerfile | L'image finale ne contient pas les outils de build |
| `npm ci --omit=dev` | Dockerfile | Aucune dépendance de développement en production |
| `.dockerignore` | .dockerignore | Exclut node_modules, .git, reports |

## 5. Protection des branches

### Configuration recommandée dans GitLab

Chemin : **Settings → Repository → Protected branches**

| Branche | Push autorisé | Merge autorisé | Force push |
|---------|---------------|----------------|------------|
| `main` | Maintainers only | Maintainers + Developers | ❌ |
| `production` | No one | Maintainers only | ❌ |

### Règles :
- Personne ne push directement sur `main` → uniquement via Merge Request
- La pipeline **doit passer** (tests + lint + gitleaks) avant de pouvoir merger
- Le déploiement en production nécessite une approbation manuelle

## 6. Sécurité réseau — Azure NSG

La VM Azure est protégée par un Network Security Group (NSG) :

| Port | Protocole | Source | Utilité |
|------|-----------|--------|---------|
| 22 | TCP | Tous* | SSH |
| 80 | TCP | Tous | HTTP (Traefik) |
| 443 | TCP | Tous | HTTPS |
| 3000 | TCP | Tous | API (debug) |

> **Recommandation** : en production réelle, restreindre le port 22 à
> l'adresse IP de l'équipe uniquement, et fermer le port 3000 (l'API
> est accessible via Traefik sur le port 80).

## 7. Checklist de sécurité

- [x] Variables sensibles marquées comme Protected
- [x] Variables sensibles marquées comme Masked
- [x] Gitleaks activé dans la pipeline
- [x] `.gitignore` exclut les fichiers `.env`
- [x] Dockerfile utilise un utilisateur non-root
- [x] Multi-stage build (pas d'outils de build en prod)
- [x] Branches protégées configurées
- [x] NSG Azure configuré
- [x] Pas de secrets en dur dans le code

