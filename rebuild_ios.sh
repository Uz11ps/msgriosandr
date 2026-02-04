#!/bin/bash
set -e

echo "🧹 Очистка проекта..."
flutter clean

echo "🧼 Очистка extended attributes из Agora frameworks..."
xattr -cr ios/Pods/AgoraInfra_iOS 2>/dev/null || true
xattr -cr ios/Pods/AgoraIrisRTC_iOS 2>/dev/null || true
xattr -cr ios/Pods/AgoraRtcEngine_iOS 2>/dev/null || true

echo "📦 Получение зависимостей Flutter..."
flutter pub get

echo "🍎 Установка CocoaPods зависимостей..."
cd ios
pod install --repo-update
cd ..

echo "🧼 Повторная очистка extended attributes после pod install..."
xattr -cr ios/Pods/AgoraInfra_iOS 2>/dev/null || true
xattr -cr ios/Pods/AgoraIrisRTC_iOS 2>/dev/null || true
xattr -cr ios/Pods/AgoraRtcEngine_iOS 2>/dev/null || true

echo "✅ Проект готов к сборке!"
echo "Теперь можно собрать проект через Xcode или командой: flutter build ios"
