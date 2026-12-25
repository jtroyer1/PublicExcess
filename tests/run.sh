#!/usr/bin/env bash
# tests/run.sh <tag> [bot args...]   plays the game with the test bot, silently and off-screen, and summarises the log
cd "$(dirname "$0")/.." || exit 1
tag=$1; shift
mkdir -p shots; touch shots/.gdignore
timeout 580 tools/godot/Godot_v4.8-stable_win64_console.exe --path . --position 9000,9000 --audio-driver Dummy --disable-vsync -- --bot --shots="$(cygpath -m "$PWD")/shots" --tag="$tag" "$@" > "shots/$tag.log" 2>&1
grep -E "^\[|ms/frame|DONE|^INPUT" "shots/$tag.log"
grep -E "ERROR" -A2 "shots/$tag.log" | sort | uniq -c | sort -rn | head -24
