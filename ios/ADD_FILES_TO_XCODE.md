# Добавление Swift файлов в Xcode проект

## Проблема

Ошибка: `Cannot find 'AuthViewModel' in scope`

Это происходит потому, что Swift файлы не добавлены в Xcode проект.

## Решение: Добавьте файлы в Xcode

### Способ 1: Через Xcode (рекомендуется)

1. **Откройте проект в Xcode** (Runner.xcworkspace)

2. **В навигаторе слева найдите папку "Runner"**

3. **Правый клик на папку "Runner"** → **"Add Files to Runner..."**

4. **В диалоговом окне:**
   - Перейдите в папку `ios/Runner/`
   - Выберите следующие папки (удерживайте ⌘ для множественного выбора):
     - `Models`
     - `Services`
     - `ViewModels`
     - `Views`
   - **ВАЖНО**: Снимите галочку "Copy items if needed" (если отмечена)
   - Выберите "Create groups" (не "Create folder references")
   - Убедитесь, что Target "Runner" отмечен
   - Нажмите "Add"

5. **Проверьте, что файлы появились в навигаторе:**
   - Models/
     - UserModel.swift
     - ChatModel.swift
     - MessageModel.swift
   - Services/
     - ApiService.swift
     - EncryptionService.swift
     - SocketService.swift
   - ViewModels/
     - AuthViewModel.swift
     - ChatViewModel.swift
   - Views/
     - AuthView.swift
     - HomeView.swift
     - ChatView.swift
     - ProfileView.swift

6. **Попробуйте собрать проект:** ⌘B

### Способ 2: Проверка через Build Phases

Если файлы не компилируются:

1. Target "Runner" → Build Phases → Compile Sources
2. Убедитесь, что все Swift файлы присутствуют в списке
3. Если каких-то файлов нет, добавьте их кнопкой "+"

### Способ 3: Перетаскивание

1. Откройте Finder и перейдите в `ios/Runner/`
2. В Xcode откройте навигатор проекта
3. Перетащите папки `Models`, `Services`, `ViewModels`, `Views` в папку "Runner" в навигаторе
4. В диалоге убедитесь, что:
   - "Copy items if needed" НЕ отмечено
   - "Create groups" выбрано
   - Target "Runner" отмечен

## Проверка

После добавления файлов:

1. Очистите build: ⌘⇧K
2. Соберите проект: ⌘B
3. Ошибка `Cannot find 'AuthViewModel' in scope` должна исчезнуть

## Если ошибка осталась

1. Убедитесь, что файлы действительно в папке `ios/Runner/`
2. Проверьте, что Target "Runner" отмечен для всех файлов
3. Попробуйте закрыть и открыть Xcode заново
4. Удалите папку `ios/build` и попробуйте снова
