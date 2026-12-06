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
    xvfb libgl1 libegl1 libglib2.0-0 libfontconfig1 libxrender1 libxkbcommon0 \
    libglvnd0 libglx0 libopengl0 libglx-mesa0 libgl1-mesa-dri \
    libdrm2 libgbm1 libharfbuzz0b libwayland-client0 libx11-xcb1 \
    libice6 libsm6 && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# 2. Установка свежего OpenSCAD.
#    amd64: AppImage с Manifold (новый многопоточный движок) через GitHub API. AppImage распаковывается (FUSE не нужен);
#           обёртка добавляет бандл библиотек в LD_LIBRARY_PATH и поднимает Xvfb для PNG-превью в headless.
#    arm64: запасной apt-пакет openscad (старый CGAL, однопоточный) — превью работает, но без Manifold.
ARG TARGETARCH
RUN set -eux; \
    if [ "$TARGETARCH" = "amd64" ]; then \
        mkdir -p /opt/openscad && cd /opt/openscad && \
    API_URL='https://api.github.com/repos/openscad/openscad/releases' && \
    APPIMAGE_URL=$(curl -fsSL "$API_URL" | jq -r '[.[].assets[] | select(.name | test("x86_64\\.AppImage$"))][0].browser_download_url') && \
    test -n "$APPIMAGE_URL" && \
    test "$APPIMAGE_URL" != "null" && \
    echo "Downloading: $APPIMAGE_URL" && \
    curl -fsSL "$APPIMAGE_URL" -o openscad.AppImage && \
    chmod +x openscad.AppImage && \
    ./openscad.AppImage --appimage-extract && \
    rm openscad.AppImage && \
        chmod -R a+rX /opt/openscad && \
        printf '%s\n' \
          '#!/bin/bash' \
          '# Обёртка OpenSCAD: по умолчанию Manifold (многопоточный рендер, все ядра CPU).' \
          '# Если нет DISPLAY (headless) — автоматически запускаем под Xvfb, иначе PNG-превью не соберётся.' \
          'export LD_LIBRARY_PATH=/opt/openscad/squashfs-root/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}' \
          'BACKEND="${OPENSCAD_BACKEND:-manifold}"' \
          'if [ -z "$DISPLAY" ]; then' \
          '    exec xvfb-run -a /opt/openscad/squashfs-root/AppRun --backend="$BACKEND" "$@"' \
          'else' \
          '    exec /opt/openscad/squashfs-root/AppRun --backend="$BACKEND" "$@"' \
          'fi' > /usr/local/bin/openscad && \
        chmod +x /usr/local/bin/openscad; \
    else \
        apt-get update && \
        apt-get install -y --no-install-recommends openscad && \
        apt-get clean && rm -rf /var/lib/apt/lists/* && \
        printf '#!/bin/bash\nexec /usr/bin/openscad "$@"\n' > /usr/local/bin/openscad && \
        chmod +x /usr/local/bin/openscad; \
    fi


# 3. Установка esptool (с обходом защиты системных пакетов PEP 668)
RUN pip3 install --no-cache-dir esptool --break-system-packages

# 4. Настройка прав доступа для USB (важно для TrueNAS /dev/ttyACM0)
RUN usermod -aG dialout abc && \
    usermod -aG plugdev abc

# 5. Установка правил udev для PlatformIO (чтобы девайсы подхватывались сами)
RUN UDEV_URL='https://raw.githubusercontent.com/platformio/platformio-core/develop/platformio/assets/system/99-platformio-udev.rules' && \
    curl -fsSL "$UDEV_URL" -o /etc/udev/rules.d/99-platformio-udev.rules

USER abc

LABEL org.opencontainers.image.source="https://github.com/Alexx756/code-server-python"
