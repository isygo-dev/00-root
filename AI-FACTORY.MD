# AI SOFTWARE FACTORY
## Guide complet d'installation et de construction sous Ubuntu

**Version du guide :** 1.0  
**Date :** 14 décembre 2026  
**Machine cible :** Intel Core i7 · 32 Go RAM · NVIDIA RTX 3060 12 Go · NVMe 1 To

---

# 1. Objectif et architecture

L'objectif est de construire une plateforme locale capable de comprendre une demande fonctionnelle, analyser un projet, proposer une architecture, générer du code, exécuter des tests et produire un rapport.

La plateforme utilisera plusieurs agents logiques spécialisés, orchestrés par LangGraph. Les agents pourront partager un même modèle IA : il n'est pas nécessaire d'exécuter un modèle différent pour chaque rôle.

### Architecture cible

```text
                    AI SOFTWARE FACTORY
                            |
                  Interface de pilotage
                            |
                   Spring Boot Control Plane
                            |
                    Python Orchestrator
                         LangGraph
                            |
       +--------------------+--------------------+
       |                    |                    |
   Analyst Agent       Architect Agent      Developer Agent
       |                    |                    |
       +--------------------+--------------------+
                            |
                       Reviewer Agent
                            |
                        Test Agent
                            |
             +--------------+--------------+
             |              |              |
           Ollama       PostgreSQL       Valkey
          RTX 3060       pgvector         Cache
             |
       Modèles locaux
             |
       Qwen 3.5 9B
       Qwen 2.5 Coder 7B
       Nomic Embed Text

                 Exécution contrôlée
                  Docker Runner
```

### Principes techniques

- Ollama : inférence des modèles IA en local.
- LangGraph : orchestration des agents et des workflows.
- FastAPI : API de l'orchestrateur.
- Spring Boot : Control Plane, API métier et gestion des projets.
- PostgreSQL + pgvector : données et recherche vectorielle.
- Valkey : cache et coordination.
- Docker : infrastructure et environnements isolés.
- Git : historique, branches et versions des projets.
- SearXNG : recherche web dans une phase ultérieure.

### Limites matérielles

La RTX 3060 possède 12 Go de VRAM. Il faut donc privilégier les modèles de taille raisonnable et limiter le nombre de modèles chargés simultanément.

La première installation utilisera un seul modèle génératif principal. Les autres modèles pourront être téléchargés et utilisés successivement.

---

# 2. Préparation

## 2.1. Vérifier la configuration

Ouvrir un terminal Ubuntu.

Copier-coller :

```bash
echo "========== UBUNTU =========="
lsb_release -a

echo "========== CPU =========="
lscpu | grep -E 'Model name|CPU\(s\)'

echo "========== RAM =========="
free -h

echo "========== DISQUE =========="
lsblk

echo "========== GPU =========="
lspci | grep -i nvidia || true

echo "========== NVIDIA =========="
nvidia-smi || true

echo "========== ARCHITECTURE =========="
uname -m
```

Le système doit être Ubuntu 24.04 LTS ou 26.04 LTS en 64 bits pour suivre ce guide sans adaptation.

Ne pas exécuter les commandes de suppression ou de formatage de disque dans ce guide.

## 2.2. Mettre Ubuntu à jour

```bash
set -e

sudo apt update
sudo apt upgrade -y

sudo apt install -y \
  curl \
  wget \
  git \
  unzip \
  zip \
  jq \
  htop \
  tree \
  vim \
  build-essential \
  ca-certificates \
  gnupg \
  lsb-release \
  software-properties-common \
  python3 \
  python3-venv \
  python3-pip \
  python3-dev \
  openssl

echo "PREPARATION TERMINEE"
```

Redémarrer si le système le demande.

---

# 3. Installation NVIDIA

## 3.1. Installer le pilote recommandé par Ubuntu

```bash
set -e

sudo apt install -y ubuntu-drivers-common

sudo ubuntu-drivers list

sudo ubuntu-drivers install

echo "PILOTE NVIDIA INSTALLE"
```

Redémarrer :

```bash
sudo reboot
```

## 3.2. Vérifier le GPU

Après le redémarrage :

```bash
nvidia-smi
```

Résultat attendu :

