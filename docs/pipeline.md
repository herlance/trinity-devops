# Architecture du Pipeline CI/CD — Projet Trinity

## 1. Schéma Complet du Pipeline


flowchart TD
    %% Déclencheurs
    subgraph Triggers ["Déclencheurs (Git Triggers)"]
        T_DEV["Commit / Push sur 'develop'"]
        T_MAIN["Commit / Push sur 'main'"]
        T_MR["Merge Request / Autre branche"]
    end

    Stage 1: Lint
    subgraph Stage_Lint ["1. Stage : Lint & Sécurité"]
        L_API["lint:api\n(ESLint TypeScript API)"]
        L_WEB["lint:web\n(ESLint React/Vite Web)"]
        L_SEC["gitleaks\n(Détection de secrets dans tout l'historique)"]
    end

    Stage 2: Test
    subgraph Stage_Test ["2. Stage : Tests Unitaires"]
        T_API_JOB["test:api\n(Vitest + Rapport JUnit API)"]
        T_WEB_JOB["test:web\n(Vitest + Rapport JUnit Web)"]
    end

    Stage 3: Build
    subgraph Stage_Build ["3. Stage : Build Docker & Push"]
        B_API["build:docker:api\n(Multi-stage Dockerfile.prod API)"]
        B_WEB["build:docker:web\n(Multi-stage Dockerfile.prod Web)"]
        REGISTRY["GitLab Container Registry\n(:commit_sha & :latest)"]
    end

    Stage 4: Deploy Dev
    subgraph Stage_Deploy_Dev ["4a. Déploiement DEV (Automatique)"]
        D_DEV["deploy:dev\n(SSH sur VM Azure / develop)"]
        H_DEV["Health Check (/health)\nSmoke Test automatique"]
    end

 Stage 4: Deploy Prod
    subgraph Stage_Deploy_Prod ["4b. Déploiement PROD (Automatique sans interruption)"]
        D_PROD["deploy:production\n(SSH sur VM Azure / main)"]
        BG_SWAP["Bascule Blue-Green (Traefik)\nZero Downtime"]
        H_PROD["Health Check (/health)\nSmoke Test automatique"]
        ROLLBACK["Rollback Automatique\n(Si Health Check KO : maintien de l'ancien slot)"]
    end

     Flux
    T_DEV --> L_API & L_WEB & L_SEC
    T_MAIN --> L_API & L_WEB & L_SEC
    T_MR --> L_API & L_WEB & L_SEC

    L_API & L_WEB & L_SEC --> T_API_JOB & T_WEB_JOB
    T_API_JOB & T_WEB_JOB --> B_API & B_WEB
    B_API & B_WEB --> REGISTRY

    REGISTRY -.->|Si branche develop| D_DEV
    D_DEV --> H_DEV

    REGISTRY -.->|Si branche main| D_PROD
    D_PROD --> BG_SWAP --> H_PROD
    BG_SWAP -.->|Échec du nouveau slot| ROLLBACK


## 2. Description des Étapes

### Étape 1 : lint (Qualité statique & Sécurité)
lint:api : Vérification ESLint de l'API Node.js / Express.
lin:web : Vérification ESLint du frontend React / Vite.
gitleaks : Scan approfondi de tout l'historique Git (`GIT_DEPTH: "0"`) pour bloquer toute fuite de secret (mots de passe, clés privées, tokens).

### Étape 2 : test (Tests unitaires & Rapports JUnit)
test:api : Exécution des tests Vitest de l'API, exportation au format JUnit XML (`api/reports/junit.xml`).
test:web : Exécution des tests Vitest du Web, exportation au format JUnit XML (`web/reports/junit.xml`).
Les rapports sont intégrés nativement dans l'onglet Tests de GitLab pour un suivi visuel des réussites et échecs.

### Étape 3 : build (Conteneurisation & Publication)
build:docker:api: Construction de l'image de production avec api/Dockerfile.prod via Docker-in-Docker (docker:27-dind).
build:docker:web : Construction de l'image de production avec web/Dockerfile.prod` via Docker-in-Docker.
Chaque image est taguée avec l'empreinte unique du commit (`$CI_COMMIT_SHA`) pour garantir la traçabilité et le rollback, et avec latest sur la branche main.

### Étape 4 : deploy (Déploiement & Smoke Test)
deploy:dev: Déploiement automatique déclenché par tout commit sur develop.
deploy:production: Déploiement automatique sans intervention manuelle déclenché sur la branche main.
Zero Downtime & Rollback : Exécution de deploy.sh qui pilote la bascule Traefik Blue-Green. Si le nouveau slot échoue son healthcheck, le déploiement s'interrompt et l'ancien slot reste actif.
Smoke Test : Vérification HTTP automatique (`curl -f /health`) à la fin de chaque déploiement pour valider la disponibilité du service.
