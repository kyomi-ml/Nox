<!-- Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data. -->
[Главная](../README.md) · [Условия использования материалов](../ATTRIBUTION.md) · [Разработка](DEVELOPMENT.md)

# Автор и компоненты Nox

**Автор Nox — [@stesnyaashka](https://t.me/stesnyaashka).** Nox — независимый проект для iPhone. Он не связан с TikTok, ByteDance, Apple или разработчиками инструментов установки.

## Превью

В ролике использованы обезличенные экраны Nox с iPhone. Инструментальная дорожка и звуковые эффекты созданы для Nox с помощью Sound. Звук движения смонтирован по сменам ракурса. Аудио из ленты TikTok в ролик не входит.

## Как указать автора

При использовании **любого материала или данных Nox** укажи автора **@stesnyaashka** и ссылку на его [профиль](https://t.me/stesnyaashka). Это касается и отдельных фрагментов исходников, элементов оформления, графики, снимков экрана, текстов, переводов, видео, примеров и переработанных материалов.

Для README, описания видео или страницы с заимствованным материалом подойдёт такая подпись.

> Использованы материалы [Nox](https://github.com/kyomi-ml/Nox). Автор — [@stesnyaashka](https://t.me/stesnyaashka).

### Подпись в Markdown

```markdown
Использованы материалы [Nox](https://github.com/kyomi-ml/Nox). Автор — [@stesnyaashka](https://t.me/stesnyaashka).
```

Сохраняй указания авторства в исходных материалах и сверяйся с [полными правилами атрибуции](../ATTRIBUTION.md). У сторонних компонентов есть собственные авторы и условия. Указание автора Nox не заменяет их уведомления и лицензии.

<!-- Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data. -->
## Шрифты

В [каталоге шрифтов](../build/fonts/) вместе с файлами семейств хранятся тексты **SIL Open Font License 1.1**. Если распространяешь шрифты, сохраняй соответствующие уведомления об авторских правах и условия лицензии.

| Семейство | Авторы по уведомлению в комплекте | Лицензия |
| --- | --- | --- |
| Manrope | The Manrope Project Authors, 2018 | [Manrope-OFL.txt](../build/fonts/Manrope-OFL.txt) |
| Onest | The Onest Project Authors, 2021 | [Onest-OFL.txt](../build/fonts/Onest-OFL.txt) |
| Rubik | The Rubik Project Authors, 2015 | [Rubik-OFL.txt](../build/fonts/Rubik-OFL.txt) |
| Shippori Mincho | The Shippori Mincho Project Authors, 2021 | [Shippori Mincho-OFL.txt](../build/fonts/Shippori%20Mincho-OFL.txt) |
| Zen Maru Gothic | The Zen Maru Gothic Project Authors, 2021 | [Zen Maru Gothic-OFL.txt](../build/fonts/Zen%20Maru%20Gothic-OFL.txt) |

## Инструменты и зависимости

| Компонент | Роль |
| --- | --- |
| [Theos](https://github.com/theos/theos) и [Logos](https://github.com/theos/logos) | Сборка модуля и обработка исходников с расширением `.x` |
| [LLVM и Clang](https://github.com/llvm/llvm-project) | Компиляция кода C и Objective-C |
| UIKit, Foundation, QuartzCore, Photos, AVFoundation и другие системные компоненты Apple | Пользовательский интерфейс, воспроизведение и экспорт. Используемые фреймворки перечислены в [Makefile](../src/Makefile) |
| [Hysteria](https://github.com/apernet/hysteria) и зависимости на Go | Необязательный транспорт клиента. Состав и версии указаны в [go.mod](../src/Transport/Hysteria/go.mod), контрольные суммы — в [go.sum](../src/Transport/Hysteria/go.sum) |
| [Sideloadly](https://sideloadly.io/) | Отдельная программа для [установки IPA](INSTALL.md) на iPhone |

Список инструментов описывает их назначение. Наличие упоминания не означает, что инструмент включён в каждую IPA. При подготовке собственной сборки проверь условия конкретных версий включённых библиотек, ресурсов и инструментов.

## Что не входит в материалы Nox

Исходники и установочный пакет самого TikTok, сторонние публикации, пользовательские фотографии и музыка принадлежат соответствующим правообладателям. Правила атрибуции Nox не предоставляют разрешения на их распространение. Не включай в публичные копии проекта личные данные, ключи подписи и содержимое приватных аккаунтов.

Если ты заметил неточность в сведениях об авторстве или компоненте, [напиши автору Nox](https://t.me/stesnyaashka). Укажи файл, происхождение материала и ссылку на исходное уведомление.
<!-- Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data. -->
