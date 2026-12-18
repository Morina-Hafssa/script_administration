#!/usr/bin/env bash
# nettoie les comptes créés pendant les tests.
# Usage : sudo ./nettoyage_test.sh <fichier.csv>


set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Erreur : root requis." >&2
    exit 1
fi

if [[ $# -ne 1 || ! -r "$1" ]]; then
    echo "Usage : sudo $0 <fichier.csv>" >&2
    exit 2
fi

while IFS=';' read -r login _ _ _ || [[ -n "${login:-}" ]]; do
    [[ "$login" == "login" || -z "$login" ]] && continue
    if id "$login" &>/dev/null; then
        userdel -r "$login" 2>/dev/null || true
        echo "Supprimé : $login"
    fi
done < "$1"