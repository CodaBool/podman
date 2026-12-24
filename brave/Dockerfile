FROM lscr.io/linuxserver/webtop:fedora-kde

# Install system packages
RUN dnf install -y \
    nodejs-npm \
    gimp \
    kate \
    unzip \
    nano \
    dejavu-sans-fonts \
    google-noto-sans-symbols-fonts \
    google-noto-sans-symbols-2-fonts \
    && dnf clean all

LABEL org.opencontainers.image.source="https://github.com/CodaBool/podman"

# Brave Browser Repo & Install (Using native modern DNF syntax)
RUN dnf config-manager addrepo --from-repofile=https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo \
    && rpm --import https://brave-browser-rpm-release.s3.brave.com/brave-core.asc \
    && dnf install -y brave-browser \
    && dnf clean all

# Claude Code
RUN printf '%s\n' \
    '[claude-code]' \
    'name=Claude Code' \
    'baseurl=https://downloads.claude.ai/claude-code/rpm/stable' \
    'enabled=1' \
    'gpgcheck=1' \
    'gpgkey=https://downloads.claude.ai/keys/claude-code.asc' \
    > /etc/yum.repos.d/claude-code.repo \
    && dnf install -y claude-code \
    && dnf clean all

# Obsidian
RUN set -eux; \
    VERSION=$(curl -fsSL https://raw.githubusercontent.com/obsidianmd/obsidian-releases/master/desktop-releases.json \
      | python3 -c 'import json,sys; print(json.load(sys.stdin)["latestVersion"])'); \
    mkdir -p /opt/obsidian; \
    curl -fsSL \
      "https://github.com/obsidianmd/obsidian-releases/releases/download/v${VERSION}/obsidian-${VERSION}.tar.gz" \
      -o /tmp/obsidian.tar.gz; \
    tar -xzf /tmp/obsidian.tar.gz -C /opt/obsidian --strip-components=1; \
    rm /tmp/obsidian.tar.gz; \
    printf '#!/bin/sh\nexec /opt/obsidian/obsidian --no-sandbox "$@"\n' > /usr/local/bin/obsidian; \
    chmod +x /usr/local/bin/obsidian

# Obsidian launcher
RUN mkdir -p /usr/share/pixmaps \
    && curl -fsSL https://obsidian.md/images/obsidian-logo-gradient.svg \
      -o /usr/share/pixmaps/obsidian.svg \
    && printf '%s\n' \
      '[Desktop Entry]' \
      'Name=Obsidian' \
      'Exec=/usr/local/bin/obsidian %U' \
      'Icon=/usr/share/pixmaps/obsidian.svg' \
      'Type=Application' \
      'Terminal=false' \
      'Categories=Office;TextEditor;Utility;' \
      'StartupWMClass=obsidian' \
      > /usr/share/applications/obsidian.desktop

# Zed
RUN curl -f https://zed.dev/install.sh | sh
# the base image sets HOME=/config, which the runtime volume hides, so copy out of $HOME to /opt
RUN mkdir -p /opt/zed && \
    cp -r "$HOME/.local/zed.app" /opt/zed/app && \
    rm -rf "$HOME/.local/zed.app" "$HOME/.local/bin/zed" && \
    ln -sf /opt/zed/app/bin/zed /usr/local/bin/zed

# Hermes Runtime Setup
# `screen install` runs dnf for the packages this hermes version's Agent Screen needs (Xvnc and a few Xfce parts).
ENV HERMES_RUNTIME_DIR=/opt/hermes/tools
RUN curl -fsSL https://hermes-agent.nousresearch.com/install.sh \
    | HERMES_HOME=/opt/hermes bash -s -- --non-interactive --dir /opt/hermes/hermes-agent \
    && ln -sf /opt/hermes/hermes-agent/.hermes/bin/hermes /usr/local/bin/hermes \
    && HERMES_HOME=/opt/hermes hermes webapp --build-only \
    && HERMES_HOME=/opt/hermes hermes computer-use screen install -y \
    && dnf clean all \
    && rm -rf /opt/hermes/hermes-agent/.build/webapp-workspace \
    && chown -R 1000:1000 /opt/hermes

# GTK decodes every icon in a bwrap sandbox. SELinux blocks bwrap in a container, which crashes the Agent Screen's panel.
# Webtop's proot stands in for bwrap, without isolating anything, so only hermes and what it starts get it.
RUN mkdir /opt/hermes/shims \
    && ln -s /proot-apps/proot /opt/hermes/shims/bwrap \
    && unlink /usr/local/bin/hermes \
    && printf '#!/bin/sh\nPATH=/opt/hermes/shims:$PATH exec /opt/hermes/hermes-agent/.hermes/bin/hermes "$@"\n' > /usr/local/bin/hermes \
    && chmod +x /usr/local/bin/hermes

# Thunar comes in with the Xfce parts and takes "show in folder" from KDE's Dolphin
RUN rm /usr/share/dbus-1/services/org.xfce.Thunar.FileManager1.service

# Hermes gateway as an s6 service; it also serves the Webapp (init.sh)
ENV HERMES_HOME=/config/.hermes
COPY s6/ /etc/s6-overlay/s6-rc.d/
RUN touch /etc/s6-overlay/s6-rc.d/user/contents.d/svc-hermes-gateway
