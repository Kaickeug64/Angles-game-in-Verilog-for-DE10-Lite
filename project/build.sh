#!/usr/bin/env bash
# build.sh <revisão>
# Compila uma revisão do projeto Quartus e verifica timing e warnings críticos.
# Retorna erro se slack < 0 ou se existir o critical warning 169085 (pinos).
#
# Se o caminho absoluto do repositório for ASCII imprimível e sem espaços, a
# compilação é feita NO LUGAR. Caso contrário (acento/espaço), compila numa cópia
# temporária única por repositório (hash do caminho absoluto) e copia os
# artefatos de volta para output_files/.
#
# Dois builds simultâneos em worktrees diferentes não colidem: no modo in-place
# cada worktree tem seu próprio diretório, e no modo temporário o nome inclui o
# hash do caminho absoluto (e a revisão).

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "Uso: $0 <revisão>"
    echo "Revisões: Angles-game-in-Verilog-for-DE10-Lite | game_sensor_4wire | game_manual | smoke_test | sensor_test_3wire | sensor_test_4wire"
    exit 2
fi

REV="$1"
QUARTUS_SH="${QUARTUS_SH:-quartus_sh}"
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
QPF_FILE="Angles-game-in-Verilog-for-DE10-Lite.qpf"
MAIN_REV="Angles-game-in-Verilog-for-DE10-Lite"
OUT_DIR="$PROJECT_DIR/output_files"
LOG_NAME="build_${REV}.log"

# Caminho seguro para o Quartus: só ASCII imprimível (0x21..0x7E), sem espaços.
path_is_ascii_safe() {
    ! printf '%s' "$1" | LC_ALL=C grep -q '[^!-~]'
}

# Hash curto do caminho absoluto: separa builds de worktrees diferentes.
path_hash() {
    printf '%s' "$1" | sha256sum | cut -c1-12
}

mkdir -p "$OUT_DIR"

if path_is_ascii_safe "$PROJECT_DIR"; then
    IN_PLACE=1
    BUILD_DIR="$PROJECT_DIR"
else
    IN_PLACE=0
    BUILD_DIR="${BUILD_TMP:-/tmp/opencode/qbuild_$(path_hash "$PROJECT_DIR")_${REV}}"
fi

TMP_QSF=""
QPF_BACKUP=""
cleanup() {
    if [ -n "$TMP_QSF" ] && [ -f "$TMP_QSF" ]; then
        rm -f "$TMP_QSF"
    fi
    # O Quartus reescreve o .qpf no build in-place (data e revisão corrente).
    # Restaura o original para não sujar a árvore de trabalho.
    if [ -n "$QPF_BACKUP" ] && [ -f "$QPF_BACKUP" ]; then
        cp -f "$QPF_BACKUP" "$PROJECT_DIR/$QPF_FILE"
        rm -f "$QPF_BACKUP"
    fi
}
trap cleanup EXIT

echo "============================================================"
echo "  Compilando revisão: $REV"
echo "  Quartus: $QUARTUS_SH"
echo "  Modo: $([ "$IN_PLACE" -eq 1 ] && echo 'no lugar' || echo 'cópia temporária')"
echo "  Diretório de build: $BUILD_DIR"
echo "============================================================"

# ---------- Prepara o diretório de build ----------
if [ "$IN_PLACE" -eq 1 ]; then
    if [ "$REV" = "$MAIN_REV" ] || [ -f "$PROJECT_DIR/$REV.qsf" ]; then
        :
    elif [ -f "$PROJECT_DIR/project/$REV.qsf" ]; then
        cp "$PROJECT_DIR/project/$REV.qsf" "$PROJECT_DIR/$REV.qsf"
        TMP_QSF="$PROJECT_DIR/$REV.qsf"
    else
        echo "ERRO: .qsf da revisão $REV não encontrado."
        exit 2
    fi
    QPF_BACKUP="$(mktemp /tmp/opencode/qpf.XXXXXX)"
    cp "$PROJECT_DIR/$QPF_FILE" "$QPF_BACKUP"
    LOG="$OUT_DIR/$LOG_NAME"
else
    rm -rf "$BUILD_DIR"
    mkdir -p "$BUILD_DIR"
    cp -r "$PROJECT_DIR/rtl"     "$BUILD_DIR/"
    cp -r "$PROJECT_DIR/project" "$BUILD_DIR/"
    cp    "$PROJECT_DIR/$QPF_FILE" "$BUILD_DIR/"

    if [ "$REV" = "$MAIN_REV" ]; then
        cp "$PROJECT_DIR/$MAIN_REV.qsf" "$BUILD_DIR/"
    elif [ -f "$PROJECT_DIR/project/$REV.qsf" ]; then
        cp "$PROJECT_DIR/project/$REV.qsf" "$BUILD_DIR/$REV.qsf"
    else
        echo "ERRO: .qsf da revisão $REV não encontrado."
        exit 2
    fi
    LOG="$BUILD_DIR/$LOG_NAME"
