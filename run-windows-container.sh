#!/usr/bin/env bash
# run-windows-container.sh
# Pulls and runs a persistent Windows dev environment container (dockurr/windows)
# with a shared volume and KVM passthrough on a Linux host.

set -euo pipefail

# --- Configuration ---
CONTAINER_NAME="${1:-WINDOWS-DEV}"
IMAGE="docker.io/dockurr/windows:latest"
PORT="${2:-8006}"
SHARED_VOLUME="/home/ricardo/Programming/Docker/volume"
DATA_VOLUME="windows-dev-data"

# --- Ensure the shared folder exists ---
if [ ! -d "$SHARED_VOLUME" ]; then
    echo "Creating shared volume folder: $SHARED_VOLUME"
    mkdir -p "$SHARED_VOLUME"
fi

# --- Create named volume for persistence (idempotent) ---
if ! docker volume ls --format '{{.Name}}' | grep -qx "$DATA_VOLUME"; then
    echo "Creating Docker named volume '$DATA_VOLUME' for persistent storage..."
    docker volume create "$DATA_VOLUME"
fi

# --- Check if container already exists ---
EXISTING=$(docker ps -a --filter "name=^${CONTAINER_NAME}$" --format '{{.Names}}')

if [ -n "$EXISTING" ]; then
    # Container exists - check if it's running
    RUNNING=$(docker ps --filter "name=^${CONTAINER_NAME}$" --format '{{.Names}}')
    if [ -n "$RUNNING" ]; then
        echo "Container '$CONTAINER_NAME' is already running."
        echo "Access it at: http://localhost:$PORT"
    else
        echo "Starting existing container '$CONTAINER_NAME'..."
        docker start "$CONTAINER_NAME"
        echo "Container started. Access it at: http://localhost:$PORT"
    fi
else
    echo "Pulling latest image..."
    docker pull "$IMAGE"

    echo "Creating and starting container '$CONTAINER_NAME'..."

    # On Linux, /dev/kvm is available natively - pass as device
    docker run -d \
        --name "$CONTAINER_NAME" \
        -p "${PORT}:8006" \
        -v "${DATA_VOLUME}:/storage" \
        -v "${SHARED_VOLUME}:/shared" \
        --cap-add NET_ADMIN \
        --device=/dev/kvm \
        "$IMAGE"

    if [ $? -eq 0 ]; then
        echo ""
        echo "Container '$CONTAINER_NAME' is running."
        echo "Access the Windows desktop at: http://localhost:$PORT"
        echo ""
        echo "Persistent data volume: $DATA_VOLUME (mounted at /storage)"
        echo "Shared folder:          $SHARED_VOLUME (mounted at /shared)"
    else
        echo "ERROR: Failed to start container. Check Docker is running and try again." >&2
        exit 1
    fi
fi

echo ""
echo "--- Management Commands ---"
echo "  Stop:    docker stop $CONTAINER_NAME"
echo "  Start:   docker start $CONTAINER_NAME"
echo "  Remove:  docker rm -f $CONTAINER_NAME"
echo "  Logs:    docker logs $CONTAINER_NAME"
echo "  Shell:   docker exec -it $CONTAINER_NAME bash"
