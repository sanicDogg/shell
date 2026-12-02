#!/usr/bin/env bash

PHONE_USER="u0_a368"
PHONE_IP="192.168.31.97"
SSH_PORT="8022"

SOURCE_DIR="/storage/emulated/0/DCIM/"
BACKUP_DIR="$HOME/Workspace/backup_phone/"

mkdir -p "$BACKUP_DIR"

echo "Sync with $PHONE_USER@$PHONE_IP..."

# old rsync for macos support
# rsync -rtvP \
#     --modify-window=1 \
#     -e "ssh -p $SSH_PORT" \
#     "$PHONE_USER@$PHONE_IP:$SOURCE_DIR" \
#     "$BACKUP_DIR"

# new rsync by default
rsync -rtv \
    --info=progress2 \
    --modify-window=1 \
    -e "ssh -p $SSH_PORT" \
    "$PHONE_USER@$PHONE_IP:$SOURCE_DIR" \
    "$BACKUP_DIR"

if [ $? -eq 0 ]; then
    echo "Successfully backed up! Files were saved to $BACKUP_DIR"
else
    echo "Some error happened while sync."
fi
