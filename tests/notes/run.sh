#!/bin/sh
# Compila e roda os testes das notas com o Qt do sistema (pkg-config Qt6Core).
set -e
cd "$(dirname "$0")/../.."
out="${TMPDIR:-/tmp}/tamashi-notes-test"
g++ -std=c++20 -fPIC -Isrc tests/notes/notes_test.cpp src/notes/notesstore.cpp src/notes/mcpserver.cpp \
    $(pkg-config --cflags --libs Qt6Core) -o "$out"
"$out"