- GPU NVIDIA GeForce RTX 3060.
- Mémoire GPU totale proche de 12 Go.
- Version du pilote affichée.
- Aucune erreur de communication avec le pilote.

Si `nvidia-smi` ne fonctionne pas, arrêter ici et corriger le pilote avant d'installer Ollama.

Documentation : https://ubuntu.com/server/docs/how-to/graphics/install-nvidia-drivers/

---

# 4. Créer l'environnement AI Factory

## 4.1. Créer les répertoires

```bash
set -e

sudo mkdir -p /opt/ai-factory

sudo mkdir -p /opt/ai-factory/models
sudo mkdir -p /opt/ai-factory/projects
sudo mkdir -p /opt/ai-factory/services
sudo mkdir -p /opt/ai-factory/data
sudo mkdir -p /opt/ai-factory/logs
sudo mkdir -p /opt/ai-factory/backups
sudo mkdir -p /opt/ai-factory/config

sudo mkdir -p /opt/ai-factory/services/orchestrator
sudo mkdir -p /opt/ai-factory/services/control-plane
sudo mkdir -p /opt/ai-factory/services/runner

sudo chown -R "$USER":"$USER" /opt/ai-factory

tree -L 3 /opt/ai-factory
```

## 4.2. Définir les variables d'environnement

```bash
cat > /opt/ai-factory/.env <<EOF
AI_FACTORY_HOME=/opt/ai-factory

POSTGRES_DB=ai_factory
POSTGRES_USER=ai_factory
POSTGRES_PASSWORD=$(openssl rand -hex 32)

VALKEY_PASSWORD=$(openssl rand -hex 32)

OLLAMA_HOST=http://127.0.0.1:11434
OLLAMA_MODEL=qwen3.5:9b

ORCHESTRATOR_HOST=127.0.0.1
ORCHESTRATOR_PORT=8000

CONTROL_PLANE_HOST=127.0.0.1
CONTROL_PLANE_PORT=8080
EOF

chmod 600 /opt/ai-factory/.env

echo "FICHIER ENVIRONNEMENT CREE"
```

Ne jamais publier ce fichier sur GitHub.

---

# 5. Installer Docker Engine

## 5.1. Ajouter le dépôt officiel Docker

```bash
set -e

sudo apt update

sudo apt install -y ca-certificates curl

sudo install -m 0755 -d /etc/apt/keyrings

sudo curl -fsSL \
  https://download.docker.com/linux/ubuntu/gpg \
  -o /etc/apt/keyrings/docker.asc

sudo chmod a+r /etc/apt/keyrings/docker.asc

. /etc/os-release

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
  ${VERSION_CODENAME} stable" |
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt update
```

## 5.2. Installer Docker

```bash
set -e

sudo apt install -y \
  docker-ce \
  docker-ce-cli \
  containerd.io \
  docker-buildx-plugin \
  docker-compose-plugin

sudo systemctl enable docker
sudo systemctl start docker

sudo docker version
sudo docker compose version

sudo docker run --rm hello-world
```

**Important :** les commandes Docker sont exécutées avec `sudo`. Ne donne pas le socket Docker aux agents IA. L'accès à Docker équivaut à un accès très privilégié à la machine.

Documentation : https://docs.docker.com/engine/install/ubuntu/

---

# 6. Installer Ollama

## 6.1. Installer Ollama

```bash
set -e

curl -fsSL https://ollama.com/install.sh | sh

sudo systemctl enable ollama
sudo systemctl restart ollama

ollama --version

systemctl status ollama --no-pager
```

## 6.2. Configurer les ressources GPU

Créer une surcharge systemd :

```bash
sudo mkdir -p /etc/systemd/system/ollama.service.d

sudo tee /etc/systemd/system/ollama.service.d/override.conf > /dev/null <<'EOF'
[Service]
Environment="OLLAMA_NUM_PARALLEL=1"
Environment="OLLAMA_MAX_LOADED_MODELS=1"
Environment="OLLAMA_KEEP_ALIVE=5m"
EOF

sudo systemctl daemon-reload

sudo systemctl restart ollama

systemctl status ollama --no-pager
```

Cette configuration privilégie l'utilisation séquentielle des modèles pour éviter de saturer la VRAM.

