# Garnet Localization

Require `garnet-localization` to format dialogue or other text in a headless
Crystal program. The shard has no dependencies.

```crystal
require "garnet-localization"

messages = Garnet::Localization::Messages.new("en", {
  "en" => {"greeting" => "Welcome, {name}"},
  "fr" => {"greeting" => "Bienvenue, {name}"},
})
puts messages.format("fr-CA", "greeting", {"name" => "Ari"}) # Bienvenue, Ari
```

Lookup tries the requested locale and its parents, then the fallback locale
and its parents. Missing keys and missing named arguments raise `KeyError`.

## ICU MessageFormat, Number/Date Formatting, Pseudo-Locale & Catalog I/O

- **ICU MessageFormat:** Supports `{count, plural, =0 {none} one {# item} other {# items}}` (with CLDR plural rules across English/Germanic, French/Portuguese, Slavic, Polish, Arabic, and East Asian locales) and `{gender, select, ...}`.
- **Numbers & Dates:** `Garnet::Localization::Format.number` and `Format.date` format values with locale-appropriate grouping/decimal separators and short/medium/long date styles.
- **Pseudo-localization:** `Garnet::Localization.pseudo(text)` or passing locale `"pseudo"` / `pseudo: true` transforms text into accented, length-expanded `[!! ... !!]` strings while preserving `{placeholders}` and `<markup>` tags.
- **JSON & `.po` catalogs:** Load nested `locales/<tag>.json` or GNU gettext `.po` files via `Messages.from_directory`, `Messages.from_sources` (accepting `Garnet::Content::Source`), `CatalogIO.parse_json`, `CatalogIO.parse_po`, and `CatalogIO.to_po`.
