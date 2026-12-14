# shellcheck shell=bash
################################################################################
# DOSSIERS DE LIENS PHYSIQUES - AcmeFrag
# Lit liens.toml (LIENS_CONFIG) : un dossier caché « .liens » par système de
# fichiers (racine de chaque [[disque]]), et les [anciens] dossiers d'avant la
# convention. Ces dossiers ne portent que des NOMS de plus pour des fichiers
# qui vivent ailleurs : le scan (scan_functions.sh) mesure l'inode sous un nom
# qui n'est pas dans un dossier de liens quand il y en a un dans la cible.
#
#   [[disque]]
#   racine = "/chemin/du/disque/.liens"
#   [anciens]
#   xseed = ["/chemin/du/disque/xseed-links"]
#
# Repli : fichier absent, illisible ou non fiable, ou python3 < 3.11 (tomllib) :
# les noms conventionnels « .liens » et « xseed-links »
# jouent le même rôle. Lecture seule ; rien n'est jamais écrit ni supprimé.
#
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Jean-Philippe Reculeau — voir LICENSE
################################################################################

: "${LIENS_CONFIG:=}"   # vide : ~/.config/liens/liens.toml (celui de l'utilisateur sudo, en root)

# Racines des disques et anciens dossiers : absolus, sans tabulation ni retour
# à la ligne (une ligne par dossier). Le reste du fichier est ignoré.
_LIENS_PY='
import sys, tomllib
try:
    with open(sys.argv[1], "rb") as f:
        d = tomllib.load(f)
except Exception:
    sys.exit(2)
def chemin(s):
    return isinstance(s, str) and s.startswith("/") and s.rstrip("/") != "" \
        and not any(c in s for c in "\t\n\r\0")
disques = d.get("disque")
for e in disques if isinstance(disques, list) else []:
    if isinstance(e, dict) and chemin(e.get("racine")):
        print(e["racine"].rstrip("/"))
anciens = d.get("anciens")
for l in anciens.values() if isinstance(anciens, dict) else []:
    for c in l if isinstance(l, list) else []:
        if chemin(c):
            print(c.rstrip("/"))
'

# Fichier liens.toml à lire.
liens_config_path() {
    local home="${HOME:-}"
    if [[ -n "$LIENS_CONFIG" ]]; then printf '%s\n' "$LIENS_CONFIG"; return 0; fi
    if (( EUID == 0 )) && [[ -n "${SUDO_USER:-}" ]]; then
        home=$(getent passwd "$SUDO_USER" 2>/dev/null | cut -d: -f6) || home=""
        [[ -n "$home" ]] && printf '%s\n' "$home/.config/liens/liens.toml"
        return 0
    fi
    # Même fichier avec ou sans sudo : ~/.config, jamais XDG_CONFIG_HOME (ignoré en root).
    [[ -n "$home" ]] && printf '%s\n' "$home/.config/liens/liens.toml"
    return 0
}

# liens_dossiers : racines et anciens dossiers de liens.toml, un par ligne
# (qu'ils existent ou non). Codes : 0 lu ; 1 fichier absent ; 2 illisible
# (TOML invalide, python3 absent ou < 3.11) ; 3 non fiable (en root : fichier ou
# parents modifiables par un autre compte, comme config.sh).
liens_dossiers() {
    local f
    f=$(liens_config_path)
    [[ -n "$f" && -f "$f" && -r "$f" ]] || return 1
    if declare -F root_may_use >/dev/null && ! root_may_use "$f"; then return 3; fi
    command -v python3 >/dev/null 2>&1 || return 2
    python3 -I -c "$_LIENS_PY" "$f" 2>/dev/null || return 2
}
