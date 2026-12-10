#!/usr/bin/env bash
set -u

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

TESTS_REUSSIS=0

# Execute un programme avec le prefixe RUN eventuel (ex: qemu-x86_64 sur ARM64)
exec_prog() {
    local prog="$1"
    shift
    if [ -n "${RUN:-}" ]; then
        $RUN "./$prog" "$@"
    else
        "./$prog" "$@"
    fi
}

# Compare octet par octet la sortie (stdin) avec l'oracle
verifier_stdin() {
    local nom="$1"
    local prog="$2"
    local entree="$TMP_DIR/in"
    local attendu="$TMP_DIR/exp"
    local obtenu="$TMP_DIR/out"
    local err="$TMP_DIR/err"

    printf "Test : %s ... " "$nom"

    if ! exec_prog "$prog" < "$entree" > "$obtenu" 2> "$err"; then
        echo "ECHEC (code de retour non nul)"
        cat "$err"
        exit 1
    fi

    if ! cmp -s "$attendu" "$obtenu"; then
        echo "ECHEC"
        echo "Cas fautif : $nom"
        echo "Sortie attendue :"
        cat -A "$attendu"
        echo "Sortie obtenue :"
        cat -A "$obtenu"
        exit 1
    fi

    if [ -s "$err" ]; then
        echo "ECHEC (sortie d'erreur non vide)"
        cat "$err"
        exit 1
    fi

    echo "OK"
    TESTS_REUSSIS=$((TESTS_REUSSIS + 1))
}

# Compare octet par octet la sortie (fichier en argument) avec l'oracle
verifier_fichier() {
    local nom="$1"
    local prog="$2"
    local fichier="$3"
    local attendu="$TMP_DIR/exp"
    local obtenu="$TMP_DIR/out"
    local err="$TMP_DIR/err"

    printf "Test : %s ... " "$nom"

    if ! exec_prog "$prog" "$fichier" > "$obtenu" 2> "$err"; then
        echo "ECHEC (code de retour non nul)"
        cat "$err"
        exit 1
    fi

    if ! cmp -s "$attendu" "$obtenu"; then
        echo "ECHEC"
        echo "Cas fautif : $nom"
        echo "Sortie attendue :"
        cat -A "$attendu"
        echo "Sortie obtenue :"
        cat -A "$obtenu"
        exit 1
    fi

    if [ -s "$err" ]; then
        echo "ECHEC (sortie d'erreur non vide)"
        cat "$err"
        exit 1
    fi

    echo "OK"
    TESTS_REUSSIS=$((TESTS_REUSSIS + 1))
}

# Verifie un cas d'erreur : code 1, stdout vide (si non /dev/full), message sur stderr commencant par le nom du filtre
verifier_erreur() {
    local nom="$1"
    local prog="$2"
    local verif_stdout="$3"
    shift 3
    local obtenu="$TMP_DIR/out"
    local err="$TMP_DIR/err"
    local rc=0

    printf "Test : %s ... " "$nom"

    if [ "$verif_stdout" = "devfull" ]; then
        exec_prog "$prog" "$@" < "$TMP_DIR/in" > /dev/full 2> "$err" || rc=$?
    else
        exec_prog "$prog" "$@" < "$TMP_DIR/in" > "$obtenu" 2> "$err" || rc=$?
    fi

    if [ "$rc" -ne 1 ]; then
        echo "ECHEC (code attendu 1, obtenu $rc)"
        exit 1
    fi

    if [ "$verif_stdout" = "vide" ] && [ -s "$obtenu" ]; then
        echo "ECHEC (sortie standard non vide)"
        cat -A "$obtenu"
        exit 1
    fi

    if [ ! -s "$err" ]; then
        echo "ECHEC (aucun message sur stderr)"
        exit 1
    fi

    if ! grep -q "^${prog} " "$err"; then
        echo "ECHEC (le message stderr ne commence pas par '$prog ')"
        cat "$err"
        exit 1
    fi

    echo "OK"
    TESTS_REUSSIS=$((TESTS_REUSSIS + 1))
}

# Utilise wc (lignes mots octets) et reordonne en (octets lignes mots)
oracle_compte() {
    local entree="$1"
    local attendu="$2"
    local lignes mots octets
    read -r lignes mots octets < <(wc -l -w -c < "$entree")
    printf '%s %s %s\n' "$octets" "$lignes" "$mots" > "$attendu"
}

# --- Generation des jeux de donnees ---

: > "$TMP_DIR/gros.txt"
motif='AbCdEfGhIjKlMnOpQrStUvWxYz0123456789 .,;:!?-+*/_='
for _ in $(seq 1 500); do
    printf '%s\n' "$motif" >> "$TMP_DIR/gros.txt"
