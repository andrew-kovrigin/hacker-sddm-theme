# История: Hacker Matrix — экран входа и сплеш

Дата: 2026-12-27  
Рабочая директория: `/home/unknown` (не git-репозиторий)

## Цель

Сделать экран входа (login/greeter) в том же стиле, что и анимированный обои
`/home/unknown/animated-wallpaper.html` (Matrix-дождь, HUD-панели SYS/TELEMETRY и
NET/TRACE, скан-импульс, зелёная CRT/виньетка). Затем совместить со сплеш-скрином
Parrot после логина.

## Исходное состояние

- Обои рабочего стола: `/home/unknown/animated-wallpaper.html` (HTML Canvas),
  подключены через плазмоид `org.local.hackermatrix`
  (`~/.config/plasma-org.kde.plasma.desktop-appletsrc`, `Url=file:///home/unknown/animated-wallpaper.html`).
- Display manager до изменений: **LightDM + slick-greeter**
  (`/etc/systemd/system/display-manager.service -> /lib/systemd/system/lightdm.service`).
- В системе также установлен **SDDM 0.21.0** (`sddm-greeter-qt6`, Qt 6.8.2) и
  QML-модули QtWebEngine (`qml6-module-qtwebengine`), сессии Plasma Wayland/X11.
- Сплеш после логина: `~/.config/ksplashrc` → `Engine=KSplashQML`, `Theme=Parrot_Theme`;
  активный look-and-feel — `org.echo.desktop` (`/etc/xdg/kdeglobals`),
  его сплеш — `/usr/share/plasma/look-and-feel/org.echo.desktop/contents/splash/Splash.qml`
  с анимацией `images/animation.gif` (Parrot, 704×704, 140 кадров).

## Попытка 1 (не сработала): SDDM + QtWebEngine

Идея: рендерить тот же `wallpaper.html` внутри темы SDDM через `QtWebEngine 1.15/WebEngineView`,
а поверх — HUD-форму логина.

Результат: SDDM запускался, но greeter падал до показа экрана. Проверка:

```bash
QT_QPA_PLATFORM=offscreen sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/hacker-matrix
```

Ошибка:

```
QtWebEngineQuick::initialize() must be called from the Qt gui thread.
```

Базовая тема `breeze` в том же режиме грузилась нормально. Вывод: QtWebEngine внутри
`sddm-greeter-qt6` (Qt 6.8 / SDDM 0.21 на этой системе) использовать нельзя.

## Решение: нативный QML Canvas

Графика валпапера перенесена в чистый QML Canvas (без WebEngine/HTML-движка):

- `wallpaper.js` — порт логики `animated-wallpaper.html`: те же глифы/цвета,
  матричный дождь, звёзды, HUD-панели `SYS/TELEMETRY` и `NET/TRACE`, скан-импульс,
  CRT scanlines и виньетка.
- `Main.qml` — тема SDDM (API 2.0, Qt6): Canvas-фон + панель авторизации в том же
  стиле (`[user]`, `[pass]`, выбор сессии, `[ AUTHENTICATE ]`, кнопки SUSPEND/REBOOT/POWER OFF,
  часы, подпись `command core // auth-gate`, анимация отказа при неверном пароле).
  Логин: `sddm.login(user, password, sessionIndex)`.

Проверка рендера (реальный скриншот):

```bash
Xvfb :99 -screen 0 1600x900x24 -nolisten tcp &
DISPLAY=:99 sddm-greeter-qt6 --test-mode --theme /home/unknown/hacker-sddm-theme &
# снимок окна greeter -> hacker-sddm-theme/preview.png
```

Тема грузится без QML-ошибок, анимация рисуется.

## Проблема 2: выезжала виртуальная клавиатура

Причина: SDDM принудительно включает input context `qtvirtualkeyboard`
(`libqtvirtualkeyboardplugin.so` загружался в greeter). На десктопе это закрывало
нижнюю часть экрана входа.

Исправление в `Main.qml`: принудительно скрывать экранную клавиатуру

- при старте (`Component.onCompleted`),
- при изменении видимости (`Qt.inputMethod.onVisibleChanged`),
- при фокусе на полях ввода (`onActiveFocusChanged`).

