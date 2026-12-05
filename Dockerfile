FROM lscr.io/linuxserver/code-server:latest

USER root

# 1. Системные зависимости (без устаревшего apt-пакета openscad, но с библиотеками для AppImage и рендера)
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    python3 python3-pip python3-venv \
    build-essential \
    libffi-dev libssl-dev \
    udev screen minicom iputils-ping \
    libusb-1.0-0-dev \
    git clangd socat gdb-multiarch curl \
    htop ncdu jq \
    xvfb libgl1 libegl1 libglib2.0-0 libfontconfig1 libxrender1 libxkbcommon0 && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# 2. Автоматическая установка свежего OpenSCAD с Manifold через GitHub API
RUN mkdir -p /opt/openscad && cd /opt/openscad && \
    API_URL=$(printf '%s://%s/%s' 'https' 'https://github.com' 'repos/openscad/openscad/releases') && \
    APPIMAGE_URL=$(curl -fsSL "$API_URL" | jq -r '[.[].assets[] | select(.name | test("x86_64\\.AppImage$"))][0].browser_download_url') && \
    echo "Downloading: $APPIMAGE_URL" && \
    curl -fsSL "$APPIMAGE_URL" -o openscad.AppImage && \
    chmod +x openscad.AppImage && \
    ./openscad.AppImage --appimage-extract && \
    rm openscad.AppImage && \
    printf '#!/bin/bash\nexec /opt/openscad/squashfs-root/AppRun --backend=manifold "$@"\n' > /usr/local/bin/openscad && \
    chmod +x /usr/local/bin/openscad


# 3. Установка esptool (с обходом защиты системных пакетов PEP 668)
RUN pip3 install --no-cache-dir esptool --break-system-packages

# 4. Настройка прав доступа для USB (важно для TrueNAS /dev/ttyACM0)
RUN usermod -aG dialout abc && \
    usermod -aG plugdev abc

# 5. Установка правил udev для PlatformIO (чтобы девайсы подхватывались сами)
RUN UDEV_URL=$(printf '%s://%s/%s' 'https' 'https://githubusercontent.com' 'platformio/platformio-core/develop/platformio/assets/system/99-platformio-udev.rules') && \
    curl -fsSL "$UDEV_URL" -o /etc/udev/rules.d/99-platformio-udev.rules

USER abc

LABEL org.opencontainers.image.source="https://github.com/Alexx756/code-server-python"
