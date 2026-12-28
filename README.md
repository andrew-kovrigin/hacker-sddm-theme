# Command Core — тема входа SDDM + сплеш KSplash

**Русский** | [English](README.en.md)

Живая Matrix-сцена 1-в-1 с валпапером рабочего стола
(`org.local.hackermatrix`, `~/.local/share/plasma/wallpapers/org.local.hackermatrix/contents/ui/main.qml`)
на экране входа SDDM и на сплеше Plasma: тот же нативный QML Canvas-движок
(`wallpaper.js`), те же 4 слоя дождя с плавным падением (`frac`), те же цвета
и те же две живые панели по краям:

- слева — `PROCESS SNAPSHOT / TOP CPU` (вывод `code/procs.sh`, `ps --sort=-pcpu`);
- справа — `SYSTEM TELEMETRY / LIVE` (вывод `code/sysinfo.sh`).

Форма входа и композиция сплеша стоят по центру в свободном коридоре между
панелями — поле дождя ничем не заливается (никакого «чистого канала» слева).

Тема ставится в `/usr/share/sddm/themes/hacker-matrix` (`Current=hacker-matrix`
в `/etc/sddm.conf`); сплеш — в локальный пакет KSplash `org.local.hackermatrix`
(`Engine=KSplashQML`, `Theme=org.local.hackermatrix` в `~/.config/ksplashrc`).

## Скриншоты

![Экран входа SDDM](preview.png)

*Экран входа SDDM: консоль входа по центру, живые панели `PROCESS SNAPSHOT / TOP CPU`
слева и `SYSTEM TELEMETRY / LIVE` справа — поверх того же Matrix-дождя валпапера.*

![Сплеш KSplash «Command core»](splash-package/contents/previews/splash.png)

*Сплеш Plasma (KSplash): та же сцена дождя и те же живые панели, композиция
«Command core» по центру.*

## Быстрый старт

```bash
# Просмотр в браузере (без перезагрузки): тот же wallpaper.js + форма входа
xdg-open /home/unknown/hacker-sddm-theme/preview-login.html

# Проверка загрузки темы greeter'ом (рендер строго в Xvfb, окно на рабочий
# стол не выйдет — WAYLAND_DISPLAY нужно снять, иначе greeter уйдёт в Wayland):
xvfb-run -a -s "-screen 0 1920x1080x24 -ac +extension RANDR" bash -c \
  'unset WAYLAND_DISPLAY; export QT_QPA_PLATFORM=xcb; \
   sddm-greeter-qt6 --test-mode --theme /home/unknown/hacker-sddm-theme'

# Проверка сплеша аналогично:
xvfb-run -a -s "-screen 0 1920x1080x24 -ac +extension RANDR" bash -c \
  'unset WAYLAND_DISPLAY; export QT_QPA_PLATFORM=xcb; \
   ksplashqml --test --nofork /home/unknown/hacker-sddm-theme/splash-package'

# Установка: тема SDDM (нужен sudo) + локальный сплеш
bash /home/unknown/hacker-sddm-theme/install.sh
# Только сплеш, без sudo:
bash /home/unknown/hacker-sddm-theme/install.sh --splash-only
```

Новый экран входа появляется при следующем выходе из сеанса или перезагрузке.

## Состав файлов

| Файл | Назначение |
| --- | --- |
| `Main.qml` | тема SDDM: Canvas-сцена валпапера + центрированная консоль входа |
| `wallpaper.js` | общий движок сцены: слои, `tick()`, `paint()`, панели (QML и браузер) |
| `code/procs.sh`, `code/sysinfo.sh` | живые данные панелей (копии скриптов валпапера) |
| `metadata.desktop`, `theme.conf` | метаданные `hacker-matrix` (SDDM API 2.0, Qt 6) |
| `preview.png` | скриншот темы 1600×900 с реального рендера greeter'а |
| `preview-login.html`, `wallpaper.html` | браузерный предпросмотр входа и фона |
| `install.sh` | установка темы в `/usr/share/sddm/themes/hacker-matrix`, синхронизация сплеша, выбор SDDM |
| `splash-package/` | исходник KSplash `org.local.hackermatrix`: `Splash.qml` + тот же `wallpaper.js`, `code/`, Parrot APNG в `images/` |
| `design/` | архив предыдущего дизайна «Quiet Gate» (макет FigCraft) — с текущей темой не совпадает |
| `HISTORY.md` | история разработки |

