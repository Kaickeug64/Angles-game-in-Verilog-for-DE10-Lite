#!/usr/bin/env bash
# program.sh <revisão>
# Grava o .sof da revisão na DE10-Lite via JTAG (USB-Blaster onboard).
#
# Se o caminho do repositório for ASCII imprimível e sem espaços, grava direto do
# repositório. Caso contrário, copia o .sof para um caminho temporário único por
# repositório (hash do caminho absoluto) antes de chamar o quartus_pgm.

set -euo pipefail

if [ $# -lt 1 ]; then
    echo "Uso: $0 <revisão>"
    echo "Revisões: Angles-game-in-Verilog-for-DE10-Lite | smoke_test"
    exit 2
fi

REV="$1"
QUARTUS_PGM="${QUARTUS_PGM:-quartus_pgm}"
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SOF_FILE="$PROJECT_DIR/output_files/${REV}.sof"

path_is_ascii_safe() {
    ! printf '%s' "$1" | LC_ALL=C grep -q '[^!-~]'
}

path_hash() {
    printf '%s' "$1" | sha256sum | cut -c1-12
}

if [ ! -f "$SOF_FILE" ]; then
    echo "ERRO: $SOF_FILE não encontrado. Compile primeiro: project/build.sh $REV"
    exit 2
fi

if path_is_ascii_safe "$PROJECT_DIR"; then
    PROGRAM_SOF="$SOF_FILE"
else
    TMP_DIR="/tmp/opencode/qprog_$(path_hash "$PROJECT_DIR")"
    mkdir -p "$TMP_DIR"
    PROGRAM_SOF="$TMP_DIR/${REV}.sof"
    cp -f "$SOF_FILE" "$PROGRAM_SOF"
fi

echo "============================================================"
echo "  Gravando revisão: $REV"
echo "  SOF: $PROGRAM_SOF"
echo "============================================================"

"$QUARTUS_PGM" -m jtag -o "p;${PROGRAM_SOF}"

echo ""
echo "Gravação concluída."
