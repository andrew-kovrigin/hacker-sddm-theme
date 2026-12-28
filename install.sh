#!/usr/bin/env bash
# Установка темы Hacker Matrix (SDDM + KSplash) и переключение на SDDM.
# Запуск: bash /home/unknown/hacker-sddm-theme/install.sh
# Без sudo (только локальный сплеш Plasma): bash install.sh --splash-only
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEME_DIR="/usr/share/sddm/themes/hacker-matrix"
SPLASH_SRC="$SRC/splash-package"
SPLASH_DST="$HOME/.local/share/plasma/look-and-feel/org.local.hackermatrix"

sync_splash() {
  echo "Обновляем KSplash ($SPLASH_DST)"
  mkdir -p "$SPLASH_DST/contents/splash/code" "$SPLASH_DST/contents/splash/images" "$SPLASH_DST/contents/previews"
  cp "$SPLASH_SRC/metadata.json" "$SPLASH_DST/"
  cp "$SPLASH_SRC/contents/splash/Splash.qml" "$SPLASH_SRC/contents/splash/wallpaper.js" "$SPLASH_DST/contents/splash/"
  cp "$SPLASH_SRC/contents/splash/code/procs.sh" "$SPLASH_SRC/contents/splash/code/sysinfo.sh" "$SPLASH_DST/contents/splash/code/"
  cp "$SPLASH_SRC/contents/splash/images/"* "$SPLASH_DST/contents/splash/images/"
  if ls "$SPLASH_SRC/contents/previews/"* >/dev/null 2>&1; then
    cp "$SPLASH_SRC/contents/previews/"* "$SPLASH_DST/contents/previews/"
  fi
  chmod 755 "$SPLASH_DST/contents/splash/code"
  chmod 644 "$SPLASH_DST/contents/splash/code/"*.sh "$SPLASH_DST/contents/splash/"*.qml "$SPLASH_DST/contents/splash/"*.js

  if command -v kwriteconfig6 >/dev/null 2>&1; then
    kwriteconfig6 --file ksplashrc --group KSplash --key Engine KSplashQML || true
    kwriteconfig6 --file ksplashrc --group KSplash --key Theme org.local.hackermatrix || true
  fi
}

if [ "${1:-}" = "--splash-only" ]; then
  sync_splash
  echo "Готово (только сплеш)."
  exit 0
fi

echo "[1/4] Копируем тему в $THEME_DIR"
sudo mkdir -p "$THEME_DIR/code"
sudo cp "$SRC/Main.qml" "$SRC/wallpaper.js" "$SRC/metadata.desktop" \
        "$SRC/theme.conf" "$SRC/preview.png" "$SRC/wallpaper.html" "$THEME_DIR/"
sudo cp "$SRC/code/procs.sh" "$SRC/code/sysinfo.sh" "$THEME_DIR/code/"
sudo chmod 755 "$THEME_DIR" "$THEME_DIR/code"
sudo chmod 644 "$THEME_DIR/Main.qml" "$THEME_DIR/wallpaper.js" "$THEME_DIR/wallpaper.html" \
              "$THEME_DIR/metadata.desktop" "$THEME_DIR/theme.conf" "$THEME_DIR/preview.png" \
              "$THEME_DIR/code/procs.sh" "$THEME_DIR/code/sysinfo.sh"

echo "[2/4] Обновляем локальный сплеш Plasma"
sync_splash

echo "[3/4] Выбираем тему в /etc/sddm.conf"
if grep -q '^Current=' /etc/sddm.conf 2>/dev/null; then
  sudo sed -i 's/^Current=.*/Current=hacker-matrix/' /etc/sddm.conf
elif grep -q '^\[Theme\]' /etc/sddm.conf 2>/dev/null; then
  sudo sed -i '/^\[Theme\]/a Current=hacker-matrix' /etc/sddm.conf
else
  printf '\n[Theme]\nCurrent=hacker-matrix\n' | sudo tee -a /etc/sddm.conf >/dev/null
fi

echo "[4/4] Переключаем display manager на SDDM"
sudo ln -sfn /lib/systemd/system/sddm.service /etc/systemd/system/display-manager.service
sudo systemctl daemon-reload

echo "Готово. Новый экран входа появится после выхода из сеанса или перезагрузки (sudo reboot)."
echo "Откат: sudo ln -sfn /lib/systemd/system/lightdm.service /etc/systemd/system/display-manager.service && sudo reboot"