Физическая клавиатура при этом работает как обычно.

## Проблема 3: экран входа не появился после первой установки

Причина — старая (WebEngine) версия темы была установлена в
`/usr/share/sddm/themes/hacker-matrix`, а рабочая Canvas-версия лежала только в
`/home/unknown/hacker-sddm-theme`. Нужно было переустановить тему (`install.sh`)
и перезагрузиться. Также в `/etc/sddm.conf` есть `[Autologin] Session=plasma` —
если экран входа пропускается, секцию автологина нужно закомментировать.

## Сплеш после логина (совмещение с Parrot)

Сделан пакет Look-and-Feel `org.local.hackermatrix` (KSplash/Plasma):

- фон — тот же живой Matrix-Canvas (`wallpaper.js`);
- по центру — оригинальная 140-кадровая анимация попугая Parrot из
  `org.echo.desktop/contents/splash/images/animation.gif`, перекрашенная в HUD-зелёный
  (с сохранением альфы) → `images/parrot-green.png`;
- спиннер busy — зелёная версия `busywidget.svgz` → `busywidget-green.svg`;
- рамка/угловые акценты/подписи в стиле логин-экрана:
  `command core // boot`, `WELCOME TO PARROT SECURITY // COMMAND CORE`, прогресс-бар.

Установка (выполнено):

```bash
kpackagetool6 --install /home/unknown/hacker-sddm-theme/splash-package --type Plasma/LookAndFeel
# установлен в ~/.local/share/plasma/look-and-feel/org.local.hackermatrix/
```

Конфиг пользователя переключён:

```ini
# ~/.config/ksplashrc
[KSplash]
Engine=KSplashQML
Theme=org.local.hackermatrix
```

(предыдущее значение: `Theme=Parrot_Theme`; резервная копия: `~/.config/ksplashrc.bak`)

Проверка:

```bash
ksplashqml --test --window org.local.hackermatrix
```

## Итоговые файлы

`/home/unknown/hacker-sddm-theme/`
- `Main.qml` — тема SDDM (Canvas-валпапер + HUD-логин, скрытие виртуальной клавиатуры)
- `wallpaper.js` — порт графики валпапера на QML Canvas
- `wallpaper.html` — копия оригинального валпапера (для референса/preview)
- `metadata.desktop`, `theme.conf` — метаданные темы `hacker-matrix` (SDDM API 2.0, Qt6)
- `preview-login.html` — браузерный предпросмотр логин-экрана
- `preview.png` — скриншот реального рендера (sddm-greeter test-mode)
- `install.sh` — установка темы в `/usr/share/sddm/themes/hacker-matrix` и переключение на SDDM
- `README.md` — инструкция
- `splash-package/` — исходник Look-and-Feel сплеша
  - `metadata.json`
  - `contents/splash/Splash.qml`
  - `contents/splash/wallpaper.js`
  - `contents/splash/images/parrot-green.png`
  - `contents/splash/images/busywidget-green.svg`

Пользовательские установки:
- `~/.local/share/plasma/look-and-feel/org.local.hackermatrix/` — установленный сплеш-пакет
- `~/.config/ksplashrc` — `Theme=org.local.hackermatrix`

Системные (меняются только через `sudo`/install.sh, пользователем):
- `/usr/share/sddm/themes/hacker-matrix/` — установленная тема SDDM
- `/etc/sddm.conf` — `Current=hacker-matrix` (и есть `[Autologin] Session=plasma`)
- `/etc/systemd/system/display-manager.service` — symlink на `sddm.service` после install.sh

## Установка / обновление / откат

Установить/обновить логин-скрин:
```bash
bash /home/unknown/hacker-sddm-theme/install.sh
sudo reboot
```

Проверка greeter без перезагрузки (на X-дисплее):
```bash
sddm-greeter-qt6 --test-mode --theme /home/unknown/hacker-sddm-theme
```

Откат display manager на LightDM:
```bash
sudo ln -sfn /lib/systemd/system/lightdm.service /etc/systemd/system/display-manager.service
sudo reboot
```

Откат сплеша:
```bash
kwriteconfig6 --file ksplashrc --group KSplash --key Theme Parrot_Theme
# или: Theme=org.echo.desktop
```

