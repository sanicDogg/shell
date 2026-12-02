#!/bin/sh
set -e

URL="$1"; N="${2:-4}"; OUT="$3"
[ -z "$URL" ] && { echo "Usage: $0 <URL> [threads] [output]"; exit 1; }
UA="Mozilla/5.0"

RESP=$(curl -sIL -A "$UA" -w "\nEFFECTIVE_URL:%{url_effective}\n" "$URL")
SIZE=$(printf "%s\n" "$RESP" | awk 'tolower($1)=="content-length:" {s=$2} END{print s+0}')
[ "$SIZE" -le 0 ] && { echo "Error: Cannot determine file size"; exit 1; }

if [ -z "$OUT" ]; then
    CD_NAME=$(printf "%s\n" "$RESP" | awk '
        tolower($0) ~ /^content-disposition:/ {
            line = $0
            sub(/\r$/, "", line)
            if (match(line, /filename\*=[^'\'']*'\''[^'\'']*'\''[^;]+/)) {
                val = substr(line, RSTART, RLENGTH)
                sub(/^filename\*=[^'\'']*'\''[^'\'']*'\''/, "", val)
            } else if (match(line, /filename="[^"]+"/)) {
                val = substr(line, RSTART + 10, RLENGTH - 11)
            } else if (match(line, /filename=[^;]+/)) {
                val = substr(line, RSTART + 9, RLENGTH - 9)
            }
            gsub(/^[ \t"]+|[ \t"]+$/, "", val)
            if (val != "") name = val
        }
        END { print name }
    ')

    if [ -n "$CD_NAME" ]; then
        OUT=$(printf "%b" "$(printf "%s" "$CD_NAME" | sed 's/+/ /g; s/%\([0-9A-Fa-f][0-9A-Fa-f]\)/\\x\1/g')")
        OUT=$(basename "$OUT")
    else
        EFF_URL=$(printf "%s\n" "$RESP" | awk -F'EFFECTIVE_URL:' '/^EFFECTIVE_URL:/{print $2}' | tail -n 1)
        CLEAN_URL="${EFF_URL%%\?*}"
        CLEAN_URL="${CLEAN_URL%%#*}"
        OUT=$(basename "$CLEAN_URL")
        OUT=$(printf "%b" "$(printf "%s" "$OUT" | sed 's/+/ /g; s/%\([0-9A-Fa-f][0-9A-Fa-f]\)/\\x\1/g')")
    fi

    [ -z "$OUT" ] || [ "$OUT" = "/" ] || [ "$OUT" = "." ] && OUT="download.bin"
fi

TMP=$(mktemp -d)
trap 'tput cnorm 2>/dev/null || true; rm -rf "$TMP"' EXIT

CHUNK=$((SIZE / N)); PIDS=""
for i in $(seq 0 $((N - 1))); do
    S=$((i * CHUNK))
    E=$((i == N - 1 ? SIZE - 1 : S + CHUNK - 1))
    echo $((E - S + 1)) > "$TMP/size.$i"
    curl -fsL -A "$UA" --range "$S-$E" -o "$TMP/part.$i" "$URL" &
    PIDS="$PIDS $!"
done

draw_bar() {
    pct=$1; w=$2
    filled=$((pct * w / 100))
    empty=$((w - filled))
    printf "["
    [ "$filled" -gt 0 ] && printf "%0.s#" $(seq 1 "$filled")
    [ "$empty" -gt 0 ] && printf "%0.s-" $(seq 1 "$empty")
    printf "]"
}

tput civis 2>/dev/null || true

START_TIME=$(date +%s)
LAST_BYTES=0
LAST_TIME=$START_TIME

# Save anchor cursor position once before the loop
printf "\0337"

while :; do
    ALIVE=0
    for p in $PIDS; do kill -0 "$p" 2>/dev/null && ALIVE=1; done

    NOW=$(date +%s)
    DT=$((NOW - LAST_TIME))
    [ "$DT" -le 0 ] && DT=1

    CUR=$(wc -c "$TMP"/part.* 2>/dev/null | awk '$2!="total"{sum+=$1} END{print sum+0}')
    SPEED=$(((CUR - LAST_BYTES) / DT))
    [ "$SPEED" -lt 0 ] && SPEED=0

    if [ "$NOW" -gt "$LAST_TIME" ]; then
        LAST_BYTES=$CUR
        LAST_TIME=$NOW
    fi

    REM=$((SIZE - CUR))
    if [ "$SPEED" -gt 0 ]; then
        ETA_SEC=$((REM / SPEED))
        ETA=$(printf "%02dm %02ds" $((ETA_SEC / 60)) $((ETA_SEC % 60)))
    else
        ETA="--m --s"
    fi

    TOT_PCT=$((CUR * 100 / SIZE))
    [ "$TOT_PCT" -gt 100 ] && TOT_PCT=100

    # Restore anchor position and clear everything below it
    printf "\0338\033[J"

    printf "File : %s\n" "$OUT"
    printf "Total: "
    draw_bar "$TOT_PCT" 30
    printf " %3d%% | %.2f/%.2f MB | %.2f MB/s | ETA: %s\n" \
        "$TOT_PCT" "$(awk "BEGIN{print $CUR/1048576}")" "$(awk "BEGIN{print $SIZE/1048576}")" \
        "$(awk "BEGIN{print $SPEED/1048576}")" "$ETA"
    printf -- "--------------------------------------------------------------------------\n"

    for i in $(seq 0 $((N - 1))); do
        T_TOT=$(cat "$TMP/size.$i")
        T_CUR=$(wc -c < "$TMP/part.$i" 2>/dev/null || echo 0)
        T_PCT=$((T_CUR * 100 / T_TOT))
        [ "$T_PCT" -gt 100 ] && T_PCT=100
        printf "Part %02d: " $((i + 1))
        draw_bar "$T_PCT" 25
        printf " %3d%% (%.2f/%.2f MB)\n" \
            "$T_PCT" "$(awk "BEGIN{print $T_CUR/1048576}")" "$(awk "BEGIN{print $T_TOT/1048576}")"
    done
    printf -- "--------------------------------------------------------------------------\n"

    [ "$ALIVE" -eq 0 ] && break
    sleep 0.5
done

for p in $PIDS; do wait "$p" || { echo "Error: Download failed"; exit 1; }; done
for i in $(seq 0 $((N - 1))); do cat "$TMP/part.$i"; done > "$OUT"
echo "Download complete: $OUT"
