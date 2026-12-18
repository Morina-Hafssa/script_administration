# supprimer_comptes.sh — Supprime les comptes du CSV, après archivage du home.
# Usage : sudo ./supprimer_comptes.sh <fichier.csv>

set -euo pipefail
IFS=$'\n\t'

fichier_log="/var/log/supprimer_comptes.log"
dossier_archives="/var/backups/comptes_supprimes"

log() {
    local niveau="$1"; shift
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$niveau] $*" | tee -a "$fichier_log" >&2
}

if [[ $EUID -ne 0 ]]; then
    echo "Erreur : root requis." >&2
    exit 1
fi

if [[ $# -ne 1 || ! -r "$1" ]]; then
    echo "Usage : sudo $0 <fichier.csv>" >&2
    exit 2
fi

csv_file="$1"
mkdir -p "$dossier_archives"
chmod 700 "$dossier_archives"

while IFS=';' read -r login _ _ _ || [[ -n "${login:-}" ]]; do
    [[ "$login" == "login" || -z "$login" ]] && continue

    if ! id "$login" &>/dev/null; then
        log INFO "Compte inexistant, ignoré : $login"
        continue
    fi
    uid="$(id -u "$login")"
    if (( uid < 1000 )); then
        log WARN "Compte système (UID=$uid), ignoré : $login"
        continue
    fi
    ts="$(date '+%Y-%m-%d_%H-%M-%S')"
    archive="$dossier_archives/${login}_${ts}.tar.gz"

    if tar -czf "$archive" "/home/$login" 2>>"$fichier_log"; then
        log INFO "Home archivé : $archive"
    else
        log ERROR "Échec d'archivage de /home/$login, suppression annulée."
        continue
    fi

    if userdel -r "$login" 2>>"$fichier_log"; then
        log INFO "Compte supprimé : $login"
    else
        log ERROR "Échec de suppression : $login"
    fi
done < "$csv_file"

exit 0