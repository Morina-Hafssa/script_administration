#!/usr/bin/env bash
#
# creer_comptes.sh — Création des comptes étudiants depuis un CSV.
#
# Usage : sudo ./creer_comptes.sh [-n] [-h] <fichier.csv>

# arrêt à la première erreur, variable non définie, pipe qui échoue
set -euo pipefail
IFS=$'\n\t'

# chemins utilisés par le script
fichier_log="/var/log/creer_comptes.log"
fichier_id="/var/log/identifiants_initiaux.txt"
dossier_groupes="/srv/groupes"

# compteurs pour le bilan final
simulation=0
nb_crees=0
nb_ignores=0
nb_erreurs=0


# écrit une ligne dans le journal, avec la date
log() {
    local niveau="$1"; shift
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$niveau] $*" | tee -a "$fichier_log" >&2
}


usage() {
    cat <<EOF
Usage : sudo $0 [-n] [-h] <fichier.csv>

  -n    Mode simulation (aucune modification).
  -h    Affiche cette aide.

Création des comptes étudiants à partir d'un CSV (séparateur ';').
Journal : $fichier_log
Identifiants initiaux : $fichier_id (droits 600, root uniquement)
EOF
}


# génère un mot de passe de 12 caractères alphanumériques
# (openssl rand -base64 sort parfois des / et + qui cassent chpasswd,
#  donc je filtre)
gen_password() {
    openssl rand -base64 12 | tr -d '/+=\n' | cut -c1-12
}


# crée le répertoire partagé d'un groupe (avec SGID)
creer_repertoire_groupe() {
    local groupe="$1"
    local rep="$dossier_groupes/$groupe"

    if [[ -d "$rep" ]]; then
        log INFO "Répertoire groupe déjà existant : $rep"
        return 0
    fi

    if (( simulation )); then
        log SIM "  -> mkdir -p $rep ; chgrp $groupe $rep ; chmod 2770 $rep"
        return 0
    fi

    mkdir -p "$rep"
    chgrp "$groupe" "$rep"
    # 2770 = SGID + rwx user + rwx group + rien pour other
    chmod 2770 "$rep"
    log INFO "Répertoire groupe créé : $rep (SGID, 2770)"
}


# traite une ligne du CSV : crée le groupe, puis le compte
creer_etudiant() {
    local login="$1"
    local nom="$2"
    local prenom="$3"
    local groupe="$4"

    # ligne vide ou incomplète -> on ignore
    if [[ -z "$login" || -z "$nom" || -z "$prenom" || -z "$groupe" ]]; then
        log WARN "Ligne incomplète ignorée : $login;$nom;$prenom;$groupe"
        ((nb_erreurs++)) || true
        return
    fi

    # vire un éventuel \r de fin de ligne (fichier venu de Windows)
    groupe="${groupe%$'\r'}"

    # bonus : vérification du format du login
    if [[ ! "$login" =~ ^[a-z0-9]{3,16}$ ]]; then
        log WARN "Login invalide ignoré : '$login'"
        ((nb_erreurs++)) || true
        return
    fi

    local nom_complet="$prenom $nom"

    # --- groupe ---
    if ! getent group "$groupe" >/dev/null 2>&1; then
        if (( simulation )); then
            log SIM "  -> groupadd $groupe"
        else
            groupadd "$groupe"
            log INFO "Groupe créé : $groupe"
        fi
    fi

    # --- répertoire de groupe ---
    if (( simulation )) && ! getent group "$groupe" >/dev/null 2>&1; then
        log SIM "  -> création du répertoire /srv/groupes/$groupe prévue"
    else
        creer_repertoire_groupe "$groupe"
    fi

    # --- compte déjà existant ? ---
    if id "$login" &>/dev/null; then
        log INFO "Compte déjà existant, ignoré : $login"
        ((nb_ignores++)) || true
        return
    fi

    # --- création du compte ---
    if (( simulation )); then
        log SIM "  -> useradd -m -s /bin/bash -c '$nom_complet' -g '$groupe' '$login'"
        log SIM "  -> mot de passe aléatoire + chage -d 0"
        log SIM "  -> chmod 700 /home/$login"
        ((nb_crees++)) || true
        return
    fi

    if ! useradd -m -s /bin/bash -c "$nom_complet" -g "$groupe" "$login"; then
        log ERROR "Échec de création du compte : $login"
        ((nb_erreurs++)) || true
        return
    fi

    # mot de passe
    local mdp
    mdp="$(gen_password)"
    if ! echo "$login:$mdp" | chpasswd; then
        log ERROR "Échec du mot de passe pour : $login"
        ((nb_erreurs++)) || true
        return
    fi

    # force le changement à la première connexion
    chage -d 0 "$login"

    # droits du home
    chmod 700 "/home/$login"

    log INFO "Compte créé : $login (groupe : $groupe, nom : $nom_complet)"
    ((nb_crees++)) || true

    # écrit le mot de passe dans le fichier root-only (PAS dans le journal)
    echo "$login;$mdp" >> "$fichier_id"
}




while getopts ":nh" opt; do
    case "$opt" in
        n) simulation=1 ;;
        h) usage; exit 0 ;;
        \?) echo "Option inconnue : -$OPTARG" >&2; usage; exit 2 ;;
        :)  echo "L'option -$OPTARG nécessite un argument." >&2; usage; exit 2 ;;
    esac
done
shift $((OPTIND - 1))

# il faut être root
if [[ $EUID -ne 0 ]]; then
    echo "Erreur : ce script doit être lancé en root." >&2
    exit 1
fi

# il faut un fichier CSV en argument
if [[ $# -ne 1 ]]; then
    usage
    exit 2
fi

csv_file="$1"
if [[ ! -f "$csv_file" || ! -r "$csv_file" ]]; then
    echo "Fichier CSV introuvable ou illisible : $csv_file" >&2
    exit 2
fi

# prépare le fichier de log et le fichier d'identifiants (root only)
mkdir -p "$(dirname "$fichier_log")"
touch "$fichier_log"
chmod 600 "$fichier_log"

if [[ ! -f "$fichier_id" ]]; then
    touch "$fichier_id"
    chmod 600 "$fichier_id"
fi

log INFO "===== Début (simulation=$simulation, csv=$csv_file) ====="

# lecture du CSV : IFS=';' + gestion de la dernière ligne sans \n
while IFS=';' read -r login nom prenom groupe || [[ -n "${login:-}" ]]; do
    # ignore l'en-tête
    if [[ "$login" == "login" ]]; then
        continue
    fi
    creer_etudiant "$login" "$nom" "$prenom" "$groupe"
done < "$csv_file"

# bilan
log INFO "===== Bilan : $nb_crees créé(s), $nb_ignores ignoré(s), $nb_erreurs erreur(s) ====="
echo
echo "===== Bilan ====="
echo "Comptes créés    : $nb_crees"
echo "Comptes ignorés  : $nb_ignores"
echo "Erreurs          : $nb_erreurs"
if (( ! simulation )); then
    echo "Journal          : $fichier_log"
    echo "Identifiants     : $fichier_id (root uniquement)"
fi

if (( nb_erreurs > 0 )); then
    exit 3
fi
exit 0