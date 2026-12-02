#!/usr/bin/env bash

TARGET_DIR="${1:-.}"

find "$TARGET_DIR" -type d -name "node_modules" -prune -print0 | while IFS= read -r -d '' dir; do
  size=$(du -sh "$dir" | cut -f1)
  count=$(find "$dir" -type f | wc -l | tr -d ' ')
  printf "%-10s | Files: %-8s | %s\n" "$size" "$count" "$dir"
done | sort -hr
