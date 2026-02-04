# Быстрая настройка нативного Swift проекта

## Шаги для запуска

1. **Обновите Podfile**:
   ```bash
   cd ios
   # Замените содержимое Podfile на версию из Podfile.swift или используйте упрощенную версию ниже
   ```

2. **Установите зависимости**:
   ```bash
   pod install
   ```

3. **Откройте проект в Xcode**:
   ```bash
   open Runner.xcworkspace
   ```

4. **В Xcode**:
   - Убедитесь, что все Swift файлы добавлены в проект (проверьте папки Models, Services, ViewModels, Views)
   - Установите Deployment Target на iOS 15.0
   - Выберите схему "Runner" и симулятор
   - Нажмите ⌘R для запуска

## Упрощенный Podfile (без Flutter)

Создайте новый `Podfile` в папке `ios/`:

```ruby
platform :ios, '15.0'
use_frameworks!

target 'Runner' do
  pod 'Socket.IO-Client-Swift', '~> 16.0'
  pod 'FirebaseCore'
  pod 'FirebaseAuth'
  pod 'FirebaseMessaging'
  pod 'AgoraRtcEngine_iOS', '~> 4.0'
  pod 'Kingfisher', '~> 7.0'
end

post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
      config.build_settings['SWIFT_VERSION'] = '5.0'
    end
  end
end
```

## Важные замечания

1. **Socket.io**: Текущая реализация `SocketService.swift` использует заглушку. После установки `Socket.IO-Client-Swift` нужно обновить код (см. MIGRATION_TO_SWIFT.md)

2. **Firebase**: После установки pods, раскомментируйте в `AppDelegate.swift`:
   ```swift
   import FirebaseCore
   FirebaseApp.configure()
   ```

3. **Добавление файлов в Xcode**: Если файлы не видны в проекте:
   - Правый клик на папку Runner в навигаторе
   - Add Files to "Runner"...
   - Выберите папки Models, Services, ViewModels, Views
   - Убедитесь, что "Copy items if needed" НЕ отмечено
   - Выберите "Create groups"

## Проверка сборки

После настройки попробуйте собрать проект:
```bash
xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug -sdk iphonesimulator
```

Если есть ошибки компиляции, проверьте:
- Все файлы добавлены в проект
- Deployment Target = iOS 15.0
- Swift Version = 5.0
- Pods установлены (`pod install`)
