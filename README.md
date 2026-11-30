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
