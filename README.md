# code-server-python

Готовый Docker-образ [code-server](https://github.com/coder/code-server) (VS Code в браузере) на базе
[linuxserver/code-server](https://github.com/linuxserver/docker-code-server), расширенный Python-окружением и
инструментами для работы с микроконтроллерами и 3D-моделями. Это та самая оболочка, в которой живёт и работает
ваша среда разработки, — поэтому всё внутри подбиралось с расчётом на реальную ежедневную работу: прошивка
ESP-плат, общение с железом через COM-порты, рендер 3D-превью и удобный терминальный набор.

---

## Что внутри

Образ собран поверх свежего `lscr.io/linuxserver/code-server:latest` и включает:

### 🐍 Python-окружение
- `python3`, `python3-pip`, `python3-venv`
- `build-essential`, `libffi-dev`, `libssl-dev` — сборка нативных расширений
- `esptool` (глобально, с `--break-system-packages` для обхода PEP 668) — прошивка ESP32/ESP8266

### 🧰 Инструменты для железа
- `git`, `clangd`, `socat`, `gdb-multiarch`, `curl`
- `udev`, `screen`, `minicom`, `iputils-ping`, `libusb-1.0-0-dev`
- Пользователь `abc` добавлен в группы `dialout` и `plugdev` — доступ к `/dev/ttyACM0` и прочим USB-устройствам
- Правила udev от PlatformIO в `/etc/udev/rules.d/99-platformio-udev.rules` — платы подхватываются автоматически

### 🧊 OpenSCAD с Manifold-бэкендом (многопоточный рендер)
- Вместо устаревшего apt-пакета ставится свежий OpenSCAD **AppImage** прямо с GitHub Releases (через GitHub API)
- Движок рендера — **Manifold** (`--backend=manifold`): многопоточный, использует все ядра CPU (в отличие от старого
  однопоточного CGAL). Бэкенд можно переопределить через переменную окружения `OPENSCAD_BACKEND` (например, `CGAL`)
- Библиотеки для работы AppImage и виртуального рендера: `xvfb`, `libgl1`, `libegl1`, `libglvnd0`, `libglx0`,
  `libopengl0`, `libglx-mesa0`, `libgl1-mesa-dri`, `libdrm2`, `libgbm1`, `libharfbuzz0b`, `libwayland-client0`,
  `libx11-xcb1`, `libice6`, `libsm6`, `libglib2.0-0`, `libfontconfig1`, `libxrender1`, `libxkbcommon0`
- Обёртка `/usr/local/bin/openscad` добавляет бандл библиотек AppImage в `LD_LIBRARY_PATH` и, если `DISPLAY` не задан,
  автоматически запускает OpenSCAD под **Xvfb** (`xvfb-run -a`) — так PNG-превью собирается даже в headless-контейнере
- **arm64**: AppImage существует только для x86_64, поэтому на arm64 как запасной ставится apt-пакет `openscad`
  (2021.01, CGAL) — превью работает, но без многопоточного Manifold

### ⚙️ Утилиты
- `htop`, `ncdu`, `jq`

---

## Быстрый старт

```bash
# собрать образ из Dockerfile
docker build -t code-server-python .

# запустить с пробросом USB-порта для прошивки плат
docker run -d \
  --name code-server-python \
  -p 8443:8443 \
  -v "$PWD:/config/workspace" \
  -v /dev/ttyACM0:/dev/ttyACM0 \
  --device-cgroup-rule 'c 166:* rmrw' \
  code-server-python
```

После запуска откройте `http://localhost:8443` и введите пароль (см. логи контейнера — по умолчанию из
переменной окружения `PASSWORD`).

---

## История версий (Dockerfile)

Ведётся прямо из git-истории репозитория:

| Коммит | Дата | Описание |
|---|---|---|
| `19b4dcb` | 2026-12-05 | **fix(docker): починен рендер 3D-превью + многопоточный Manifold** — исправлены битые URL GitHub API и raw-файла udev (`https://https://...` ломал сборку); добавлены недостающие библиотеки для AppImage (GLVND/mesa/xcb/ICU); обёртка OpenSCAD сама поднимает Xvfb для headless-рендера; бэкенд по умолчанию — Manifold (все ядра CPU); на arm64 — запасной apt-пакет `openscad` (CGAL) |
| `892a262` | 2026-12-05 | **fix(docker): AppImage вместо apt OpenSCAD + починен URL udev** — удалён устаревший apt-пакет `openscad`, свежий OpenSCAD с Manifold ставится через GitHub API; добавлены библиотеки для AppImage и рендера; исправлен битый URL правил PlatformIO udev |
| `2aee195` | 2026-12-04 | **fix(docker): OpenSCAD + виртуальный рендер для 3D-превью** — добавлены `openscad`, `xvfb`, OpenGL-библиотеки; включён `--no-install-recommends`; поправлен URL правил udev |
| `fe6e707` | 2026-03-08 | **add htop ncdu jq** — добавлены системные утилиты для мониторинга и работы с JSON |
| `810511c` (tag `latest`) | 2026-03-08 | **Update Dockerfile with dependencies and configurations** — добавлены `socat`, `gdb-multiarch`, `curl`; `esptool` переведён на `--break-system-packages`; настроены USB-права и udev-правила PlatformIO |
| `f6dc119` | 2026-03-08 | **Modify Dockerfile to add more features** — расширен набор пакетов (`build-essential`, `libffi-dev`, `libssl-dev`, `udev`, `screen`, `minicom`, `iputils-ping`, `libusb-1.0-0-dev`, `git`, `clangd`), добавлена глобальная установка `esptool`, права пользователя `abc` на USB |
| `8d7ee6c` | 2026-03-07 | **Add Dockerfile and workflow** — базовый Dockerfile (Python + `USER abc`) и GitHub Actions workflow для публикации образа |
| `6af6312` | 2026-03-07 | **Initial commit** — начальная версия репозитория |

---

## CI/CD

В `.github/workflows/docker-publish.yml` настроена автоматическая сборка и публикация образа в **GHCR**
(`ghcr.io/Alexx756/code-server-python`):

- **Триггеры:** push в `main`, теги `v*.*.*`, еженедельный крон (вс, 02:00), ручной запуск
- **Платформы:** `linux/amd64` и `linux/arm64`
- **Теги:** `latest`, ветка/PR, semver (`v{version}`, `{major}.{minor}`), короткий SHA
- **Кэш:** Buildx cache из GitHub Actions (`type=gha`)

---

## Ссылки

- Репозиторий: <https://github.com/Alexx756/code-server-python>
- Образ: `ghcr.io/Alexx756/code-server-python` (см. `org.opencontainers.image.source` в labels Dockerfile)