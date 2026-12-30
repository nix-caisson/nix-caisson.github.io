# `lib.caisson.integrations`

`lib.caisson.integrations` holds the functions that every
integration is written from. A project that writes an integration
uses them, as
[Writing an integration](../guides/writing-an-integration.md)
describes.

- **Source:** `lib-overlays/integrations/` in caisson. `default.nix`
  holds the overlay and the list of exported names. The functions are
  in the files beside it, grouped by subject.

Each integration overlay imports this overlay by key. Composing any
integration therefore composes this overlay as well. The integration
reads these functions through `final`.

This page shows the functions that build an evaluator call and
resolve an ecosystem source. nixdoc generates their sections from the
doc comments in caisson. The other `lib.caisson.integrations`
functions are documented in [`integrations`](lib.md#integrations) on
the Library page.

{{#include generated/lib-caisson-integrations.md}}
