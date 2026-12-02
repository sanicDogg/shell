#!/usr/bin/env bash

TARGET_DIR="${1:-.}"

find "$TARGET_DIR" -type f | awk '{
  sub(/\/[^\/]+$/, "")
  count[$0]++
}
END {
  for (dir in count) {
    printf "%-10d | %s\n", count[dir], dir
  }
}' | sort -nr | head -n 20
