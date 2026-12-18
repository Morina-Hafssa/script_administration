# sauvegarde_homes.sh — Sauvegarde rotation des homes étudiants et /srv/groupes.
# Usage : sudo ./sauvegarde_homes.sh

set -euo pipefail
IFS=$'\n\t'

dossier_backup="/var/backups/etudiants"
fichier_log="/var/log/sauvegarde_homes.log"
retention=7


log() {
    local niveau="$1"; shift
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$niveau] $*" | tee -a "$fichier_log" >&2
}


if [[ $EUID -ne 0 ]]; then
    echo "Erreur : ce script doit être lancé en root." >&2
    exit 1
fi

mkdir -p "$dossier_backup"
chmod 700 "$dossier_backup"

# --- Construction de la liste des sources ---
# On archive uniquement les homes des étudiants (on saute le compte admin
# ("morena" c'est mon compte admin) dont le home contient 67 Go de données personnelles non liées
# aux étudiants + le répertoire partagé /srv/groupes.
sources=()
for d in /home/*/; do
    user="$(basename "$d")"
    # on saute le compte admin
    [[ "$user" == "morena" ]] && continue
    sources+=("$d")
done
[[ -d /srv/groupes ]] && sources+=("/srv/groupes")

# Il faut au moins une source à archiver
if [[ ${#sources[@]} -eq 0 ]]; then
    log ERROR "Aucune source à sauvegarder (ni homes étudiants, ni /srv/groupes)."
    exit 1
fi

timestamp="$(date '+%Y-%m-%d_%H-%M-%S')"
archive="$dossier_backup/backup_etudiants_${timestamp}.tar.gz"

log INFO "Début de la sauvegarde vers $archive"
log INFO "Sources : ${sources[*]}"

# --warning=no-file-changed : évite un code non nul si un fichier bouge pendant l'archivage
exclusions=(
    --exclude='*/.cache'
    --exclude='*/node_modules'
    --exclude='*/.local/share/Trash'
    --exclude='*.tgz'
    --exclude='*.run'
)

# Création de l'archive avec exclusions
if timeout 600 tar --warning=no-file-changed \
    "${exclusions[@]}" \
    -czf "$archive" "${sources[@]}" 2>>"$fichier_log"; then
    log INFO "Archive créée : $(basename "$archive") ($(du -h "$archive" | cut -f1))"
else
    log ERROR "Échec de la création de l'archive."
    exit 2
fi

# rotation : ne garder que les $retention dernières archives
cd "$dossier_backup"
find . -maxdepth 1 -name 'backup_etudiants_*.tar.gz' -printf '%T@ %p\n' 2>/dev/null \
    | sort -rn \
    | tail -n +$((retention + 1)) \
    | cut -d' ' -f2- \
    | while read -r old; do
        rm -f "$old"
        log INFO "Ancienne archive supprimée : $old"
    done
cd - >/dev/null

nb_archives=$(find "$dossier_backup" -maxdepth 1 -name 'backup_etudiants_*.tar.gz' 2>/dev/null | wc -l)
log INFO "Sauvegarde terminée. $nb_archives archive(s) en place."
exit 0