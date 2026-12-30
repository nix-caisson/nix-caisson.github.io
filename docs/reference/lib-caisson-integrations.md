# `lib.caisson.integrations`

`lib.caisson.integrations` holds the functions that every
integration is written from. A project that writes an integration
uses them, as
[Writing an integration](../guides/writing-an-integration.md)
describes.

- **Source:** `lib-overlays/integrations/` in caisson. `default.nix`
  holds the overlay and the list of exported names, and the functions
  are in the files beside it, by subject.

Each integration overlay imports this overlay by key, so
composing any integration composes this overlay as well, and the
integration reads these functions through `final`.

This page shows the functions that build an evaluator call and
resolve an ecosystem source. nixdoc generates their sections from the
doc comments in caisson. The other functions of the namespace are in
[`integrations`](lib.md#integrations) on the Library page.

{{#include generated/lib-caisson-integrations.md}}
