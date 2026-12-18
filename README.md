# Mini-projet — Script d'administration système

**Étudiante :** Hafsa Loukili Mourino

## 1. Présentation du projet

Ce mini-projet a pour objectif d'automatiser certaines tâches d'administration système sous Linux, notamment la création de comptes utilisateurs à partir d'un fichier CSV et la sauvegarde des répertoires personnels et partagés.

L'objectif principal est de simplifier le travail de l'administrateur système, de réduire les erreurs liées aux opérations manuelles et d'assurer une meilleure gestion des utilisateurs, des groupes et des sauvegardes.

## 2. Contenu du dépôt

Le repository contient les fichiers suivants :

- **`creer_comptes.sh`** : script permettant de créer les groupes et les comptes utilisateurs à partir d'un fichier CSV, de générer des mots de passe et de configurer les répertoires partagés `/srv/groupes/<groupe>` avec les permissions appropriées (SGID).
- **`sauvegarde_homes.sh`** : script permettant de sauvegarder les répertoires `/home` et `/srv/groupes` dans des archives et de conserver uniquement les 7 dernières sauvegardes.
- **`supprimer_comptes.sh`** : script bonus permettant de supprimer des comptes utilisateurs après avoir archivé leurs répertoires personnels.
- **`nettoyage_test.sh`** : script utilitaire utilisé pour nettoyer l'environnement après les tests.
- **`etudiants.csv`** : fichier CSV utilisé pour tester la création des comptes, y compris différents cas particuliers.
- **`rapport.pdf`** : rapport présentant le fonctionnement des scripts, les tests réalisés et les difficultés rencontrées.

## 3. Mode d'emploi

### 3.1. Création des comptes utilisateurs

Le script `creer_comptes.sh` prend en entrée un fichier CSV contenant les informations des étudiants.

**Mode simulation :**

Cette option permet de vérifier les opérations qui seront effectuées sans réellement créer les comptes.

```bash
sudo ./creer_comptes.sh -n etudiants.csv
```

**Exécution normale :**

```bash
sudo ./creer_comptes.sh etudiants.csv
```

Le script crée les groupes nécessaires, les comptes utilisateurs, leurs mots de passe ainsi que les répertoires partagés associés.

### 3.2. Sauvegarde des répertoires

Pour lancer manuellement une sauvegarde :

```bash
sudo ./sauvegarde_homes.sh
```

Le script archive les répertoires `/home` et `/srv/groupes` et applique une rotation permettant de conserver les 7 dernières archives.

### 3.3. Planification automatique avec Cron

Pour automatiser les sauvegardes, la tâche suivante peut être ajoutée à la crontab de l'administrateur système :

```cron
0 2 * * * /usr/local/bin/sauvegarde_homes.sh >/dev/null 2>&1
```

Cette commande permet de lancer automatiquement le script de sauvegarde chaque jour à 02h00.

### 3.4. Codes de retour du script de création

Le script `creer_comptes.sh` utilise les codes de retour suivants :

| Code | Signification |
|---|---|
| `0` | Exécution réussie |
| `1` | Script exécuté sans les privilèges root |
| `2` | Argument manquant ou fichier CSV introuvable |
| `3` | Au moins une erreur rencontrée pendant le traitement |

## 4. Tests réalisés

Le fichier `etudiants.csv` a été utilisé pour tester différents scénarios :

- Création normale de comptes utilisateurs.
- Exécution en mode simulation.
- Présence d'un compte déjà existant.
- Présence d'un login invalide.
- Présence d'une ligne vide.
- Création d'un nouveau groupe.
- Lecture d'un fichier CSV ne se terminant pas par un caractère de nouvelle ligne (`\n`).

Les captures d'écran des tests sont présentées dans le rapport PDF.

## 5. Difficultés rencontrées et solutions apportées

Pendant le développement, plusieurs difficultés techniques ont été rencontrées :

- **Gestion de `set -e` avec `((x++))` :** l'incrémentation pouvait retourner un code différent de zéro et provoquer l'arrêt du script. Le problème a été résolu en ajoutant `|| true` à l'instruction concernée.
- **Lecture de la dernière ligne du CSV :** la commande `read` pouvait ignorer la dernière ligne lorsque le fichier ne se terminait pas par `\n`. Une condition supplémentaire `|| [[ -n "$login" ]]` a permis de corriger ce comportement.
- **Caractères invisibles provenant de Windows :** certains fichiers CSV contenaient le caractère `\r` à la fin des lignes. Cela provoquait notamment la création de groupes avec un nom incorrect. Le problème a été identifié avec `getent group | cat -A`.
- **Gestion des permissions des répertoires partagés :** le bit SGID (`chmod 2770`) a été utilisé afin que les fichiers créés dans un répertoire partagé héritent automatiquement du groupe propriétaire du répertoire.

## 6. Limitations et améliorations possibles

Quelques améliorations pourraient être apportées aux scripts :

- Ajouter une vérification des doublons de login directement dans le fichier CSV.
- Permettre de configurer la longueur des mots de passe.
- Tester le fonctionnement avec des fichiers CSV plus volumineux et des caractères spéciaux.
- Rendre le nombre d'archives conservées configurable.
- Ajouter des tests supplémentaires pour vérifier la création des répertoires partagés lorsque `/srv/groupes` n'existe pas initialement.

## 7. Vérification avec ShellCheck

Les scripts doivent être vérifiés avec l'outil ShellCheck afin de détecter les erreurs potentielles et les mauvaises pratiques en Bash.

Les commandes utilisées et leurs résultats sont présentés dans le rapport PDF.

---

**Étudiante :** Hafsa Loukili Mourino  
**Projet :** Mini-projet — Script d'administration système