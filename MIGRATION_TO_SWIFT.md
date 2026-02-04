# Инструкция по миграции iOS проекта с Flutter на Swift

## Обзор

Проект переписан с Flutter на нативный Swift для улучшения производительности и упрощения сборки. Все основные компоненты реализованы на SwiftUI с использованием MVVM архитектуры.

## Что было сделано

1. ✅ Созданы модели данных (User, Chat, Message)
2. ✅ Реализован API сервис для работы с бэкендом
3. ✅ Создан сервис шифрования сообщений
4. ✅ Реализован Socket.io клиент (заглушка, требует библиотеку)
5. ✅ Созданы ViewModels (AuthViewModel, ChatViewModel)
6. ✅ Реализованы SwiftUI экраны (Auth, Home, Chat, Profile)
7. ✅ Обновлен AppDelegate для работы без Flutter

## Структура проекта

```
ios/Runner/
├── Models/
│   ├── UserModel.swift
│   ├── ChatModel.swift
│   └── MessageModel.swift
├── Services/
│   ├── ApiService.swift
│   ├── SocketService.swift (требует Socket.IO-Client-Swift)
│   └── EncryptionService.swift
├── ViewModels/
│   ├── AuthViewModel.swift
│   └── ChatViewModel.swift
├── Views/
│   ├── AuthView.swift
│   ├── HomeView.swift
│   ├── ChatView.swift
│   └── ProfileView.swift
└── AppDelegate.swift
```

## Шаги для запуска

### 1. Резервное копирование

Сохраните текущий Podfile:
```bash
cd ios
cp Podfile Podfile.flutter.backup
```

### 2. Обновление Podfile

Замените содержимое `ios/Podfile` на версию из `ios/Podfile.swift` или используйте следующий:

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
  
  target 'RunnerTests' do
    inherit! :search_paths
  end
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

### 3. Установка зависимостей

```bash
cd ios
rm -rf Pods Podfile.lock
pod install
```

### 4. Обновление Xcode проекта

1. Откройте `ios/Runner.xcworkspace` в Xcode
2. Убедитесь, что все Swift файлы добавлены в проект:
   - Models/*.swift
   - Services/*.swift
   - ViewModels/*.swift
   - Views/*.swift
3. Проверьте, что `GoogleService-Info.plist` добавлен в проект
4. Установите Deployment Target на iOS 15.0

### 5. Настройка Firebase

После установки pods, раскомментируйте в `AppDelegate.swift`:
```swift
import FirebaseCore
FirebaseApp.configure()
```

### 6. Реализация Socket.io

Текущая реализация `SocketService.swift` использует заглушку. Для полноценной работы нужно:

1. Установить Socket.IO-Client-Swift (уже в Podfile)
2. Обновить `SocketService.swift` для использования библиотеки:

```swift
import SocketIO

class SocketService: ObservableObject {
    private var manager: SocketManager?
    private var socket: SocketIOClient?
    
    func connect(token: String) {
        guard let url = URL(string: baseUrl) else { return }
        
        manager = SocketManager(socketURL: url, config: [
            .log(true),
            .compress,
            .forceWebsockets(true),
            .auth(["token": token])
        ])
        
        socket = manager?.defaultSocket
        
        socket?.on(clientEvent: .connect) { [weak self] data, ack in
            self?.isConnected = true
        }
        
        socket?.on("new_message") { [weak self] data, ack in
            // Обработка сообщений
        }
        
        socket?.connect()
    }
}
```

### 7. Сборка проекта

```bash
cd ios
xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug -sdk iphonesimulator
```

Или через Xcode: Product → Build (⌘B)

## Отличия от Flutter версии

1. **Архитектура**: MVVM вместо BLoC
2. **UI**: SwiftUI вместо Flutter widgets
3. **Реактивность**: Combine вместо Streams
4. **Зависимости**: CocoaPods вместо Flutter packages
5. **Сборка**: Нативная Xcode сборка без Flutter toolchain

## Что еще нужно сделать

- [ ] Полная реализация Socket.io через Socket.IO-Client-Swift
- [ ] Интеграция Agora RTC для видеозвонков
- [ ] Реализация экрана видеозвонка
- [ ] Push-уведомления через Firebase Messaging
- [ ] Загрузка и отображение изображений (используя Kingfisher)
- [ ] Запись и отправка аудио сообщений
- [ ] Групповые чаты с управлением участниками

## Проблемы и решения

### Ошибка компиляции: "Cannot find type in scope"
- Убедитесь, что все файлы добавлены в Xcode проект
- Проверьте, что Deployment Target установлен на iOS 15.0

### Ошибка: "No such module 'SocketIO'"
- Выполните `pod install` в папке ios
- Очистите build folder в Xcode (⌘⇧K)

### Firebase не инициализируется
- Убедитесь, что `GoogleService-Info.plist` добавлен в проект
- Проверьте, что Firebase pods установлены

## Преимущества нативной версии

1. **Быстрая сборка** - нет необходимости в Flutter toolchain
2. **Лучшая производительность** - нативные компоненты iOS
3. **Проще отладка** - стандартные инструменты Xcode
4. **Меньше зависимостей** - только необходимые библиотеки
5. **Нативный UX** - использование стандартных iOS паттернов