## 6.3. Vérifier l'API Ollama

```bash
curl -s http://127.0.0.1:11434/api/version | jq
```

---

# 7. Télécharger les modèles IA

## 7.1. Modèle généraliste

```bash
ollama pull qwen3.5:9b
```

Ce modèle sera utilisé pour :

- Analyse fonctionnelle.
- Analyse de besoins.
- Architecture logicielle.
- Planification.
- Raisonnement.
- Rédaction documentaire.

## 7.2. Modèle spécialisé programmation

```bash
ollama pull qwen2.5-coder:7b
```

Ce modèle sera utilisé pour :

- Analyse du code.
- Génération de code.
- Refactoring.
- Correction d'erreurs.
- Tests unitaires.

## 7.3. Modèle d'embedding

```bash
ollama pull nomic-embed-text
```

Il sera utilisé pour la recherche sémantique dans les documents et les projets.

## 7.4. Vérifier les modèles

```bash
ollama list
```

## 7.5. Tester le modèle généraliste

```bash
ollama run qwen3.5:9b "Explique le rôle d'un architecte logiciel dans un projet SaaS Java Spring Boot."
```

## 7.6. Tester le modèle de programmation

```bash
ollama run qwen2.5-coder:7b "Ecris une classe Java simple représentant un étudiant avec id, nom et prénom."
```

## 7.7. Vérifier l'utilisation du GPU

Pendant une génération :

```bash
watch -n 1 nvidia-smi
```

Si le modèle ne tient pas entièrement dans la VRAM, Ollama peut utiliser une partie de la mémoire système. Sur cette machine, éviter de lancer plusieurs générations lourdes en parallèle.

---

# 8. Installer PostgreSQL + pgvector et Valkey

## 8.1. Créer le fichier Docker Compose

```bash
cat > /opt/ai-factory/docker-compose.yml <<'EOF'
services:

  postgres:
    image: pgvector/pgvector:pg17
    container_name: ai-factory-postgres
    restart: unless-stopped
    environment:
      POSTGRES_DB: ${POSTGRES_DB}
      POSTGRES_USER: ${POSTGRES_USER}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}
    ports:
      - "127.0.0.1:5432:5432"
    volumes:
      - ./data/postgres:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U ${POSTGRES_USER} -d ${POSTGRES_DB}"]
      interval: 10s
      timeout: 5s
      retries: 10

  valkey:
    image: valkey/valkey:8-alpine
    container_name: ai-factory-valkey
    restart: unless-stopped
    command: ["sh", "-c", "exec valkey-server --requirepass \"$${VALKEY_PASSWORD}\""]
    environment:
      VALKEY_PASSWORD: ${VALKEY_PASSWORD}
    ports:
      - "127.0.0.1:6379:6379"
    volumes:
      - ./data/valkey:/data
    healthcheck:
      test: ["CMD-SHELL", "valkey-cli -a \"$${VALKEY_PASSWORD}\" ping | grep -q PONG"]
      interval: 10s
      timeout: 5s
      retries: 10
EOF
```

## 8.2. Démarrer les services

```bash
cd /opt/ai-factory

set -a
source .env
set +a

sudo docker compose up -d

sudo docker compose ps
```

## 8.3. Vérifier PostgreSQL

```bash
cd /opt/ai-factory

set -a
source .env
set +a

sudo docker exec -it ai-factory-postgres \
  psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" \
  -c "SELECT version();"
```

## 8.4. Activer pgvector

```bash
cd /opt/ai-factory

set -a
source .env
set +a

sudo docker exec ai-factory-postgres \
  psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" \
  -c "CREATE EXTENSION IF NOT EXISTS vector;"
```

Vérification :

```bash
sudo docker exec ai-factory-postgres \
  psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" \
  -c "SELECT extname FROM pg_extension WHERE extname='vector';"
```

## 8.5. Vérifier Valkey

```bash
cd /opt/ai-factory

set -a
source .env
set +a

sudo docker exec ai-factory-valkey \
  valkey-cli -a "$VALKEY_PASSWORD" ping
```

Résultat attendu : `PONG`.

---

# 9. Installer Python et LangGraph

