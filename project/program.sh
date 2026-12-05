#!/usr/bin/env bash
# program.sh <revisão>
# Grava o .sof da revisão na DE10-Lite via JTAG (USB-Blaster onboard).
#
# O caminho do repositório tem caracteres não-ASCII ("Área"); o quartus_pgm
# pode falhar com isso, então o .sof é copiado para um caminho ASCII antes.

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
TMP_SOF="/tmp/opencode/${REV}.sof"

if [ ! -f "$SOF_FILE" ]; then
    echo "ERRO: $SOF_FILE não encontrado. Compile primeiro: project/build.sh $REV"
    exit 2
fi

mkdir -p /tmp/opencode
cp -f "$SOF_FILE" "$TMP_SOF"

echo "============================================================"
echo "  Gravando revisão: $REV"
echo "  SOF: $TMP_SOF"
echo "============================================================"

"$QUARTUS_PGM" -m jtag -o "p;${TMP_SOF}"

echo ""
echo "Gravação concluída."
