#!/usr/bin/env bash
set -u

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

TESTS_REUSSIS=0

# Execute un filtre avec le prefixe RUN eventuel (ex: qemu-x86_64 sur ARM64)
exec_prog() {
    local prog="$1"
    if [ -n "${RUN:-}" ]; then
        $RUN "./$prog"
    else
        "./$prog"
    fi
}

# Compare octet par octet la sortie du programme avec celle de l'oracle
verifier_test() {
    local nom="$1"
    local prog="$2"
    local entree="$TMP_DIR/in"
    local attendu="$TMP_DIR/exp"
    local obtenu="$TMP_DIR/out"

    printf "Test : %s ... " "$nom"

    if ! exec_prog "$prog" < "$entree" > "$obtenu"; then
        echo "ECHEC (code de retour non nul)"
        echo "Cas fautif : $nom"
        echo "Sortie attendue :"
        cat -A "$attendu"
        echo "Sortie obtenue :"
        cat -A "$obtenu"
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

# --- Tests majuscules ---

# 1. Entree vide
printf '' > "$TMP_DIR/in"
tr a-z A-Z < "$TMP_DIR/in" > "$TMP_DIR/exp"
verifier_test "majuscules - entree vide" "majuscules"

# 2. Plusieurs lignes, chiffres et ponctuation
printf 'Bonjour 123!\nTest: abc-XYZ, [42].\nFin du test.\n' > "$TMP_DIR/in"
tr a-z A-Z < "$TMP_DIR/in" > "$TMP_DIR/exp"
verifier_test "majuscules - multilignes chiffres ponctuation" "majuscules"

# 3. Texte ASCII de 25000 octets (50 octets * 500 repetitions)
: > "$TMP_DIR/in"
motif='AbCdEfGhIjKlMnOpQrStUvWxYz0123456789 .,;:!?-+*/_'
for _ in $(seq 1 500); do
    printf '%s\n' "$motif" >> "$TMP_DIR/in"
done
tr a-z A-Z < "$TMP_DIR/in" > "$TMP_DIR/exp"
verifier_test "majuscules - texte ASCII 25000 octets" "majuscules"

# --- Tests compte ---

# 4. Entree vide -> 0 0 0
printf '' > "$TMP_DIR/in"
oracle_compte "$TMP_DIR/in" "$TMP_DIR/exp"
verifier_test "compte - entree vide" "compte"

# 5. Plusieurs mots, lignes, espaces et tabulations
printf '  un\tdeux\ntrois   quatre\t\n\tcinq six\n' > "$TMP_DIR/in"
oracle_compte "$TMP_DIR/in" "$TMP_DIR/exp"
verifier_test "compte - mots lignes espaces et tabulations" "compte"

# 6. Plus de 4096 octets avec mot coupe a cheval sur la frontiere 4096
: > "$TMP_DIR/in"
for _ in $(seq 1 2046); do
    printf 'a ' >> "$TMP_DIR/in"
done
printf 'xMOT_COUPE_ICI\tdeux\ntrois quatre\n' >> "$TMP_DIR/in"
oracle_compte "$TMP_DIR/in" "$TMP_DIR/exp"
verifier_test "compte - plus de 4096 octets et mot coupe" "compte"

# --- Tests inverse ---

# 7. Entree vide -> aucune sortie
printf '' > "$TMP_DIR/in"
rev < "$TMP_DIR/in" > "$TMP_DIR/exp"
verifier_test "inverse - entree vide" "inverse"

# 8. Texte simple bonjour -> ruojnob
printf 'bonjour\n' > "$TMP_DIR/in"
rev < "$TMP_DIR/in" > "$TMP_DIR/exp"
verifier_test "inverse - texte simple bonjour" "inverse"

# 9. Chiffres et caracteres speciaux sur une ligne
printf 'Lab42: x86-64 & ASM! [2026]\n' > "$TMP_DIR/in"
rev < "$TMP_DIR/in" > "$TMP_DIR/exp"
verifier_test "inverse - chiffres et caracteres speciaux" "inverse"

# 10. Ligne sans saut de ligne final
printf 'azerty' > "$TMP_DIR/in"
printf '%s\n' "$(rev < "$TMP_DIR/in")" > "$TMP_DIR/exp"
verifier_test "inverse - ligne sans LF final" "inverse"

# 11. Ligne vide terminee par LF
printf '\n' > "$TMP_DIR/in"
rev < "$TMP_DIR/in" > "$TMP_DIR/exp"
verifier_test "inverse - ligne vide avec LF" "inverse"

echo "Total tests reussis : $TESTS_REUSSIS"
exit 0
