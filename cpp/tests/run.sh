#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
cc -w -c ../md4c/md4c.c -o build/md4c.o
c++ -std=c++17 verified_text_test.cpp ../parser/MD4CParser.cpp build/md4c.o -o build/verified_text_test
build/verified_text_test
c++ -std=c++17 citation_test.cpp ../parser/MD4CParser.cpp build/md4c.o -o build/citation_test
build/citation_test