## 9.1. Créer l'environnement Python

```bash
set -e

cd /opt/ai-factory/services/orchestrator

python3 -m venv .venv

source .venv/bin/activate

python -m pip install --upgrade pip setuptools wheel
```

## 9.2. Installer les dépendances

```bash
cat > /opt/ai-factory/services/orchestrator/requirements.txt <<'EOF'
fastapi
uvicorn[standard]
ollama
langgraph
langgraph-checkpoint-postgres
psycopg[binary,pool]
pydantic
pydantic-settings
python-dotenv
EOF

cd /opt/ai-factory/services/orchestrator

source .venv/bin/activate

pip install -r requirements.txt
```

## 9.3. Créer le fichier de configuration

```bash
cat > /opt/ai-factory/services/orchestrator/config.py <<'EOF'
import os

OLLAMA_HOST = os.getenv(
    "OLLAMA_HOST",
    "http://127.0.0.1:11434"
)

OLLAMA_MODEL = os.getenv(
    "OLLAMA_MODEL",
    "qwen3.5:9b"
)
EOF
```

## 9.4. Créer le premier orchestrateur LangGraph

Créer `app.py` :

```bash
cat > /opt/ai-factory/services/orchestrator/app.py <<'EOF'
from typing import TypedDict

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from ollama import AsyncClient
from langgraph.graph import StateGraph, START, END

from config import OLLAMA_HOST, OLLAMA_MODEL


app = FastAPI(
    title="AI Software Factory Orchestrator",
    version="1.0.0"
)

ollama_client = AsyncClient(host=OLLAMA_HOST)


class FactoryState(TypedDict):
    request: str
    role: str
    result: str


class FactoryRequest(BaseModel):
    request: str
    role: str = "architect"


async def agent_node(state: FactoryState):
    role = state["role"]

    instructions = {
        "analyst": (
            "Tu es un analyste fonctionnel senior. "
            "Analyse les besoins, les règles métier, "
            "les cas limites et les critères d'acceptation."
        ),
        "architect": (
            "Tu es un architecte logiciel senior. "
            "Propose une architecture claire, robuste, "
            "sécurisée, performante et maintenable."
        ),
        "developer": (
            "Tu es un développeur senior. "
            "Propose une implémentation structurée "
            "et explique les choix techniques."
        ),
        "reviewer": (
            "Tu es un reviewer senior. "
            "Identifie les risques, défauts, incohérences "
            "et améliorations possibles."
        ),
        "tester": (
            "Tu es un ingénieur QA senior. "
            "Propose des scénarios de test, "
            "des résultats attendus et des critères de validation."
        )
    }

    if role not in instructions:
        raise ValueError(f"Role inconnu: {role}")

    response = await ollama_client.chat(
        model=OLLAMA_MODEL,
        messages=[
            {
                "role": "system",
                "content": instructions[role]
            },
            {
                "role": "user",
                "content": state["request"]
            }
        ],
        options={
            "temperature": 0.2
        }
    )

    return {
        "result": response.message.content
    }


builder = StateGraph(FactoryState)

builder.add_node("agent", agent_node)

builder.add_edge(START, "agent")
builder.add_edge("agent", END)

graph = builder.compile()


@app.get("/health")
async def health():
    return {
        "status": "UP",
        "service": "orchestrator",
        "model": OLLAMA_MODEL
    }


@app.post("/api/agent/run")
async def run_agent(request: FactoryRequest):
    try:
        result = await graph.ainvoke({
            "request": request.request,
            "role": request.role,
            "result": ""
        })

        return {
            "role": request.role,
            "result": result["result"]
        }

    except Exception as exc:
        raise HTTPException(
            status_code=500,
            detail=str(exc)
        )
EOF
```

## 9.5. Tester l'orchestrateur

```bash
cd /opt/ai-factory/services/orchestrator

source .venv/bin/activate

set -a
source /opt/ai-factory/.env
set +a

uvicorn app:app --host 127.0.0.1 --port 8000
```

Garder ce terminal ouvert pour le premier test.

Ouvrir un deuxième terminal :

```bash
curl -s http://127.0.0.1:8000/health | jq
```

Tester l'agent Architect :

