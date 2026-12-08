#!/usr/bin/env bash
# 乐玩游戏盒 —— 无 Gradle 的手工 APK 打包脚本
# 依赖：JDK 17、Android SDK（platforms;android-33、build-tools;33.0.2）
#
# 用法：
#   export ANDROID_SDK=/path/to/android-sdk
#   export KEYSTORE=/path/to/release.jks KS_PASS=xxx KEY_PASS=xxx KEY_ALIAS=xxx
#   bash android/build.sh
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"

SDK="${ANDROID_SDK:?请设置 ANDROID_SDK}"
BT="$SDK/build-tools/33.0.2"
AJ="$SDK/platforms/android-33/android.jar"
KEYSTORE="${KEYSTORE:?请设置 KEYSTORE}"
KS_PASS="${KS_PASS:?请设置 KS_PASS}"
KEY_PASS="${KEY_PASS:?请设置 KEY_PASS}"
KEY_ALIAS="${KEY_ALIAS:?请设置 KEY_ALIAS}"

OUT="$ROOT/dist"
mkdir -p "$OUT/assets"
WORK="$OUT/build"
rm -rf "$WORK"; mkdir -p "$WORK/classes" "$WORK/dex"

# 1. 把网页源码放进 assets，APK 内部入口名固定为 game.html
cp "$ROOT/index.html" "$OUT/assets/game.html"

# 2. 编译并链接资源
"$BT/aapt2" compile --dir "$HERE/res" -o "$WORK/res.zip"
"$BT/aapt2" link -o "$WORK/base.apk" -I "$AJ" \
  --manifest "$HERE/AndroidManifest.xml" \
  -A "$OUT/assets" \
  --min-sdk-version 21 --target-sdk-version 33 \
  --version-code "${VERSION_CODE:-2}" --version-name "${VERSION_NAME:-2.1.0}" \
  "$WORK/res.zip"

# 3. 编译 Java 并转 dex
javac -source 1.8 -target 1.8 -Xlint:-options -bootclasspath "$AJ" \
  -d "$WORK/classes" "$HERE/java/com/doubao/box2/MainActivity.java"
"$BT/d8" --release --min-api 21 --lib "$AJ" --output "$WORK/dex" \
  "$WORK"/classes/com/doubao/box2/*.class

# 4. 合包、对齐、签名
VERSION_NAME="${VERSION_NAME:-2.1.0}"
cp "$WORK/base.apk" "$WORK/unsigned.apk"
( cd "$WORK/dex" && zip -q ../unsigned.apk classes.dex )
"$BT/zipalign" -f 4 "$WORK/unsigned.apk" "$WORK/aligned.apk"
"$BT/apksigner" sign --ks "$KEYSTORE" \
  --ks-pass "pass:$KS_PASS" --key-pass "pass:$KEY_PASS" --ks-key-alias "$KEY_ALIAS" \
  --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true \
  --out "$WORK/gamebox.apk" "$WORK/aligned.apk"
"$BT/apksigner" verify "$WORK/gamebox.apk"

cp "$WORK/gamebox.apk" "$OUT/gamebox-${VERSION_NAME}.apk"
echo "OK -> $OUT/gamebox-${VERSION_NAME}.apk"
