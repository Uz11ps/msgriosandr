# Исправление ошибок компиляции

## Проблемы и решения

### 1. Firebase: double-quoted include errors

**Ошибка**: `double-quoted include "FIRAppCheckInterop.h" in framework header`

**Решение**: Обновлен Podfile с настройками:
- `CLANG_WARN_QUOTED_INCLUDE_IN_FRAMEWORK_HEADER = NO`
- `CLANG_ALLOW_NON_MODULAR_INCLUDES_IN_FRAMEWORK_MODULES = YES`
- Добавлены флаги компилятора для подавления ошибок

### 2. Kingfisher: Swift 6 syntax error

**Ошибка**: `Extraneous whitespace between attribute name and '('`

**Решение**: 
- Установлен `SWIFT_LANGUAGE_VERSION = 5.0`
- Добавлен `SWIFT_SUPPRESS_WARNINGS = YES`

### 3. Starscream: Deprecated API warnings

**Предупреждения**: `'SSLGetPeerDomainNameLength' was deprecated`

**Решение**: Добавлен `GCC_WARN_ABOUT_DEPRECATED_FUNCTIONS = NO`

## Что делать

1. **Переустановите pods** (уже выполнено):
```bash
cd ios
pod install
```

2. **В Xcode**:
   - Очистите build folder: ⌘⇧K
   - Попробуйте собрать проект: ⌘B

3. **Если ошибки остались**:
   - Закройте Xcode
   - Удалите папку `ios/build`
   - Выполните `pod install` заново
   - Откройте проект снова

## Альтернативное решение (если не помогло)

Если ошибки все еще есть, можно временно отключить Firebase:

1. В `Podfile` закомментируйте:
```ruby
# pod 'FirebaseCore'
# pod 'FirebaseAuth'
```

2. В `AppDelegate.swift` убедитесь, что Firebase не инициализируется

3. Выполните `pod install`

Это позволит запустить проект без Firebase, а Firebase можно добавить позже.
