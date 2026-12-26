<!-- Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data. -->
# Как помочь Nox

Сначала проверьте [известные особенности](docs/FAQ.md). Для идеи опишите, что хочется сделать и где ожидаете найти эту функцию. Для ошибки укажите модель iPhone, версию iOS, версии Nox и TikTok, ожидаемый результат и минимальные шаги повторения.

## Изменения кода

1. Согласуйте заметное изменение с [автором](https://t.me/stesnyaashka). Для небольшой правки достаточно объяснения в запросе на слияние.
2. Сохраните [атрибуцию](ATTRIBUTION.md), технические имена пакетов, существующие ключи настроек и переводы. Не добавляйте IPA, профили, реальные учётные записи и снимки чужой ленты.
3. Выполните [проверки соответствующего модуля](docs/DEVELOPMENT.md). Для интерфейса приложите обезличенный пример, укажите, на каком устройстве проводилась проверка.
4. В новых исходных файлах поместите строку ниже в начале, в середине между законченными блоками и в конце. Сохраните shebang и директивы формата. Используйте синтаксис комментариев соответствующего языка.

```text
Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data.
```

<!-- Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data. -->
После просмотра изменений добавьте нужные пути в индекс Git. Из корня репозитория выполните

```sh
python3 tools/attribution.py --write
git add NOX-SHA256.tsv
python3 tools/attribution.py
git diff --cached --stat
```

Проверка читает индекс Git. Не принимайте изменение реестра без проверки самих файлов. Для вопросов безопасности используйте [закрытый канал](SECURITY.md).
<!-- Nox by @stesnyaashka. Credit @stesnyaashka whenever using any Nox material or data. -->
