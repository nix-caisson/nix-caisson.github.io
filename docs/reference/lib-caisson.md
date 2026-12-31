# `lib.caisson`

`lib.caisson` holds the functions that a project builds its library
with and evaluates its configurations with. A project's `flake.nix` or
`default.nix` calls them, and so do its modules and overlays, through
the composed library.

- **Source:** caisson-core and caisson. `lib.caisson` mirrors each
  name of caisson-core's namespace, and caisson adds the names beside
  them, as [The caisson namespace](lib.md#the-caisson-namespace)
  describes. Each entry below names the file it is defined in.

This page shows the functions under `lib.caisson`, and the functions
of the sets under it: `pins`, `roots`, `eval-weight`, `lists`,
`attrsets`, `strings`, and `functions`. nixdoc generates their
sections from the doc comments in caisson and caisson-core. The
registries, the manifests, the modules, and the option types under
`lib.caisson` are documented on the [Library](lib.md) page. The
functions of `lib.caisson.integrations` are on
[`lib.caisson.integrations`](lib-caisson-integrations.md). The
functions of each integration are in its section of
[Integration namespaces](lib.md#integration-namespaces).

Five functions of `lib.caisson` are documented on the Library page:
<a id="lib.caisson.mkLib"></a>[`mkLib`](lib.md#mklib),
<a id="lib.caisson.conventions"></a>[`conventions`](lib.md#conventions),
<a id="lib.caisson.callFlake"></a><a id="lib.caisson.callConsumerFlake"></a>[`callFlake` and
`callConsumerFlake`](lib.md#callflake-callconsumerflake), and
<a id="lib.caisson.realizeInputs"></a>[`realizeInputs`](lib.md#realizeinputs).

{{#include generated/lib-caisson.md}}
