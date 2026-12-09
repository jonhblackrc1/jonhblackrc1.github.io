#!/usr/bin/env bash
# Prueba de humo del APK en un emulador Android (la usa GitHub Actions).
# Instala el APK de prueba (con --autodemo), lo abre, deja que recorra
# inicio -> menú -> combate contra la CPU, y revisa el log de Godot.
# Uso: tools/android_smoke_test.sh ruta.apk carpeta_salida
set -u
APK="$1"
OUT="$2"
PKG="com.blackstudio.crissvsjose"
mkdir -p "$OUT"

adb wait-for-device
adb shell settings put global window_animation_scale 0 || true
adb install -r "$APK" || { echo "SMOKE: FALLO al instalar"; exit 1; }
adb logcat -c || true
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1

shot() {
  adb exec-out screencap -p > "$OUT/$1.png" || true
}

sleep 8;  shot 01_inicio
sleep 6;  shot 02_menu_o_arena
sleep 10; shot 03_arena
sleep 15; shot 04_arena
sleep 40; shot 05_final

adb logcat -d > "$OUT/logcat_full.txt" || true
grep -iE "godot|AUTODEMO|FATAL|AndroidRuntime" "$OUT/logcat_full.txt" > "$OUT/logcat_godot.txt" || true

echo "----- Líneas AUTODEMO -----"
grep "AUTODEMO" "$OUT/logcat_full.txt" || true
echo "----- Errores -----"
grep -E "SCRIPT ERROR|FATAL EXCEPTION|USER ERROR" "$OUT/logcat_full.txt" | head -40 || true

ALIVE=$(adb shell pidof "$PKG" | tr -d '\r')
echo "PID del juego: '${ALIVE}'"

FAIL=0
grep -q "AUTODEMO: arena iniciada" "$OUT/logcat_full.txt" || { echo "No llegó a la arena"; FAIL=1; }
grep -q "FATAL EXCEPTION" "$OUT/logcat_full.txt" && { echo "La app se cerró por un error"; FAIL=1; }
grep -q "SCRIPT ERROR" "$OUT/logcat_full.txt" && { echo "Hay errores de script"; FAIL=1; }
[ -n "$ALIVE" ] || { echo "La app no sigue en ejecución"; FAIL=1; }

if [ $FAIL -eq 0 ]; then echo "SMOKE: OK"; else echo "SMOKE: FALLO"; fi
exit $FAIL
