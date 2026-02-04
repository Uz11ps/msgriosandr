# Нативный iOS проект на Swift

Этот проект переписан с Flutter на нативный Swift для улучшения производительности и упрощения сборки.

## Структура проекта

```
ios/Runner/
├── Models/           # Модели данных
│   ├── UserModel.swift
│   ├── ChatModel.swift
│   └── MessageModel.swift
├── Services/         # Сервисы
│   ├── ApiService.swift
│   ├── SocketService.swift
│   └── EncryptionService.swift
├── ViewModels/       # ViewModels (MVVM)
│   ├── AuthViewModel.swift
│   └── ChatViewModel.swift
├── Views/            # SwiftUI экраны
│   ├── AuthView.swift
│   ├── HomeView.swift
│   ├── ChatView.swift
│   └── ProfileView.swift
└── AppDelegate.swift # Точка входа
```

## Установка зависимостей

1. Установите CocoaPods если еще не установлен:
```bash
sudo gem install cocoapods
```

2. Установите зависимости:
```bash
cd ios
pod install
```

3. Откройте проект в Xcode:
```bash
open Runner.xcworkspace
```

## Зависимости

- **Socket.IO-Client-Swift** - для real-time коммуникации
- **Firebase** (Core, Auth, Messaging) - для аутентификации и push-уведомлений
- **AgoraRtcEngine_iOS** - для видеозвонков
- **Kingfisher** - для загрузки изображений

## Настройка

1. Убедитесь, что `GoogleService-Info.plist` находится в папке Runner
2. Настройте Bundle Identifier в Xcode проекте
3. Для Socket.io нужно будет обновить `SocketService.swift` с использованием библиотеки Socket.IO-Client-Swift

## Сборка

Проект собирается стандартным способом через Xcode или командной строкой:
```bash
xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug
```

## Отличия от Flutter версии

1. Используется нативный SwiftUI вместо Flutter widgets
2. MVVM архитектура вместо BLoC
3. Combine для реактивного программирования
4. Нативные iOS компоненты для лучшей производительности
5. Упрощенная сборка без Flutter зависимостей