## Дизайн

Палитра формы входа — прежняя «Quiet Gate» (`surface #0C1712`, `pine #1C3A2B`,
`sage #8AA897`, `phosphor #6CF2A8`, `ink #E6F5EC`, ошибка — `amber #E7A85B`),
но фон — точная сцена валпапера: база `#020604`, затухание трейлов 0.18,
хвосты `rgba(0,150,75,…)`, головы `rgba(200,255,225,…)`; звёзд, скан-полосы,
параллакса от мыши и фейковой телеметрии больше нет. Под текстом формы —
тонкая тёмная обводка (`Text.Outline #020604`), чтобы он читался поверх дождя.

Состояния формы: `ready` → `verifying` («Signing in…» с точками) → `denied`
(«Password not recognised. Try again.», янтарные рамка поля и маркер).
Выбор пользователя — чипы, выбор сессии — один кликабельный селектор,
`Esc` очищает пароль. На узких экранах ширина консоли ограничена коридором
между панелями (`corridorW`), высота при необходимости масштабируется.

Сплеш: анимированный Parrot (`images/parrot-green.png`, APNG) по центру с
заголовком «Command core», подзаголовком «Starting Parrot Security» и
циклической полосой загрузки на 6 с.

## Архитектура и производительность

**Почему QML Canvas, а не QtWebEngine:** в этой сборке SDDM 0.21 / Qt 6.8
`WebEngineView` ронял greeter (`QtWebEngineQuick::initialize() must be called
from the Qt gui thread`). Вся графика — нативный `QML Canvas`
(`FramebufferObject` + `Cooperative`, как в валпапере), кадр каждые 33 мс
от `Timer` при `running: root.visible` — та же частота и физика `tick()`,
что на рабочем столе.

**Живые данные** — `P5Support.DataSource` (модуль `org.kde.plasma.plasma5support`
установлен и работает внутри greeter'а). Каденция как в валпапере: телеметрия
каждые 15 с, процессы — на каждом третьем тике (~45 с). Одно уточнение для
короткой жизни экранов: `TOP CPU` дополнительно грузится через 600 мс после
старта, иначе на экране входа стабильно висела бы надпись
`[loading process snapshot...]`. Скрипты вызываются через `Qt.resolvedUrl()`
относительно самой темы, поэтому работают и из исходников, и из
`/usr/share/sddm/themes/hacker-matrix`.

## Возможные нюансы

- **Виртуальная клавиатура.** SDDM принудительно включает input context
  `qtvirtualkeyboard`; в `Main.qml` вызывается `Qt.inputMethod.hide()` при
  старте и при смене видимости, поэтому экран входа остаётся чистым, а
  физическая клавиатура работает обычным образом.
- **Автовход.** В `/etc/sddm.conf` сейчас есть `[Autologin] Session=plasma` —
  из-за него экран входа при загрузке пропускается. Закомментируйте секцию,
  чтобы увидеть тему.
- **Проверка в `--test-mode`.** Сообщение
  `Socket error: QLocalSocket::connectToServer: Invalid name` — норма:
  демона SDDM в этом режиме нет. Пустые скриншоты Canvas получаются, если не
  снять `WAYLAND_DISPLAY` или экран Xvfb меньше окна greeter'а — см. команды
  выше.
- **Откат на LightDM:**

  ```bash
  sudo ln -sfn /lib/systemd/system/lightdm.service /etc/systemd/system/display-manager.service
  sudo reboot
  ```
