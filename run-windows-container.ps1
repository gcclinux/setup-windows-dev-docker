# run-windows-container.ps1
# Pulls and runs a persistent Windows dev environment container (dockurr/windows)
# with a shared volume and KVM passthrough via Docker Desktop WSL2 backend.
#
# Prerequisites:
#   - Docker Desktop for Windows with WSL2 backend enabled
#   - WSL2 kernel with KVM support (Docker Desktop provides this)

param(
    [string]$ContainerName = "WINDOWS-DEV",
    [string]$Image = "docker.io/dockurr/windows:latest",
    [int]$Port = 8006,
    [string]$SharedVolume = "C:\Users\ricardo\Programming\Docker\Volume"
)

# --- Configuration ---
$DataVolume = "windows-dev-data"  # Named Docker volume for OS disk persistence

# --- Ensure the shared folder exists ---
if (-not (Test-Path $SharedVolume)) {
    Write-Host "Creating shared volume folder: $SharedVolume"
    New-Item -ItemType Directory -Path $SharedVolume -Force | Out-Null
}

# --- Create named volume for persistence (idempotent) ---
$existingVolume = docker volume ls --format "{{.Name}}" | Where-Object { $_ -eq $DataVolume }
if (-not $existingVolume) {
    Write-Host "Creating Docker named volume '$DataVolume' for persistent storage..."
    docker volume create $DataVolume
}

# --- Check if container already exists ---
$existingContainer = docker ps -a --filter "name=^${ContainerName}$" --format "{{.Names}}"

if ($existingContainer) {
    # Container exists - check if it's running
    $runningContainer = docker ps --filter "name=^${ContainerName}$" --format "{{.Names}}"
    if ($runningContainer) {
        Write-Host "Container '$ContainerName' is already running."
        Write-Host "Access it at: http://localhost:$Port"
    } else {
        Write-Host "Starting existing container '$ContainerName'..."
        docker start $ContainerName
        Write-Host "Container started. Access it at: http://localhost:$Port"
    }
} else {
    Write-Host "Pulling latest image..."
    docker pull $Image

    Write-Host "Creating and starting container '$ContainerName'..."

    # Build the docker run command
    # Notes:
    #   - No --rm flag so the container persists across restarts
    #   - Named volume 'windows-dev-data' mounted to /storage for OS disk persistence
    #   - Shared folder bind-mounted to /shared inside the container
    #   - /dev/kvm mounted as volume for Docker Desktop WSL2 KVM access

    $dockerArgs = @(
        "run", "-d"
        "--name", $ContainerName
        "-p", "${Port}:8006"
        "-v", "${DataVolume}:/storage"
        "-v", "${SharedVolume}:/shared"
        "--cap-add", "NET_ADMIN"
    )

    # KVM passthrough for Docker Desktop on WSL2:
    # Docker Desktop's WSL2 backend has /dev/kvm available inside the VM.
    # The container requires BOTH --device and -v mount to detect KVM properly.
    # This works even though Windows/PowerShell can't see /dev/kvm as a local path.
    $dockerArgs += "--device=/dev/kvm"
    $dockerArgs += "-v"
    $dockerArgs += "/dev/kvm:/dev/kvm"
    Write-Host "  Mounting /dev/kvm as device + volume (Docker Desktop WSL2 backend)."

    $dockerArgs += $Image

    docker @dockerArgs

    if ($LASTEXITCODE -eq 0) {
        Write-Host ""
        Write-Host "Container '$ContainerName' is running."
        Write-Host "Access the Windows desktop at: http://localhost:$Port"
        Write-Host ""
        Write-Host "Persistent data volume: $DataVolume (mounted at /storage)"
        Write-Host "Shared folder:          $SharedVolume (mounted at /shared)"
    } else {
        Write-Error "Failed to start container. Check Docker is running and try again."
    }
}

Write-Host ""
Write-Host "--- Management Commands ---"
Write-Host "  Stop:    docker stop $ContainerName"
Write-Host "  Start:   docker start $ContainerName"
Write-Host "  Remove:  docker rm -f $ContainerName"
Write-Host "  Logs:    docker logs $ContainerName"
Write-Host "  Shell:   docker exec -it $ContainerName bash"
