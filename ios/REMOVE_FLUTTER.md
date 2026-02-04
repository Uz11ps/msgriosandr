# Удаление зависимостей Flutter из Xcode проекта

## Проблема

Проект все еще настроен на Flutter и пытается найти `App.framework`, которого нет в нативной Swift версии.

## Решение в Xcode

### Шаг 1: Удалите Flutter Build Phases

1. Откройте проект в Xcode
2. Выберите проект "Runner" (синяя иконка)
3. Выберите Target "Runner"
4. Перейдите на вкладку "Build Phases"
5. Найдите и удалите следующие phases:
   - "Run Script" (9740EEB61CF901F6004384FC)
   - "Thin Binary" (3B06AD1E1E4923F5004D2608)
   - "Clean Extended Attributes" (F1A2B3C4D5E6F7A8B9C0D1E2F)
   - "Embed Frameworks" (9705A1C41CF9048500538489) - если он ссылается на Flutter

### Шаг 2: Удалите Flutter Frameworks

1. В "Build Phases" → "Frameworks"
2. Удалите ссылки на:
   - `App.framework`
   - `Flutter.framework`

### Шаг 3: Обновите Build Settings

1. Target "Runner" → Build Settings
2. Найдите "Framework Search Paths"
3. Удалите пути, содержащие:
   - `${FLUTTER_BUILD_DIR}`
   - `Flutter.framework`
   - `App.framework`

### Шаг 4: Обновите Info.plist

Убедитесь, что в Info.plist нет ссылок на Flutter переменные.

### Шаг 5: Добавьте Swift файлы

Если файлы не видны:
1. Правый клик на "Runner"
2. "Add Files to Runner..."
3. Выберите папки: Models, Services, ViewModels, Views
4. Снимите "Copy items if needed"
5. Выберите "Create groups"

## Альтернативное решение

Если это слишком сложно, можно создать новый чистый проект:

1. Создайте новый iOS проект в Xcode
2. Скопируйте все Swift файлы из текущего проекта
3. Скопируйте Podfile и выполните `pod install`
4. Настройте Info.plist

## Быстрое решение (временно)

Можно временно отключить проверку Flutter:

1. В Build Settings найдите "Other Linker Flags"
2. Удалите `-framework Flutter` и `-framework App` если есть

Но лучше полностью удалить Flutter зависимости как описано выше.
