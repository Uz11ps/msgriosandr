# Исправление ошибок компиляции

## Проблема с Firebase

Если видите ошибку:
```
error: double-quoted include "FIRAuthInterop.h" in framework header
```

### Решение 1: Обновить настройки проекта

1. В Xcode выберите проект "Runner"
2. Target "Runner" → Build Settings
3. Найдите "Allow Non-modular Includes in Framework Modules"
4. Установите значение `YES` для Debug и Release

### Решение 2: Временно отключить Firebase

Если нужно быстро запустить проект без Firebase:

1. Откройте `AppDelegate.swift`
2. Закомментируйте инициализацию Firebase (она уже закомментирована)
3. Убедитесь, что нет импортов Firebase

### Решение 3: Обновить Podfile

Попробуйте более новую версию Firebase:

```ruby
pod 'FirebaseCore', '~> 11.0'
pod 'FirebaseAuth', '~> 11.0'
```

Затем:
```bash
pod update FirebaseCore FirebaseAuth
```

## Добавление файлов в проект

Если файлы не видны в навигаторе:

1. Правый клик на "Runner" в навигаторе
2. "Add Files to Runner..."
3. Выберите папки: Models, Services, ViewModels, Views
4. **ВАЖНО**: Снимите "Copy items if needed"
5. Выберите "Create groups"
6. Нажмите "Add"

## Настройка Deployment Target

1. Проект "Runner" → Target "Runner" → General
2. Deployment Info → iOS 15.0

## Очистка и пересборка

Если проект не собирается:

1. В Xcode: Product → Clean Build Folder (⌘⇧K)
2. Закройте Xcode
3. В терминале:
```bash
cd ios
rm -rf build
pod deintegrate
pod install
```
4. Откройте проект снова
