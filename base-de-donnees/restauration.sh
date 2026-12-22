#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

FICHIER="${1:?Usage : restauration.sh <fichier.dump> [base_cible]}"
CIBLE="${2:-gestion_activite}"

case "$CIBLE" in
  ''|*[!a-z0-9_]*) echo "Nom de base invalide : $CIBLE"; exit 1 ;;
esac
test -s "$FICHIER" || { echo "Fichier de sauvegarde introuvable ou vide : $FICHIER"; exit 1; }

if [ "$CIBLE" = "gestion_activite" ]; then
  printf "La base %s va être remplacée par %s. Tapez OUI pour continuer : " "$CIBLE" "$FICHIER"
  read -r reponse
  [ "$reponse" = "OUI" ] || { echo "Restauration annulée"; exit 1; }
  docker compose stop backend
fi

docker compose exec -T postgres sh -c "dropdb -U \"\$POSTGRES_USER\" --if-exists --force $CIBLE && createdb -U \"\$POSTGRES_USER\" $CIBLE"
docker compose exec -T postgres sh -c "pg_restore -U \"\$POSTGRES_USER\" -d $CIBLE --no-owner --exit-on-error" < "$FICHIER"

if [ "$CIBLE" = "gestion_activite" ]; then
  docker compose start backend
fi

echo "$(date '+%Y-%m-%d %H:%M:%S') restauration terminée dans la base $CIBLE"