fi

cd "$BUILD_DIR"

# ---------- Compila ----------
set +e
"$QUARTUS_SH" --flow compile "$QPF_FILE" -c "$REV" 2>&1 | tee "$LOG"
QUARTUS_EXIT=${PIPESTATUS[0]}
set -e

# ---------- Copia artefatos de volta (modo temporário) ----------
if [ "$IN_PLACE" -eq 0 ]; then
    if [ -d "$BUILD_DIR/output_files" ]; then
        cp -f "$BUILD_DIR"/output_files/* "$OUT_DIR"/ 2>/dev/null || true
    fi
    cp -f "$LOG" "$OUT_DIR/$LOG_NAME" 2>/dev/null || true
fi

SOF_FILE="$OUT_DIR/${REV}.sof"

echo ""
echo "============================================================"
echo "  RESUMO DA COMPILAÇÃO: $REV (quartus exit=$QUARTUS_EXIT)"
echo "============================================================"

count() { grep -c "$1" "$LOG" 2>/dev/null || true; }

echo ""
echo "--- Errors ---"
grep -E "Error(\([0-9]+\))?:" "$LOG" | grep -v "Quartus Prime Shell was unsuccessful" | head -20 || true

echo ""
echo "--- Critical Warnings ---"
grep "Critical Warning" "$LOG" | sort -u | head -20 || true

echo ""
echo "--- Pinos sem localização (169085): $(count '169085') ---"
grep "169085" "$LOG" | head -3 || true

echo ""
echo "--- Latches (10240): $(count '10240') ---"
grep "10240" "$LOG" | head -5 || true

echo ""
echo "--- Timing not met (332148): $(count '332148') ---"
grep "332148" "$LOG" | head -5 || true

echo ""
echo "--- Contagem ---"
echo "  Errors:            $(grep -c 'Error:' "$LOG" 2>/dev/null || true)"
echo "  Warnings:          $(grep -c 'Warning:' "$LOG" 2>/dev/null || true)"
echo "  Critical Warnings: $(grep -c 'Critical Warning' "$LOG" 2>/dev/null || true)"

echo ""
echo "--- Recursos (fit.summary) ---"
if [ -f "$OUT_DIR/${REV}.fit.summary" ]; then
    grep -E "Total logic elements|Total registers|Total pins|Embedded Multiplier|Total block memory" "$OUT_DIR/${REV}.fit.summary" || true
else
    echo "  (fit.summary não encontrado)"
fi

echo ""
echo "--- Setup Slack por corner (sta.summary) ---"
if [ -f "$OUT_DIR/${REV}.sta.summary" ]; then
    cat "$OUT_DIR/${REV}.sta.summary"
else
    echo "  (sta.summary não encontrado)"
fi

# ---------- Verdict ----------
echo ""
echo "============================================================"
VERDICT_FAIL=0
if [ "$QUARTUS_EXIT" -ne 0 ]; then
    echo "  VEREDITO: FALHA — Quartus retornou erro de compilação."
    VERDICT_FAIL=1
elif grep -q "169085" "$LOG" 2>/dev/null; then
    echo "  VEREDITO: FALHA — Critical Warning 169085 (pinos sem localização)."
    VERDICT_FAIL=1
elif [ -f "$OUT_DIR/${REV}.sta.summary" ] && grep -qE "^\s*Setup.*-\s*[0-9]" "$OUT_DIR/${REV}.sta.summary" 2>/dev/null; then
    echo "  VEREDITO: FALHA — Setup slack negativo (timing não atendido)."
    VERDICT_FAIL=1
elif [ -f "$OUT_DIR/${REV}.sta.summary" ] && grep -qE "Slack.*(-\s*[0-9]|-\d)" "$OUT_DIR/${REV}.sta.summary" 2>/dev/null; then
    echo "  VEREDITO: FALHA — Slack negativo (timing não atendido)."
    VERDICT_FAIL=1
else
    echo "  VEREDITO: PASSOU (sem 169085, slack >= 0)"
fi
echo "============================================================"

if [ -f "$SOF_FILE" ]; then
    echo "  SOF: $SOF_FILE"
else
    echo "  SOF: $SOF_FILE (NÃO gerado)"
fi
echo "============================================================"

exit $VERDICT_FAIL
