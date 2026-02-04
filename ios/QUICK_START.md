# Быстрый запуск Swift проекта

## Текущий статус

✅ Все Swift файлы созданы и готовы к использованию
⏳ Установка зависимостей (CocoaPods) в процессе...

## Шаги для запуска

### 1. Дождитесь завершения установки pods

Установка зависимостей может занять несколько минут. Проверьте статус:
```bash
cd ios
ls -la Podfile.lock
```

Если файл `Podfile.lock` появился, значит установка завершена.

### 2. Откройте проект в Xcode

```bash
cd ios
open Runner.xcworkspace
```

**ВАЖНО**: Открывайте именно `.xcworkspace`, а не `.xcodeproj`!

### 3. В Xcode

1. **Выберите схему**: Вверху слева выберите "Runner" и симулятор (например, iPhone 15)
2. **Проверьте Deployment Target**: 
   - Выберите проект "Runner" в навигаторе
   - Target "Runner" → General → Deployment Info → iOS 15.0
3. **Добавьте файлы в проект** (если они не видны):
   - Правый клик на папку "Runner"
   - "Add Files to Runner..."
   - Выберите папки: Models, Services, ViewModels, Views
   - Убедитесь, что "Copy items if needed" НЕ отмечено
   - Выберите "Create groups"
   - Нажмите "Add"

### 4. Включите Firebase (после установки pods)

Откройте `AppDelegate.swift` и раскомментируйте:
```swift
import FirebaseCore
FirebaseApp.configure()
```

### 5. Запустите проект

Нажмите ⌘R или кнопку "Run" в Xcode

## Альтернативный способ (через скрипт)

```bash
cd ios
./run_swift.sh
```

## Возможные проблемы

### Ошибка: "No such module 'SocketIO'"
- Убедитесь, что pods установлены: `pod install`
- Очистите build folder: ⌘⇧K в Xcode

### Ошибка: "Cannot find type 'AuthViewModel'"
- Убедитесь, что все файлы добавлены в Xcode проект
- Проверьте, что файлы находятся в правильных папках

### Ошибка компиляции Swift
- Убедитесь, что Deployment Target = iOS 15.0
- Проверьте Swift Version = 5.0

### Проект не собирается
- Закройте Xcode
- Удалите папку `ios/build`
- Выполните `pod install` заново
- Откройте проект снова

## Структура проекта

```
ios/Runner/
├── Models/          ✅ Готово
├── Services/        ✅ Готово  
├── ViewModels/      ✅ Готово
├── Views/           ✅ Готово
└── AppDelegate.swift ✅ Готово
```

## Что дальше?

После успешного запуска:
1. Реализуйте Socket.io через Socket.IO-Client-Swift (см. MIGRATION_TO_SWIFT.md)
2. Добавьте Agora RTC для видеозвонков
3. Настройте push-уведомления через Firebase Messaging