## Оптимизация анимации и плюшки (2026-12-27)

Цель: снизить стоимость кадра Canvas-анимации (греетер на слабом CPU и в
software-render) и добавить дешёвые QML-анимации без JS на каждый кадр.

Что сделано в `wallpaper.js` (копия в сплеше синхронизирована):

- радиальный градиент убран из покадровой отрисовки (остался в статичном
  overlay) — раньше на кадр создавалось 2 градиента и делался полноэкранный
  заливной проход; попутно ушли концентрические кольца-артефакты на трейле;
- стили хвоста дождя предрассчитаны в таблицу из 16 `rgba(...)` (бакеты по
  позиции в хвосте) вместо конкатенации строк + `toFixed()` на каждый глиф;
  невидимый конец хвоста (бакет 15) пропускается без `fillText`;
- длина хвостов ограничена (`min(rows*0.55, 36)`), на экранах >3 МПкс
  (`>3000000` px) глифы крупнее (20px) — число колонок/`fillText` на 4K
  упало вдвое;
- HUD-панели `SYS/TELEMETRY` и `NET/TRACE` вынесены в `paintPanels()` —
  отдельный прозрачный Canvas; индекс лога меняется раз в ~0,8 с, поэтому
  слой перерисовывается ~1 раз/с вместо каждого кадра дождя.

Что сделано в `Main.qml` / `Splash.qml`:

- драйвер кадров — не `Timer(33)`, а зацикленная `PropertyAnimation`
  сценграфа (33 мс, троттлинг до ~30 fps в обработчике) с реальным `dt`
  (8..50 мс) вместо фикс. 33: темп дождя больше не плывёт при просадках FPS,
  а аниматор сам встаёт на паузу, когда окно скрыто. (`FrameAnimation`
  в версионном импорте `QtQuick 2.15` недоступен — проверено по логу greeter.)
- скан-импульс — `Rectangle` с вертикальным градиентом и анимацией `y`
  на сценграфе вместо `createLinearGradient`+`fillRect` каждый кадр;
- ре-инициализация состояния (`Wallpaper.init`) и перерисовка всех слоёв
  при ресайзе окна (дебаунс 150 мс) — раньше состояние строилось один раз
  под размер 1600×900;
- плюшки без JS на кадр: появление панели (fade+slide), мигающий курсор
  `> AUTH`, анимированные точки в `[ VERIFYING... ]`, тряска панели при
  неверном пароле переведена на `anchors.horizontalCenterOffset` (анимация
  `x` боролась с якорем `centerIn`), красная/белая вспышки рамки при
  fail/success, редкий CRT-блик overlay, параллакс дождя за мышью (только
  логин-экран), плавные `Behavior`-переходы цветов ховера/фокуса, кнопка
  `[show]/[hide]` у пароля, очистка пароля по Esc.

Замеры (node, мок-ctx, 1920×1080, 60 кадров): JS-время внутри `paint()`
65→27 мс, градиентов за кадр 2→0; 3840×2160: 136→36 мс, `fillText` за кадр
2616→1201. Проверка: `sddm-greeter-qt6 --test-mode` (offscreen и Xvfb xcb) —
без QML-ошибок; `[show]`, verifying-точки и появление панели проверены
скриншотами в test-mode. Тема переустановлена в
`/usr/share/sddm/themes/hacker-matrix`, сплеш — в
`~/.local/share/plasma/look-and-feel/org.local.hackermatrix/`.

Нюанс проверки: в Xvfb-захвате test-mode `Canvas.fillText` не растрируется
(глифов дождя и текста HUD-панелей нет и на старом `preview.png`) —
ограничение тестового окружения, финальная проверка дождя — после
перезагрузки на реальном экране.

## Примечания

- `sudo` в среде требует пароль; системные файлы не менялись агентом напрямую.
- Если после логина пропускается экран входа — закомментировать `[Autologin]` в `/etc/sddm.conf`.
- После успешного логина: SDDM закрывает greeter → KSplash (`org.local.hackermatrix`)
  → рабочий стол Plasma с тем же Matrix-валпапером (`animated-wallpaper.html`).
