# FPGA development image: NVC, GHDL, Python (VUnit + cocotb + VCST).
# Vivado, Quartus and Riviera-PRO are NOT in the image; they are bind-mounted at /tools
# and picked up at shell start by /etc/profile.d/fpga-tools.sh.
#
# Ubuntu 24.04 LTS: supported host OS for current Vivado and Quartus releases,
# and both NVC and GHDL publish prebuilt binaries for it.
FROM ubuntu:24.04

ARG NVC_VERSION=1.23.1
ARG GHDL_VERSION=6.1.0
# llvm or gcc: both compile to native code. gcc additionally supports gcov coverage.
ARG GHDL_BACKEND=llvm
# Branch, tag or commit of https://github.com/joshrsmith/vcst
ARG VCST_REF=main
ARG GLAB_VERSION=1.140.0

ENV DEBIAN_FRONTEND=noninteractive

# Base tooling, Python, GHDL runtime requirements.
# git lfs install --system sets up the Git LFS filters in /etc/gitconfig for every user,
# so clones (CI checkouts included) fetch the LFS files.
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl wget git git-lfs openssh-client make gcc g++ libc6-dev zlib1g-dev \
        python3 python3-venv python3-dev python3-pip python3-tk \
        libgnat-13 libllvm18 \
        locales sudo less nano unzip xz-utils file bc lsb-release procps htop \
        gtkwave \
    && locale-gen en_US.UTF-8 \
    && git lfs install --system \
    && rm -rf /var/lib/apt/lists/*

ENV LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8

# Shared libraries Vivado, Quartus and Questa expect from the host OS (GUI included)
RUN apt-get update && apt-get install -y --no-install-recommends \
        libncurses6 libtinfo6 libcrypt1 libusb-1.0-0 libudev1 \
        libx11-6 libx11-xcb1 libxext6 libxrender1 libxtst6 libxi6 libxft2 libxss1 \
        libxrandr2 libxcursor1 libxcomposite1 libxdamage1 libxfixes3 libsm6 libice6 \
        libxcb1 libxcb-xinerama0 libxcb-icccm4 libxcb-image0 libxcb-keysyms1 \
        libxcb-render-util0 libxcb-xkb1 libxcb-cursor0 libxkbcommon-x11-0 \
        libfreetype6 libfontconfig1 fonts-dejavu-core \
        libgtk-3-0t64 libglib2.0-0t64 libpng16-16t64 libnss3 libasound2t64 libgbm1 \
        libgl1 libegl1 libdbus-1-3 \
        xauth x11-utils \
    && rm -rf /var/lib/apt/lists/*

# XFCE desktop over RDP, for the vendor installers and other GUI tools
RUN apt-get update && apt-get install -y --no-install-recommends \
        xrdp xorgxrdp dbus-x11 \
        xfce4 xfce4-terminal mousepad adwaita-icon-theme \
    && rm -rf /var/lib/apt/lists/*

# Google Chrome (the .deb also registers Google's apt repository for updates)
RUN curl -fsSL -o /tmp/chrome.deb \
        https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb \
    && apt-get update && apt-get install -y --no-install-recommends /tmp/chrome.deb \
    && rm -rf /tmp/chrome.deb /var/lib/apt/lists/*

# NVC (official .deb for Ubuntu 24.04)
RUN curl -fsSL -o /tmp/nvc.deb \
        "https://github.com/nickg/nvc/releases/download/r${NVC_VERSION}/nvc_${NVC_VERSION}-1_amd64_ubuntu-24.04.deb" \
    && apt-get update && apt-get install -y --no-install-recommends /tmp/nvc.deb \
    && rm -rf /tmp/nvc.deb /var/lib/apt/lists/*

# GHDL (official prebuilt tarball for Ubuntu 24.04)
RUN mkdir -p /opt/ghdl \
    && curl -fsSL "https://github.com/ghdl/ghdl/releases/download/v${GHDL_VERSION}/ghdl-${GHDL_BACKEND}-${GHDL_VERSION}-ubuntu24.04-x86_64.tar.gz" \
        | tar xz --strip-components=1 -C /opt/ghdl
ENV PATH=/opt/ghdl/bin:$PATH

# Python environment, owned by the dev user so `pip install` works without sudo
ENV VIRTUAL_ENV=/opt/venv
ENV PATH=$VIRTUAL_ENV/bin:$PATH
COPY docker/requirements.txt /tmp/requirements.txt
RUN python3 -m venv $VIRTUAL_ENV \
    && pip install --no-cache-dir --upgrade pip \
    && pip install --no-cache-dir "git+https://github.com/joshrsmith/vcst@${VCST_REF}" \
        -r /tmp/requirements.txt \
    && pip check \
    && chown -R ubuntu:ubuntu $VIRTUAL_ENV

# What Vivado's scripts/installLibs.sh (2026.1) installs and is not in the image yet. Left out:
# GTK/NSS/X11 development headers (the runtime libraries are above) and libtinfo5/libncurses5,
# which Ubuntu 24.04 no longer has and Vivado brings along itself.
RUN apt-get update && apt-get install -y --no-install-recommends \
        libc6-dev-i386 net-tools graphviz zip xvfb libtool libyaml-dev fdisk libsecret-1-0 \
    && rm -rf /var/lib/apt/lists/*

# Libraries that Riviera-PRO 2026.10 needs and that are not in the image yet: those its installer asks for,
# libopengl0, without which vsim does not start, and what ldd misses in its bin directory.
# Some of its files also want libpython3.so, which Ubuntu does not have: link it to the Python of the image.
RUN apt-get update && apt-get install -y --no-install-recommends \
        libpulse-mainloop-glib0 libsnappy1v5 libwebpdemux2 libxcb-dri2-0 libxslt1.1 \
        libopengl0 libwebpmux3 libwayland-server0 \
    && ln -s "$(python3 -c 'import sysconfig; print(sysconfig.get_config_var("INSTSONAME"))')" \
        /usr/lib/x86_64-linux-gnu/libpython3.so \
    && python3 -c 'import ctypes; ctypes.CDLL("libpython3.so")' \
    && rm -rf /var/lib/apt/lists/*

# GitHub command line client (GitHub's apt repository). No login in the image: give it
# GH_TOKEN at run time instead.
RUN install -d -m 0755 /etc/apt/keyrings \
    && curl -fsSL -o /etc/apt/keyrings/githubcli-archive-keyring.gpg \
        https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    && chmod 644 /etc/apt/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
        > /etc/apt/sources.list.d/github-cli.list \
    && apt-get update && apt-get install -y --no-install-recommends gh \
    && rm -rf /var/lib/apt/lists/*

# GitLab command line client (official .deb)
RUN cd /tmp && url="https://gitlab.com/gitlab-org/cli/-/releases/v${GLAB_VERSION}/downloads" \
    && deb="glab_${GLAB_VERSION}_linux_amd64.deb" \
    && curl -fsSL -O "$url/$deb" -O "$url/checksums.txt" \
    && grep " $deb\$" checksums.txt | sha256sum -c - \
    && dpkg -i "$deb" \
    && rm -f "$deb" checksums.txt

# Terminal sessions that go on when the terminal is closed or VS Code loses its connection
RUN apt-get update && apt-get install -y --no-install-recommends tmux \
    && rm -rf /var/lib/apt/lists/*

# Vendor tools live on the host and are mounted here
RUN mkdir -p /tools && echo 'ubuntu ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/ubuntu
COPY docker/fpga-tools.sh /etc/profile.d/fpga-tools.sh
COPY docker/fpga-sim.sh /etc/profile.d/fpga-sim.sh
COPY docker/fpga-env-check /usr/local/bin/fpga-env-check
COPY docker/install-claude /usr/local/bin/install-claude
COPY docker/vivado /usr/local/lib/fpga/bin/vivado
RUN chmod 755 /usr/local/bin/fpga-env-check /usr/local/bin/install-claude /usr/local/lib/fpga/bin/vivado \
    && echo '. /etc/profile.d/fpga-tools.sh' >> /etc/bash.bashrc \
    && echo '. /etc/profile.d/fpga-sim.sh' >> /etc/bash.bashrc

# Default simulator; with Questa on PATH VUnit would otherwise pick it first.
# use_nvc / use_ghdl / use_questa / use_riviera (fpga-sim.sh) change it for the current shell.
ENV VUNIT_SIMULATOR=nvc

# XRDP: loopback only, VS Code forwards the port to the host (devcontainer.json).
# Desktop sessions do not inherit the image's ENV, so hand it over in /etc/environment.
COPY docker/start-xrdp /usr/local/bin/start-xrdp
COPY docker/startwm.sh /etc/xrdp/startwm.sh
RUN chmod 755 /usr/local/bin/start-xrdp /etc/xrdp/startwm.sh \
    && sed -i 's|^port=3389$|port=tcp://.:33890|' /etc/xrdp/xrdp.ini \
    && grep -qx 'port=tcp://.:33890' /etc/xrdp/xrdp.ini \
    && env | grep -E '^(PATH|LANG|LC_ALL|VIRTUAL_ENV|VUNIT_SIMULATOR)=' > /etc/environment

USER ubuntu
WORKDIR /home/ubuntu
# Mount points of the Chrome profile, glab login and SSH volumes; created here so the volumes
# start out owned by ubuntu
RUN mkdir -p -m 700 /home/ubuntu/.config/google-chrome /home/ubuntu/.config/glab-cli \
    /home/ubuntu/.ssh
CMD ["/bin/bash"]
