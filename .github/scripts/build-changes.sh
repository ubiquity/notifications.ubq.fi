#!/usr/bin/env bash
set -euo pipefail

event=$1
base=$2
head=$3

if [[ "$event" == pull_request ]]; then
  base=$(git merge-base "$base" "$head") || base=
fi

# Exclude only known documentation. Disable rename detection so both the old
# and new paths are classified, including moves between docs and build inputs.
build=true
if [[ -n "$base" ]] && changed=$(git diff --name-only --no-renames --ignore-submodules=none "$base" "$head" -- . \
  ':(exclude,top,literal)AGENTS.md' \
  ':(exclude,top,literal)README.md' \
  ':(exclude,top,literal)ci-optimization-report.md' \
  ':(exclude,top,literal).github/pull_request_template.md'); then
  if [[ -z "$changed" ]]; then
    build=false
  fi
else
  echo 'Commit range unavailable. Running full verification.'
fi

printf 'build=%s\n' "$build" >> "$GITHUB_OUTPUT"
