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

nixdoc generates the sections of this page from the doc comments in
caisson. [`integrations`](lib.md#integrations) on the Library page
introduces the namespace.

{{#include generated/lib-caisson-integrations.md}}
