#!/bin/bash
# Twister controller installer for MPC Live III

# Load configuration
if [ -f "$(dirname "$0")/.env" ]; then
    source "$(dirname "$0")/.env"
else
    echo "Error: .env file not found"
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

install() {
    echo "Installing Twister controller..."
    ssh $MPC_HOST "mkdir -p '$TARGET_DIR'"
    scp "$SCRIPT_DIR/twister.lua" "$SCRIPT_DIR/twister.ini" "$MPC_HOST:$TARGET_DIR/"
    ssh $MPC_HOST "systemctl restart acvs"
    echo "Done. Restarting MPC service..."
}

uninstall() {
    echo "Uninstalling Twister controller..."
    ssh $MPC_HOST "rm -rf '$TARGET_DIR'"
    ssh $MPC_HOST "systemctl restart acvs"
    echo "Done. Restarting MPC service..."
}

status() {
    ssh $MPC_HOST "ls -la '$TARGET_DIR/' 2>/dev/null && echo 'Installed' || echo 'Not installed'"
}

case "$1" in
    install|-i)   install ;;
    uninstall|-u) uninstall ;;
    status|-s)    status ;;
    *)            echo "Usage: $0 {-i|-u|-s}"; echo "  -i  install"; echo "  -u  uninstall"; echo "  -s  status" ;;
esac
