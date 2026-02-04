#!/bin/bash

# Скрипт для запуска Swift проекта

cd "$(dirname "$0")"

echo "🚀 Запуск Swift проекта..."

# Проверяем наличие Podfile.lock
if [ ! -f "Podfile.lock" ]; then
    echo "📦 Установка зависимостей..."
    pod install
fi

# Открываем проект в Xcode
echo "📱 Открытие проекта в Xcode..."
open Runner.xcworkspace

echo "✅ Готово! Проект открыт в Xcode."
echo "💡 Для запуска нажмите ⌘R в Xcode"