```bash
curl -s -X POST \
  http://127.0.0.1:8000/api/agent/run \
  -H "Content-Type: application/json" \
  -d '{
    "role": "architect",
    "request": "Propose une architecture SaaS multi-tenant pour une application de gestion scolaire."
  }' | jq
```

Tester les autres rôles :

```bash
for ROLE in analyst architect developer reviewer tester
do
  echo "========== $ROLE =========="

  curl -s -X POST \
    http://127.0.0.1:8000/api/agent/run \
    -H "Content-Type: application/json" \
    -d "{\"role\":\"$ROLE\",\"request\":\"Analyse une fonctionnalité de réservation de cantine dans un logiciel scolaire.\"}" |
    jq -r '.result'
done
```

À ce stade, les rôles sont disponibles, mais ils fonctionnent indépendamment. Le workflow multi-agents complet sera construit dans une phase ultérieure.

---

# 10. Démarrer automatiquement l'orchestrateur

Créer un service systemd :

```bash
sudo tee /etc/systemd/system/ai-factory-orchestrator.service > /dev/null <<EOF
[Unit]
Description=AI Factory Orchestrator
After=network.target ollama.service docker.service
Wants=ollama.service

[Service]
Type=simple
User=$USER
WorkingDirectory=/opt/ai-factory/services/orchestrator
EnvironmentFile=/opt/ai-factory/.env
ExecStart=/opt/ai-factory/services/orchestrator/.venv/bin/uvicorn app:app --host 127.0.0.1 --port 8000
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload

sudo systemctl enable ai-factory-orchestrator

sudo systemctl start ai-factory-orchestrator

sudo systemctl status ai-factory-orchestrator --no-pager
```

Tester :

```bash
curl -s http://127.0.0.1:8000/health | jq
```

Consulter les logs :

```bash
sudo journalctl -u ai-factory-orchestrator -f
```

---

# 11. Installer Java et Spring Boot Control Plane

Le Control Plane sera responsable de la gestion des projets, des utilisateurs, des workflows, des permissions et de l'historique.

## 11.1. Installer Java 21

```bash
set -e

sudo apt update

sudo apt install -y openjdk-21-jdk maven

java -version

mvn -version
```

## 11.2. Générer le projet Spring Boot

```bash
set -e

mkdir -p /opt/ai-factory/services/control-plane

cd /opt/ai-factory/services/control-plane

curl -fL \
  "https://start.spring.io/starter.zip?type=maven-project&language=java&groupId=eu.isygo.ai&artifactId=ai-factory-control-plane&name=ai-factory-control-plane&packageName=eu.isygo.ai.controlplane&javaVersion=21&dependencies=web,actuator,validation" \
  -o control-plane.zip

unzip -o control-plane.zip

rm control-plane.zip

mvn -version
```

## 11.3. Créer le contrôleur de santé

```bash
mkdir -p \
  /opt/ai-factory/services/control-plane/src/main/java/eu/isygo/ai/controlplane/api

cat > /opt/ai-factory/services/control-plane/src/main/java/eu/isygo/ai/controlplane/api/HealthController.java <<'EOF'
package eu.isygo.ai.controlplane.api;

import java.util.Map;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class HealthController {

    @GetMapping("/api/health")
    public Map<String, String> health() {
        return Map.of(
            "status", "UP",
            "service", "ai-factory-control-plane"
        );
    }
}
EOF
```

## 11.4. Construire et démarrer le backend

```bash
cd /opt/ai-factory/services/control-plane

mvn clean package -DskipTests
```

Démarrer :

```bash
java -jar target/ai-factory-control-plane-0.0.1-SNAPSHOT.jar
```

Dans un autre terminal :

```bash
curl -s http://127.0.0.1:8080/api/health | jq
```

Le Control Plane est maintenant initialisé avec un premier endpoint de santé. Les fonctionnalités métier seront ajoutées progressivement.

---

# 12. Organisation des agents

L'architecture logique des agents doit être la suivante.

| Agent | Responsabilité |
|---|---|
| Product Owner | Comprendre la demande et définir le périmètre |
| Business Analyst | Définir les règles métier et scénarios |
| Solution Architect | Définir l'architecture globale |
| Technical Architect | Définir les choix techniques |
| Developer | Implémenter les changements |
| Code Reviewer | Contrôler la qualité du code |
| QA Engineer | Construire les tests |
| Security Reviewer | Contrôler les risques de sécurité |
| Documentation Agent | Produire les documents |

