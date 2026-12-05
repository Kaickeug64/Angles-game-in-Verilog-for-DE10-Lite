#!/usr/bin/env bash
# build.sh <revisão>
# Compila uma revisão do projeto Quartus e verifica timing e warnings críticos.
# Retorna erro se slack < 0 ou se existir o critical warning 169085 (pinos).
#
# Observação: o caminho do repositório contém caracteres não-ASCII ("Área"),
# que o Tcl do Quartus não aceita. Por isso a compilação é feita numa cópia
# temporária em caminho ASCII (/tmp/opencode) e os artefatos são copiados de volta
# para output_files/.

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "Uso: $0 <revisão>"
    echo "Revisões: Angles-game-in-Verilog-for-DE10-Lite | smoke_test"
    exit 2
fi

REV="$1"
QUARTUS_SH="${QUARTUS_SH:-quartus_sh}"
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
QPF_FILE="Angles-game-in-Verilog-for-DE10-Lite.qpf"
MAIN_REV="Angles-game-in-Verilog-for-DE10-Lite"
OUT_DIR="$PROJECT_DIR/output_files"
BUILD_TMP="${BUILD_TMP:-/tmp/opencode/qbuild_${REV}}"

mkdir -p "$OUT_DIR"

echo "============================================================"
echo "  Compilando revisão: $REV"
echo "  Quartus: $QUARTUS_SH"
echo "  Diretório temporário (ASCII): $BUILD_TMP"
echo "============================================================"

# ---------- Prepara cópia ASCII ----------
rm -rf "$BUILD_TMP"
mkdir -p "$BUILD_TMP"
cp -r "$PROJECT_DIR/rtl"     "$BUILD_TMP/"
cp -r "$PROJECT_DIR/project" "$BUILD_TMP/"
cp    "$PROJECT_DIR/$QPF_FILE" "$BUILD_TMP/"

if [ "$REV" = "$MAIN_REV" ]; then
    cp "$PROJECT_DIR/$MAIN_REV.qsf" "$BUILD_TMP/"
else
    cp "$PROJECT_DIR/project/$REV.qsf" "$BUILD_TMP/$REV.qsf"
fi

cd "$BUILD_TMP"

# ---------- Compila ----------
set +e
"$QUARTUS_SH" --flow compile "$QPF_FILE" -c "$REV" 2>&1 | tee "$BUILD_TMP/build_${REV}.log"
QUARTUS_EXIT=${PIPESTATUS[0]}
set -e

LOG="$BUILD_TMP/build_${REV}.log"

# ---------- Copia artefatos de volta ----------
if [ -d "$BUILD_TMP/output_files" ]; then
    cp -f "$BUILD_TMP"/output_files/* "$OUT_DIR"/ 2>/dev/null || true
fi
cp -f "$LOG" "$OUT_DIR/build_${REV}.log" 2>/dev/null || true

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
echo "  Errors:            $(grep -c 'Error:' "$LOG" 2>/dev/null || echo 0)"
echo "  Warnings:          $(grep -c 'Warning:' "$LOG" 2>/dev/null || echo 0)"
echo "  Critical Warnings: $(grep -c 'Critical Warning' "$LOG" 2>/dev/null || echo 0)"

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

exit $VERDICT_FAIL
