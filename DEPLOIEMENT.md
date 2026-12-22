# Procédure de déploiement de GTA

Cette procédure permet d'installer toute la plateforme (base de données, authentification, API, interface) sur une machine vide avec Docker.

## 1. Prérequis

- Docker Desktop (ou Docker Engine) avec Docker Compose, lancé.
- Les ports 5173, 8080, 8081 et 5432 libres sur la machine.
- Environ 3 Go d'espace disque pour les images.

## 2. Configuration

1. Copier le fichier d'exemple des variables d'environnement :
   `cp .env.example .env`
2. Ouvrir `.env` et remplacer les valeurs `changer-ce-mot-de-passe`. Ne jamais enregistrer `.env` dans Git.
3. La valeur de `KEYCLOAK_ADMIN_CLIENT_SECRET` doit être identique au champ `secret` du client `gestion-activite-admin` dans `keycloak/realm-gestion_activite.json`.

| Variable | Rôle |
|---|---|
| `DB_USER`, `DB_PASSWORD` | Compte et mot de passe PostgreSQL |
| `KEYCLOAK_ADMIN_USER`, `KEYCLOAK_ADMIN_PASSWORD` | Compte administrateur de la console Keycloak |
| `KEYCLOAK_ADMIN_CLIENT_SECRET` | Secret du compte de service utilisé par l'API pour attribuer des rôles |
| `MAIL_USERNAME`, `MAIL_PASSWORD` | Messagerie (optionnel) |

## 3. Démarrage

```
docker compose up --build -d
```

Au premier démarrage :

1. PostgreSQL crée la base `gestion_activite` et exécute `base-de-donnees/01_creation_schema.sql`.
2. Keycloak importe le realm `gestion_activite` (rôles, clients, comptes de démonstration) depuis `keycloak/`.
3. L'API Spring Boot démarre et se connecte à la base et à Keycloak.
4. L'interface React est servie par nginx.

## 4. Vérifications

| Vérification | Adresse | Résultat attendu |
|---|---|---|
| Interface | http://localhost:5173 | Redirection vers la page de connexion Keycloak |
| Console Keycloak | http://localhost:8080 | Connexion avec le compte administrateur du `.env` |
| API (documentation Swagger) | http://localhost:8081/swagger-ui.html | Liste des endpoints |
| Conteneurs | `docker compose ps` | 4 services « running » (postgres « healthy ») |
| Journaux de l'API | `docker compose logs backend` | « Started BackendApplication » |

Les comptes de démonstration (administrateur, manager, collaborateur) sont définis dans `keycloak/realm-gestion_activite.json`. Les changer ou les supprimer avant tout usage réel.

## 5. Données et comptes de démonstration

Au premier démarrage, la base est remplie avec `base-de-donnees/02_jeu_de_donnees.sql` (5 utilisateurs, projets, CRA, congés, jours fériés 2026). Trois utilisateurs ont un compte Keycloak dont l'identifiant correspond à la base :

| Compte Keycloak | Rôle | Nom dans l'application |
|---|---|---|
| `admin.demo` | ADMIN | Claire Martin |
| `manager.demo` | MANAGER et COLLABORATEUR | Paul Bernard |
| `collab.demo` | COLLABORATEUR | Jean Dupont |

Le mot de passe de démonstration est défini dans `keycloak/realm-gestion_activite.json`. L'application ne crée pas d'utilisateur à la connexion : un compte Keycloak sans ligne correspondante dans la table `utilisateur` (même `keycloak_id`) affiche une page d'accueil sans nom.

Pour une installation réelle, retirer le montage de `02_jeu_de_donnees.sql` dans `docker-compose.yml`. Les scripts d'initialisation ne s'exécutent qu'au premier démarrage d'un volume vide : pour les rejouer, utiliser `docker compose down -v`.

## 6. Arrêt, mise à jour et remise à zéro

| Action | Commande |
|---|---|
| Arrêter | `docker compose stop` |
| Redémarrer | `docker compose start` |
| Mettre à jour après un changement de code | `docker compose up --build -d` |
| Tout supprimer, y compris les données | `docker compose down -v` |

## 7. Environnements

| Environnement | Usage | Configuration |
|---|---|---|
| Développement | Poste du développeur : IntelliJ et `npm run dev`, base locale | `application-local.yaml` (exclu de Git) |
| Test / intégration | Pipeline Jenkins : tests avec base H2 en mémoire | Profil Spring `test` |
| Démonstration / recette | `docker compose` sur une machine unique | Fichier `.env` |
| Production (cible) | Serveur dédié : HTTPS, base sauvegardée, compte PostgreSQL limité `gta_app` | Variables d'environnement, secrets hors dépôt |

## 8. Intégration continue (Jenkins)

Chaque dépôt a son `Jenkinsfile` :

- **back-end** : compilation et tests (`mvn verify`), publication du rapport de tests, analyse SonarQube optionnelle, archivage du livrable, construction de l'image Docker.
- **front-end** : installation (`npm ci`), analyse ESLint, build de production, construction de l'image Docker.

## 9. Dépannage

| Symptôme | Piste |
|---|---|
| `docker compose` refuse de démarrer et cite une variable manquante | Le fichier `.env` n'existe pas ou une variable est vide |
| Connexion impossible, retour 401 de l'API | Vérifier que l'API et le navigateur utilisent la même adresse Keycloak (`localhost:8080`) |
| L'API ne démarre pas | `docker compose logs backend` : base inaccessible ou mot de passe différent de celui du premier démarrage (supprimer le volume avec `down -v`) |
| Page blanche après une modification du front | Reconstruire l'image : `docker compose up --build -d frontend` |

## 10. Sauvegarde et restauration de la base

Deux scripts sont fournis dans `base-de-donnees/`. Ils se lancent depuis n'importe quel dossier et utilisent le compte PostgreSQL du conteneur : aucun mot de passe n'est écrit dans les scripts.

### Sauvegarde

```
sh base-de-donnees/sauvegarde.sh
```

- Crée un fichier `gta_AAAA-MM-JJ_HHMM.dump` (format `pg_dump` personnalisé, compressé) dans `/var/backups/gta`.
- Supprime les sauvegardes de plus de 7 jours.
- Variables facultatives : `DOSSIER_SAUVEGARDES` (dossier cible) et `JOURS_CONSERVATION` (durée de conservation).

### Sauvegarde automatique chaque nuit à 2 h

Sur le serveur Linux, ajouter cette ligne avec `crontab -e` (adapter le chemin du projet) :

```
0 2 * * * /opt/gta/base-de-donnees/sauvegarde.sh >> /var/log/gta_sauvegarde.log 2>&1
```

Copier ensuite le dossier des sauvegardes sur un autre serveur ou un stockage externe (par exemple avec `rsync`) : une sauvegarde gardée sur le même serveur que la base est perdue avec lui.

### Restauration

```
sh base-de-donnees/restauration.sh /var/backups/gta/gta_2026-11-18_0200.dump
```

- Demande de taper `OUI`, arrête l'API, recrée la base `gestion_activite`, restaure la sauvegarde, puis redémarre l'API.
- Pour vérifier une sauvegarde sans toucher à la base réelle, la restaurer dans une base de test :

```
sh base-de-donnees/restauration.sh /var/backups/gta/gta_2026-11-18_0200.dump gta_test_restauration
```

### Test de la procédure

Faire régulièrement une restauration dans une base de test, puis comparer le nombre de lignes de chaque table avec la base réelle. Une sauvegarde qui n'a jamais été restaurée n'est pas une sauvegarde fiable.