Chaque agent doit posséder :

- Une mission claire.
- Un prompt système versionné.
- Des entrées et sorties structurées.
- Des outils autorisés.
- Des limites d'accès.
- Des critères de validation.

Ne pas créer immédiatement neuf services indépendants. Commencer par des rôles logiques dans un même orchestrateur.

---

# 13. Workflow multi-agents cible

Le workflow final devra suivre cette logique :

```text
START
  |
  v
Analyse de la demande
  |
  v
Business Analyst
  |
  v
Validation des exigences
  |
  v
Solution Architect
  |
  v
Validation architecture
  |
  v
Technical Architect
  |
  v
Plan d'implémentation
  |
  v
Approbation humaine
  |
  v
Developer
  |
  v
Code Reviewer
  |
  +------> Rejet : retour Developer
  |
  v
QA Engineer
  |
  +------> Echec : retour Developer
  |
  v
Validation humaine
  |
  v
Documentation
  |
  v
END
```

LangGraph devra gérer :

- Les transitions conditionnelles.
- Les reprises après erreur.
- La persistance des workflows.
- Les interruptions pour validation humaine.
- Les limites de nombre d'itérations.
- Les délais d'exécution.
- La traçabilité des décisions.

Les changements de code, commits et opérations ayant un impact important devront nécessiter une approbation explicite.

---

# 14. Gestion des projets Git

Créer un répertoire de projets :

```bash
mkdir -p /opt/ai-factory/projects

mkdir -p /opt/ai-factory/projects/workspaces

mkdir -p /opt/ai-factory/projects/artifacts

mkdir -p /opt/ai-factory/projects/reports
```

Pour chaque projet, prévoir :

```text
projects/
  edyra/
    repository/
    workspaces/
      feature-001/
      feature-002/
    artifacts/
      specifications/
      architecture/
      tests/
      reports/
```

Les agents ne doivent jamais travailler directement sur la branche principale.

Chaque tâche doit utiliser :

- Une branche dédiée.
- Un workspace isolé.
- Un historique des modifications.
- Des tests avant proposition de fusion.
- Une validation humaine avant intégration.

Exemple de création d'un worktree, à exécuter uniquement après avoir cloné le dépôt EDYRA :

```bash
cd /opt/ai-factory/projects/edyra/repository

git worktree add \
  ../workspaces/feature-001 \
  -b feature/ai-factory-feature-001
```

Ne pas remplacer un dépôt existant ni écraser les branches existantes.

---

# 15. Exécution sécurisée du code

L'AI Factory ne doit jamais donner un accès administrateur à l'agent développeur.

Principes obligatoires :

1. Le modèle IA ne reçoit pas le socket Docker.
2. Les commandes sont exécutées dans des conteneurs temporaires.
3. Les conteneurs utilisent un utilisateur non privilégié.
4. Les ressources CPU, RAM et temps sont limitées.
5. Les secrets ne sont jamais injectés dans les prompts.
6. Les accès réseau sont limités.
7. Les résultats sont collectés dans un répertoire contrôlé.
8. Les opérations Git sont limitées au workspace de la tâche.

### Test manuel d'un environnement isolé

```bash
sudo docker run --rm \
  --network none \
  --memory 2g \
  --cpus 2 \
  --pids-limit 128 \
  --read-only \
  --tmpfs /tmp:rw,noexec,nosuid,size=256m \
  --user 65534:65534 \
  python:3.13-slim \
  python --version
```

Ce test valide uniquement la capacité à démarrer un conteneur isolé.

Le véritable Runner devra être développé comme un service séparé, avec une API limitée aux opérations autorisées. Ne pas exposer directement Docker à l'orchestrateur.

---

# 16. Recherche documentaire et RAG

La base vectorielle permettra de rechercher :

- Les spécifications fonctionnelles.
- Les documents d'architecture.
- Les classes Java.
- Les interfaces API.
- Les règles métier.
- Les décisions techniques.
- Les tickets et rapports de tests.

