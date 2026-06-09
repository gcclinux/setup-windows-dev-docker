# Windows in Docker — Dev Environment

Run a full Windows 11 desktop inside a Docker container using [dockurr/windows](https://github.com/dockur/windows). Access it via browser at `http://localhost:8006` (noVNC).

The container uses QEMU/KVM to run a real Windows VM with hardware acceleration. Data persists across restarts via a named Docker volume, and a shared folder lets you pass files between host and guest.

## Prerequisites

### Windows Host

| Requirement | Details |
|---|---|
| Docker Desktop | With **WSL2 backend** enabled (default on modern installs) |
| WSL2 | Windows Subsystem for Linux 2 — provides the Linux kernel with KVM support |
| Hardware virtualization | AMD-V or Intel VT-x enabled in BIOS |
| RAM | 16 GB recommended (container uses ~14 GB) |

Docker Desktop must be running in **Linux containers** mode (the default), not Windows containers.

### Linux Host

| Requirement | Details |
|---|---|
| Docker Engine | Or Docker Desktop for Linux |
| KVM | `/dev/kvm` must exist — install `qemu-kvm` or ensure your kernel has KVM modules loaded |
| Hardware virtualization | AMD-V or Intel VT-x enabled in BIOS |
| RAM | 16 GB recommended |

Verify KVM is available:
```bash
ls -la /dev/kvm
# Should show: crw-rw---- 1 root kvm 10, 232 ...
```

If missing, load the module:
```bash
sudo modprobe kvm
sudo modprobe kvm_amd   # or kvm_intel
```

## KVM Differences: Windows vs Linux

| | Windows (Docker Desktop + WSL2) | Linux (Native) |
|---|---|---|
| KVM location | Inside the WSL2 VM managed by Docker Desktop | Directly on the host kernel |
| How to pass KVM | `--device=/dev/kvm` AND `-v /dev/kvm:/dev/kvm` (both required) | `--device=/dev/kvm` only |
| Why the difference | Docker Desktop's container check needs the volume mount to detect KVM; the device flag gives QEMU actual access | Native Linux exposes the device directly — no extra volume needed |
| Performance | Near-native (WSL2 uses Hyper-V with KVM passthrough) | Native — best performance |

## Usage

### Windows (PowerShell)

```powershell
# First run - pulls image and creates persistent container
.\run-windows-container.ps1

# Subsequent runs - just starts the existing container
.\run-windows-container.ps1

# Custom port or container name
.\run-windows-container.ps1 -Port 9000 -ContainerName "my-win-dev"
```

### Linux (Bash)

```bash
# Make executable (once)
chmod +x run-windows-container.sh

# First run - pulls image and creates persistent container
./run-windows-container.sh

# Subsequent runs - just starts the existing container
./run-windows-container.sh

# Custom name and port
./run-windows-container.sh my-win-dev 9000
```

## Shared Volumes

| Host | Shared folder path | Mount point in container |
|---|---|---|
| Windows | `C:\Users\ricardo\Programming\Docker\Volume` | `/shared` |
| Linux | `/home/ricardo/Programming/Docker/volume` | `/shared` |

Files placed in the shared folder are accessible inside the Windows VM guest.

## Persistence

- **OS disk**: Stored in a named Docker volume (`windows-dev-data` → `/storage`). Windows doesn't need to reinstall on restart.
- **Shared folder**: Bind-mounted from your host. Files persist on your filesystem.
- **Container itself**: Not using `--rm`, so the container survives `docker stop`/`docker start` cycles.

## Management Commands

```bash
docker stop WINDOWS-DEV       # Graceful shutdown
docker start WINDOWS-DEV      # Restart existing container
docker rm -f WINDOWS-DEV      # Delete container (volume persists)
docker logs WINDOWS-DEV       # View startup/install logs
docker exec -it WINDOWS-DEV bash  # Shell into the container OS
```

## Troubleshooting

### "Please bind '/dev/kvm' as a volume" (Windows/Docker Desktop)

Make sure your docker run includes **both**:
```
--device=/dev/kvm -v /dev/kvm:/dev/kvm
```
The script handles this automatically.

### KVM not available in WSL2

Ensure Docker Desktop is updated to a recent version. Older versions shipped WSL2 kernels without KVM support. Check with:
```powershell
wsl -e ls -la /dev/kvm
```

### Slow performance / software emulation

If you see "TCG" in the QEMU logs instead of "KVM", hardware acceleration isn't working. Verify:
1. Virtualization is enabled in BIOS (AMD-V / VT-x)
2. On Windows: Hyper-V is enabled and Docker Desktop uses WSL2 backend
3. On Linux: `kvm` kernel module is loaded