done
if [ "$(wc -c < "$TMP_DIR/gros.txt")" -ne 25000 ]; then
    echo "ECHEC : gros.txt doit faire 25000 octets"
    exit 1
fi

: > "$TMP_DIR/mot_coupe.txt"
for _ in $(seq 1 2046); do
    printf 'a ' >> "$TMP_DIR/mot_coupe.txt"
done
printf 'xMOT_COUPE_ICI\tdeux\ntrois quatre\n' >> "$TMP_DIR/mot_coupe.txt"

mkdir -p "$TMP_DIR/dossier"

# --- Tests majuscules ---

printf '' > "$TMP_DIR/in"
tr a-z A-Z < "$TMP_DIR/in" > "$TMP_DIR/exp"
verifier_stdin "majuscules - stdin vide" "majuscules"

printf 'Bonjour 123!\nTest: abc-XYZ, [42].\nFin du test.\n' > "$TMP_DIR/in"
tr a-z A-Z < "$TMP_DIR/in" > "$TMP_DIR/exp"
verifier_stdin "majuscules - stdin multilignes" "majuscules"

cp "$TMP_DIR/gros.txt" "$TMP_DIR/in"
tr a-z A-Z < "$TMP_DIR/in" > "$TMP_DIR/exp"
verifier_stdin "majuscules - stdin 25000 octets" "majuscules"
verifier_fichier "majuscules - fichier 25000 octets" "majuscules" "$TMP_DIR/gros.txt"

# --- Tests compte ---

printf '' > "$TMP_DIR/in"
oracle_compte "$TMP_DIR/in" "$TMP_DIR/exp"
verifier_stdin "compte - stdin vide" "compte"

printf '  un\tdeux\ntrois   quatre\t\n\tcinq six\n' > "$TMP_DIR/in"
oracle_compte "$TMP_DIR/in" "$TMP_DIR/exp"
verifier_stdin "compte - stdin mots lignes espaces tabulations" "compte"

cp "$TMP_DIR/mot_coupe.txt" "$TMP_DIR/in"
oracle_compte "$TMP_DIR/in" "$TMP_DIR/exp"
verifier_stdin "compte - stdin > 4096 octets mot coupe" "compte"
verifier_fichier "compte - fichier > 4096 octets mot coupe" "compte" "$TMP_DIR/mot_coupe.txt"

# --- Tests inverse ---

printf '' > "$TMP_DIR/in"
rev < "$TMP_DIR/in" > "$TMP_DIR/exp"
verifier_stdin "inverse - stdin vide" "inverse"

printf 'bonjour\n' > "$TMP_DIR/in"
rev < "$TMP_DIR/in" > "$TMP_DIR/exp"
verifier_stdin "inverse - stdin bonjour" "inverse"

printf 'Lab42: x86-64 & ASM! [2026]\n' > "$TMP_DIR/ligne.txt"
rev < "$TMP_DIR/ligne.txt" > "$TMP_DIR/exp"
verifier_fichier "inverse - fichier chiffres et speciaux" "inverse" "$TMP_DIR/ligne.txt"

printf 'azerty' > "$TMP_DIR/in"
printf '%s\n' "$(rev < "$TMP_DIR/in")" > "$TMP_DIR/exp"
verifier_stdin "inverse - stdin sans LF final" "inverse"

# --- Tests de gestion d'erreurs ---

printf '' > "$TMP_DIR/in"
verifier_erreur "majuscules - fichier inexistant" "majuscules" "vide" "$TMP_DIR/absent.txt"
verifier_erreur "compte - fichier inexistant" "compte" "vide" "$TMP_DIR/absent.txt"
verifier_erreur "inverse - fichier inexistant" "inverse" "vide" "$TMP_DIR/absent.txt"

verifier_erreur "majuscules - repertoire en argument" "majuscules" "vide" "$TMP_DIR/dossier"
verifier_erreur "compte - repertoire en argument" "compte" "vide" "$TMP_DIR/dossier"
verifier_erreur "inverse - repertoire en argument" "inverse" "vide" "$TMP_DIR/dossier"

verifier_erreur "majuscules - trop d'arguments" "majuscules" "vide" "$TMP_DIR/ligne.txt" "$TMP_DIR/gros.txt"

printf 'bonjour\n' > "$TMP_DIR/in"
verifier_erreur "majuscules - ecriture /dev/full" "majuscules" "devfull"
verifier_erreur "compte - ecriture /dev/full" "compte" "devfull"
verifier_erreur "inverse - ecriture /dev/full" "inverse" "devfull"

echo "Total tests reussis : $TESTS_REUSSIS"
exit 0