Pipeline :

```text
Document
   |
Extraction
   |
Nettoyage
   |
Découpage en chunks
   |
Embedding Ollama
   |
PostgreSQL + pgvector
   |
Recherche sémantique
   |
Contexte transmis à l'agent
```

**Attention :** la dimension du vecteur PostgreSQL doit correspondre exactement à la dimension renvoyée par le modèle d'embedding. Ne pas fixer arbitrairement `vector(768)`.

Le système devra également conserver les références aux documents sources, les versions, les dates et les droits d'accès.

---

# 17. Monitoring et exploitation

Les services principaux doivent être contrôlables avec les commandes suivantes.

### État Docker

```bash
sudo docker compose \
  -f /opt/ai-factory/docker-compose.yml \
  ps
```

### Logs Docker

```bash
sudo docker compose \
  -f /opt/ai-factory/docker-compose.yml \
  logs --tail=100
```

### État Ollama

```bash
systemctl status ollama --no-pager
```

### État Orchestrator

```bash
systemctl status ai-factory-orchestrator --no-pager
```

### Logs Orchestrator

```bash
sudo journalctl \
  -u ai-factory-orchestrator \
  -n 100 \
  --no-pager
```

### GPU

```bash
nvidia-smi
```

### Mémoire

```bash
free -h
```

### Disque

```bash
df -h
```

---

# 18. Sauvegarde

Créer un script de sauvegarde PostgreSQL :

```bash
sudo mkdir -p /opt/ai-factory/backups

cat > /opt/ai-factory/backup-postgres.sh <<'EOF'
#!/usr/bin/env bash

set -euo pipefail

cd /opt/ai-factory

set -a
source .env
set +a

BACKUP_FILE="/opt/ai-factory/backups/postgres-$(date +%Y%m%d-%H%M%S).sql"

sudo docker exec ai-factory-postgres \
  pg_dump -U "$POSTGRES_USER" "$POSTGRES_DB" \
  > "$BACKUP_FILE"

gzip "$BACKUP_FILE"

echo "BACKUP TERMINE"
EOF

chmod 700 /opt/ai-factory/backup-postgres.sh
```

Exécuter :

```bash
/opt/ai-factory/backup-postgres.sh
```

Vérifier :

```bash
ls -lh /opt/ai-factory/backups
```

Les sauvegardes doivent ensuite être copiées sur un autre disque ou un stockage distant. Une sauvegarde sur le même NVMe ne protège pas contre une panne du disque.

---

# 19. Vérification globale de l'installation

Créer un script :

```bash
cat > /opt/ai-factory/health-check.sh <<'EOF'
#!/usr/bin/env bash

set -u

echo "=================================="
echo "       AI FACTORY HEALTH CHECK"
echo "=================================="

check() {
    LABEL="$1"
    COMMAND="$2"

    if eval "$COMMAND" >/dev/null 2>&1; then
        echo "[OK] $LABEL"
    else
        echo "[ERROR] $LABEL"
    fi
}

check "NVIDIA" "nvidia-smi"
check "OLLAMA" "systemctl is-active ollama"
check "OLLAMA API" "curl -fsS http://127.0.0.1:11434/api/version"
check "POSTGRES" "sudo docker exec ai-factory-postgres pg_isready"
check "VALKEY" "sudo docker inspect --format '{{.State.Health.Status}}' ai-factory-valkey | grep healthy"
check "ORCHESTRATOR" "curl -fsS http://127.0.0.1:8000/health"
check "CONTROL PLANE" "curl -fsS http://127.0.0.1:8080/actuator/health"

echo "=================================="
echo "          CHECK COMPLETE"
echo "=================================="
EOF

chmod +x /opt/ai-factory/health-check.sh
```

Exécuter :

```bash
/opt/ai-factory/health-check.sh
```

Les erreurs du Control Plane sont normales si tu n'as pas encore démarré son application.

---

# 20. Premier scénario réel : EDYRA

Le premier objectif ne doit pas être de laisser l'IA modifier automatiquement EDYRA.

Il faut commencer par une tâche contrôlée, sans écriture dans le dépôt.

### Scénario

Demande :

