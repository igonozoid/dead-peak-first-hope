#!/usr/bin/env bash
# Gera e publica uma versão do DEAD PEAK: First Hope a partir desta máquina,
# sem usar o GitHub Actions (ver docs/DECISOES.md, ADR-002).
#
# Uso: tools/publicar.sh [versão]      (ex.: tools/publicar.sh 0.2.0)
#   Sem versão, usa a de app/export_presets.cfg (version/name).
#
# O que faz:
#   1. Roda a suíte headless e para se não terminar em RESULT: ALL PASS.
#   2. Exporta Linux, Windows, macOS e Android para build/ e empacota em build/dist/.
#   3. Cria a tag v<versão> e um Release de pré-lançamento no GitHub com os pacotes.
#   4. Se ITCH_GAME estiver definido (ex.: igonoz/dead-peak), envia ao itch.io
#      com o butler já logado nesta máquina.
#
# Variáveis opcionais (também lidas de um .env na raiz, que não é versionado):
#   GODOT=godot           binário do Godot 4.7
#   ITCH_GAME=usuario/jogo  página do itch.io; vazio pula o envio
#   SEM_RELEASE=1         só gera os pacotes, sem tag nem Release
# APK assinado: coloque as variáveis GODOT_ANDROID_KEYSTORE_RELEASE_PATH, _USER
# e _PASSWORD em ~/.android-keys/deadpeak-release.env (fora do repositório).
# Sem esse arquivo, sai um APK de depuração.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f .env ] && source .env
GODOT="${GODOT:-godot}"
ITCH_GAME="${ITCH_GAME:-}"
VERSAO="${1:-$(grep -oP 'version/name="\K[^"]+' app/export_presets.cfg | head -1)}"
TAG="v$VERSAO"
B="$PWD/build"

echo "== DEAD PEAK $VERSAO"

if [ -z "${SEM_RELEASE:-}" ]; then
  if [ -n "$(git status --porcelain)" ]; then
    echo "Há mudanças não commitadas. Faça o commit antes de publicar." >&2; exit 1
  fi
  if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
    echo "A tag $TAG já existe. Mude a versão em app/export_presets.cfg ou passe outra." >&2; exit 1
  fi
fi

echo "== Testes"
"$GODOT" --headless --path app --import >/dev/null 2>&1 || true
"$GODOT" --headless --path app -s tests/test_runner.gd 2>&1 | tee "$B.test.log" | tail -3
grep -q "RESULT: ALL PASS" "$B.test.log" && rm -f "$B.test.log"

echo "== Exportando"
rm -rf "$B"
mkdir -p "$B/linux" "$B/windows" "$B/macos" "$B/android" "$B/dist"
"$GODOT" --headless --path app --export-release "Linux" "$B/linux/deadpeak.x86_64"
"$GODOT" --headless --path app --export-release "Windows Desktop" "$B/windows/deadpeak.exe"
"$GODOT" --headless --path app --export-release "macOS" "$B/macos/deadpeak-macos.zip"
CHAVE="$HOME/.android-keys/deadpeak-release.env"
if [ -f "$CHAVE" ]; then
  set -a; source "$CHAVE"; set +a
  "$GODOT" --headless --path app --export-release "Android" "$B/android/deadpeak.apk"
  APK="deadpeak-$VERSAO-android.apk"
else
  echo "Sem chave de release: gerando APK de depuração."
  "$GODOT" --headless --path app --export-debug "Android" "$B/android/deadpeak.apk"
  APK="deadpeak-$VERSAO-android-debug.apk"
fi
rm -f "$B"/android/*.idsig

tar -czf "$B/dist/deadpeak-$VERSAO-linux-x86_64.tar.gz" -C "$B/linux" .
(cd "$B/windows" && zip -qr "$B/dist/deadpeak-$VERSAO-windows-x86_64.zip" .)
cp "$B/macos/deadpeak-macos.zip" "$B/dist/deadpeak-$VERSAO-macos-universal.zip"
cp "$B/android/deadpeak.apk" "$B/dist/$APK"
ls -lh "$B/dist"

if [ -z "${SEM_RELEASE:-}" ]; then
  echo "== Release $TAG no GitHub"
  git tag -a "$TAG" -m "DEAD PEAK: First Hope $VERSAO"
  git push origin "$TAG"
  gh release create "$TAG" "$B"/dist/* --prerelease \
    --title "DEAD PEAK: First Hope $VERSAO (protótipo)" \
    --notes "Versão de protótipo, gerada localmente com tools/publicar.sh. O jogo ainda está em desenvolvimento: espere bugs e conteúdo incompleto."
fi

if [ -n "$ITCH_GAME" ]; then
  echo "== itch.io ($ITCH_GAME)"
  mkdir -p "$B/itch_macos"
  unzip -q "$B/macos/deadpeak-macos.zip" -d "$B/itch_macos"
  butler push "$B/linux" "$ITCH_GAME:linux" --userversion "$VERSAO"
  butler push "$B/windows" "$ITCH_GAME:windows" --userversion "$VERSAO"
  butler push "$B/itch_macos" "$ITCH_GAME:osx" --userversion "$VERSAO"
  butler push "$B/dist/$APK" "$ITCH_GAME:android" --userversion "$VERSAO"
  butler status "$ITCH_GAME"
fi

echo "== Pronto: $VERSAO"
