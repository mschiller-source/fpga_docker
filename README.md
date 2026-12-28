# FPGA development container

An Ubuntu 24.04 image for FPGA work in a VS Code dev container:

- NVC and GHDL simulators, with VUnit, cocotb and VCST in a Python environment
- an XFCE desktop over RDP, for vendor GUIs and installers
- Google Chrome, `gh`, `glab`, Git LFS and `tmux`
- `install-claude`, which downloads the `claude` command. The dev container runs it when it is created.

Vivado, Quartus, Questa and Riviera-PRO are not in the image. You install them on the host and the
container mounts them.

GitHub Actions builds the image from this repository and publishes it as
`ghcr.io/mschiller-source/fpga_docker:latest`. No login is needed to pull it.

## Using it in a project

Copy [.devcontainer/devcontainer.json](.devcontainer/devcontainer.json) into your
project's `.devcontainer/` folder, then run **Dev Containers: Reopen in Container** in
VS Code.

You need on the host:

- Docker, and VS Code with the Dev Containers extension
- a `~/.claude` directory, which the container mounts for Claude Code. Create it with
  `mkdir -p ~/.claude` if you don't use Claude Code.

## Environment variables

`devcontainer.json` reads these variables from the host. All of them are optional.

| Variable | What it does | If unset |
|---|---|---|
| `FPGA_TOOLS_DIR` | Host directory with your Vivado, Quartus, Questa and Riviera-PRO installs and license files. It is mounted at `/tools` in the container. | `/tools` |
| `FPGA_MAC_ADDRESS` | MAC address for the container. Set it to the address your node-locked licenses are tied to. | Docker picks a random address, so node-locked licenses won't match. |
| `GH_TOKEN` | GitHub token for `gh` and for git over HTTPS. | `gh` is installed but not logged in. |
| `RDP_PASSWORD` | Password for the `ubuntu` user when you log in over RDP. | A random one that nobody knows. Set your own in the container with `sudo passwd ubuntu`; it is gone after a rebuild. |

### Setting them

VS Code reads these when it starts, from its own environment. Setting them in a
terminal after VS Code is already running has no effect.

The most reliable place on a Linux desktop is a systemd user environment file, which
applies to everything you start after you log in, including VS Code launched from the
app menu. Create `~/.config/environment.d/fpga-docker.conf`:

```
FPGA_TOOLS_DIR=/home/you/fpga-tools
FPGA_MAC_ADDRESS=02:xx:xx:xx:xx:xx
GH_TOKEN=github_pat_...
RDP_PASSWORD=choose-one
```

Then protect it, because it holds your token, and log out and back in:

```
chmod 600 ~/.config/environment.d/fpga-docker.conf
```

Instead, you can `export` the variables in `~/.bashrc` and always start VS Code from
a terminal with `code`.

If you use VS Code's Remote SSH, set the variables on the remote machine, where
Docker runs.

### After changing them

The container gets these values when it is created. After you change one, run
**Dev Containers: Rebuild Container**. Reopening the window is not enough.

To check them inside the container:

```
echo "$GH_TOKEN" | cut -c1-12   # start of the token
gh auth status
cat /sys/class/net/eth0/address  # the MAC address
fpga-env-check                   # every tool, including the vendor tools under /tools
```

## Vendor tools and licenses

Inside `FPGA_TOOLS_DIR`, the container finds the newest installed version of each tool
and puts it on `PATH`:

- Vivado: `Xilinx/<version>/Vivado` or `Xilinx/Vivado/<version>`
- Quartus: `altera*/<version>/quartus` or `intelFPGA*/<version>/quartus`, with Questa
  from the same install
- Riviera-PRO: `Aldec/Riviera-PRO-<version>-x64` or `Riviera-PRO-<version>-x64`. To use another
  version than the newest, set `VUNIT_RIVIERAPRO_PATH` to its `bin` directory.

It picks up these license files from the top of that directory (`aldec.lic` also from `Aldec/`):

- `Xilinx.lic` for Vivado. Vivado 2026.1 needs the `License_Tier:BASIC` entries first.
- `altera_license.dat` for Quartus and Questa
- `aldec.lic` for Riviera-PRO

This happens in login shells and interactive shells. A script that runs in neither, such as a
CI job, has to run `. /etc/profile.d/fpga-tools.sh` first.

## Desktop over RDP

The container starts XRDP on port 33890, and VS Code forwards it to the host. Connect
an RDP client to `localhost:33890` and log in as `ubuntu` with your `RDP_PASSWORD`. If
that port is already taken on the host, VS Code forwards another one: check the
**Ports** view.

## Claude Code without VS Code

The Claude panel in VS Code belongs to the connection of the window. It ends when the window is reloaded, or
when the computer you work on is offline for more than 3 hours. A session in `tmux` goes on. In a
terminal of the container:

```
tmux new -As claude      # opens this session, or creates it
claude                   # or "claude --resume" for a conversation from the panel. Close it there first.
```

`Ctrl+B`, then `D` leaves it running. To get back in without VS Code, on the machine where Docker runs:

```
docker ps                # the name of the container
docker exec -it -u ubuntu <container> tmux new -As claude
```

The container goes on when you close VS Code (`shutdownAction` in `devcontainer.json`), until you stop it with
`docker stop <container>`. Stopping it, rebuilding it or restarting the machine ends the session. The conversations are in
`~/.claude` on the host, so `claude --resume` still finds them.

## Simulators

NVC is the default simulator for VUnit, VCST and cocotb. To switch for the current
shell, run `use_nvc`, `use_ghdl`, `use_questa` or `use_riviera`. `which_sim` shows which one is
active.

## License

BSD 2-Clause, see [LICENSE](LICENSE).