« Analyser l'évolution du module de réservation de cantine d'EDYRA. Étudier les impacts fonctionnels, techniques, les entités, les services, les API, les scénarios de test et les risques de régression. »

### Travail attendu

**Agent 1 — Business Analyst**

- Comprendre la demande.
- Identifier les règles métier.
- Décrire les scénarios.
- Définir les critères d'acceptation.

**Agent 2 — Solution Architect**

- Étudier l'architecture existante.
- Identifier les composants impactés.
- Vérifier la réutilisabilité.
- Proposer les adaptations.

**Agent 3 — Technical Architect**

- Étudier les entités.
- Étudier les services.
- Étudier les API.
- Identifier les changements techniques.

**Agent 4 — QA Engineer**

- Définir les tests fonctionnels.
- Définir les tests de non-régression.
- Définir les tests limites.
- Définir les résultats attendus.

**Agent 5 — Reviewer**

- Vérifier la cohérence.
- Identifier les omissions.
- Vérifier les critères d'acceptation.
- Produire les réserves.

### Livrables attendus

```text
EDYRA/
  analysis/
    business-analysis.md
    functional-specification.md
    architecture-analysis.md
    technical-impact.md
    implementation-plan.md
    test-strategy.md
    risk-analysis.md
    final-review.md
```

La première validation doit porter sur la qualité de ces livrables. Les agents ne doivent pas modifier le code source à ce stade.

---

# 21. Plan de réalisation

| Phase | Objectif | Résultat |
|---|---|---|
| 1 | Ubuntu, NVIDIA, Docker | Infrastructure installée |
| 2 | Ollama et modèles | IA locale fonctionnelle |
| 3 | PostgreSQL et Valkey | Persistance opérationnelle |
| 4 | FastAPI et LangGraph | Premier agent opérationnel |
| 5 | Spring Boot | Control Plane initialisé |
| 6 | Multi-agents | Workflow complet |
| 7 | RAG | Connaissance des projets |
| 8 | Git et Runner | Exécution contrôlée |
| 9 | Interface de pilotage | Gestion des tâches |
| 10 | Monitoring et sauvegardes | Exploitation |
| 11 | Pilote EDYRA | Validation fonctionnelle |
| 12 | Industrialisation | Plateforme évolutive |

---

# 22. Critères de validation finaux

La première version de l'AI Software Factory sera considérée comme opérationnelle lorsque :

- [ ] Ubuntu fonctionne correctement.
- [ ] La RTX 3060 est reconnue.
- [ ] Ollama utilise le GPU.
- [ ] Les modèles sont disponibles.
- [ ] PostgreSQL est opérationnel.
- [ ] pgvector est activé.
- [ ] Valkey est opérationnel.
- [ ] FastAPI répond.
- [ ] LangGraph exécute un agent.
- [ ] Spring Boot répond.
- [ ] Les logs sont accessibles.
- [ ] Les sauvegardes fonctionnent.
- [ ] Les agents ne disposent pas d'accès administrateur.
- [ ] Le workflow EDYRA produit les livrables attendus.
- [ ] Aucun code EDYRA n'est modifié sans approbation.

---

# 23. Documentation officielle

- Ubuntu : https://ubuntu.com/
- Ubuntu NVIDIA : https://ubuntu.com/server/docs/how-to/graphics/install-nvidia-drivers/
- Docker : https://docs.docker.com/engine/install/ubuntu/
- Ollama : https://docs.ollama.com/
- Ollama GPU : https://docs.ollama.com/gpu/
- LangGraph : https://docs.langchain.com/oss/python/langgraph/overview
- FastAPI : https://fastapi.tiangolo.com/
- Spring Boot : https://spring.io/projects/spring-boot
- PostgreSQL : https://www.postgresql.org/docs/
- pgvector : https://github.com/pgvector/pgvector
- Valkey : https://valkey.io/
- Git : https://git-scm.com/doc

---

**Fin du guide — AI Software Factory v1.0**

Ce document décrit une première plateforme fonctionnelle et son chemin d'évolution. Les composants avancés (workflow multi-agents persistant, RAG complet, Runner sécurisé, interface de pilotage et intégration EDYRA) restent des développements à réaliser : ils ne sont pas automatiquement installés par les commandes de cette première version.
