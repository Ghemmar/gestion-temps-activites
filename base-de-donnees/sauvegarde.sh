#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

DOSSIER="${DOSSIER_SAUVEGARDES:-/var/backups/gta}"
JOURS="${JOURS_CONSERVATION:-7}"
mkdir -p "$DOSSIER"

FICHIER="$DOSSIER/gta_$(date +%Y-%m-%d_%H%M).dump"
trap 'rm -f "$FICHIER.tmp"' EXIT

docker compose exec -T postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d gestion_activite --format=custom' > "$FICHIER.tmp"
test -s "$FICHIER.tmp"
mv "$FICHIER.tmp" "$FICHIER"

find "$DOSSIER" -name 'gta_*.dump' -mtime +"$JOURS" -delete

echo "$(date '+%Y-%m-%d %H:%M:%S') sauvegarde terminée : $FICHIER ($(du -h "$FICHIER" | cut -f1))"
