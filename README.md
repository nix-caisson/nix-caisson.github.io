# nix-caisson.github.io

The website for [caisson](https://github.com/nix-caisson/caisson) and
the other nix-caisson projects, published at <https://nix-caisson.org/>.

| Path | Content |
|---|---|
| `site/` | The landing page (static HTML and CSS) and the files the built book is served next to |
| `docs/` | The mdBook source for the documentation, served at `/docs/` |
| `theme/` | The mdBook theme overrides |
| `assets/brand/` | Brand sources: emblem, wordmark, favicon, and social card, with the palette and usage rules; published at `/assets/brand/` |

`examples/` holds the projects the guides include, as directories a
reader can copy. `tests/examples/check.sh` evaluates them against
caisson's main branch and the pins in `tests/examples/flake.lock`,
and reads them with topside. It compares the output of the topside
commands that the docs show with the files under
`tests/examples/topside/`, which the docs include. With
`TOPSIDE_SAMPLES=update`, it writes those files from the output.
`.github/workflows/examples.yml` runs it on pull requests, on pushes
to `main`, and daily.

`flake.nix`, `configs/`, and `pkg-overlays/` make up the caisson flake
that builds the website as its `site` package.
`eval-data-dirs/flake-pins/dev-dependencies/` pins the inputs that the
checks and the formatter use.

The documentation describes the caisson revision it was last checked
against. The caisson repository does not contain the documentation,
so a change in caisson that affects the documented behaviour needs a
matching change here.

`docs/positioning.md` is a comparison of caisson with plain
flake-parts, flakelight, snowfall-lib, and the dendritic pattern. The
book lists it after the FAQ, and the overview links to it.

## Building locally

```
nix build '.#site'
```

builds the website as Pages serves it into `result/`. The package
runs mdBook from the nixpkgs revision that `flake.lock` pins. The
build fails when mdBook logs an error or a warning, such as an
include of a missing file, and shows the lines it logged.

```
nix shell --inputs-from . 'nixpkgs#mdbook' -c mdbook serve
```

runs the same mdBook, builds the book into `site/docs/` and serves
it. Open the landing page from `site/index.html` directly; it links
to the book by relative path.

Some library reference pages include sections that nixdoc generates
from the doc comments in caisson and caisson-core. The generated
sections are not committed. `mdbook serve` needs them in
`docs/reference/generated/`
first:

```
nix build '.#lib-reference'
mkdir -p docs/reference/generated
cp result/*.md docs/reference/generated/
```

`pkg-overlays/default/packages/lib-reference/pages.nix` lists those
pages and the caisson and caisson-core files that each page reads.

The options reference, `docs/reference/options.md`, includes the
entries that `nixosOptionsDoc` generates from the options under
`caisson` and their descriptions in caisson. `mdbook serve` needs
them in `docs/reference/generated/` too:

```
nix build '.#options-reference'
cp result/options.md docs/reference/generated/
```

`pkg-overlays/default/packages/options-reference/options.nix`
evaluates the options of each module class.

`nix flake check` builds the website and checks how the Nix files are
formatted and how wide the code lines are. Against the caisson that
`eval-data-dirs/flake-pins/dev-dependencies/flake.lock` pins, it
checks that every caisson module the docs name exists. Against the
caisson that `flake.lock` pins, it checks the namespaces that the
generated pages show. Each function in them is documented exactly
once: by a doc comment, or by a section of `docs/reference/lib.md`
that `pages.nix` lists it for. It also checks that the constructors
for every integration take the arguments that their doc comments
list, and that every option the options reference shows has a
description and a declared type.
`nix fmt` formats the Nix files.

## Publishing

Every pull request and every push to `main` runs `nix flake check`
through `.github/workflows/check.yml`. Every push to `main` builds the
`site` package and deploys it to GitHub Pages through
`.github/workflows/pages.yml`.
