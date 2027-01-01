# SPDX-License-Identifier: MIT
{ ... }:
{
  inputs,
  lib,
  ...
}:
let
  # The formatters, for `nix fmt` and for the formatting check alike.
  treefmt = {
    programs.nixfmt.enable = true;
    # The docs include the files of examples/, and their content column
    # shows 86 characters of code, 82 in a list item.
    programs.nixfmt.width = 80;
    # npins writes this file, and `npins update` rewrites it.
    settings.formatter.nixfmt.excludes = [
      "examples/without-flakes/npins/default.nix"
    ];
  };
in
{

  imports = [ inputs.flake-parts.flakeModules.partitions ];

  # The website's package is the `default` entry of this flake's package
  # overlay registry (pkg-overlays/, registered on mkLib). The package
  # set applies it by default, and the flake exports its scope as the
  # `packages` output, so `nix build '.#site'` builds the website.
  caisson.nixpkgs = {
    packages.export.enabled = true;
  };

  partitionedAttrs.checks = "checks";
  partitionedAttrs.formatter = "formatter";

  partitions.formatter = {
    extraInputs = lib.caisson.pins.flake-compat lib.caisson.evalDataDirs.flake-pins.dev-dependencies;
    module =
      { inputs, ... }:
      {
        imports = [ inputs.treefmt-nix.flakeModule ];
        perSystem.treefmt = treefmt;
      };
  };

  partitions.checks = {
    extraInputs = lib.caisson.pins.flake-compat lib.caisson.evalDataDirs.flake-pins.dev-dependencies;
    module =
      { inputs, self, ... }:
      {
        imports = [ inputs.treefmt-nix.flakeModule ];
        perSystem =
          { system, pkgs, ... }:
          let
            libReference = self.packages.${system}.lib-reference;
            optionsReference = self.packages.${system}.options-reference;
            # A copy of the site source in which each include of a
            # generated page is replaced by the generated text. A page
            # in docs/reference/ includes generated/<page>.md. A link in
            # the generated text is relative to the page that includes
            # it.
            source = pkgs.runCommand "nix-caisson-site-source" { } ''
              cp -r ${../../../.} "$out"
              chmod -R u+w "$out"
              for generated in ${libReference}/*.md ${optionsReference}/options.md; do
                name=$(basename "$generated")
                wanted="{{#include generated/$name}}"
                grep -rlxF "$wanted" "$out/docs/reference" | while read -r page; do
                  awk -v wanted="$wanted" -v generated="$generated" '
                    $0 == wanted {
                      while ((getline line < generated) > 0) print line
                      close(generated)
                      next
                    }
                    { print }' "$page" > "$page.expanded"
                  mv "$page.expanded" "$page"
                done
              done
            '';
          in
          {
            # `checks.treefmt`, from the module: every Nix file
            # formatted.
            inherit treefmt;
            checks = {
              # mdBook fails the build on a broken SUMMARY.md, a
              # missing chapter or a template error, and the package
              # fails it on any error or warning that mdBook logs.
              site = self.packages.${system}.site;
              # The site's build fails when mdBook logs an error, and
              # shows the error: an include of a file that the source
              # lacks fails it.
              site-missing-include =
                let
                  failure = pkgs.testers.testBuildFailure (
                    self.packages.${system}.site.overrideAttrs {
                      preBuild = ''
                        echo '{{#include missing-include.md}}' >> docs/overview.md
                      '';
                    }
                  );
                in
                pkgs.runCommand "site-missing-include" { } ''
                  grep -F 'mdBook reported these errors and warnings:' ${failure}/testBuildFailure.log
                  grep -E '^ *ERROR .*missing-include\.md' ${failure}/testBuildFailure.log
                  touch $out
                '';
              # The site's sitemap.xml is well-formed and lists every
              # HTML page of the site but mdBook's print, 404, and toc
              # pages and the redirect stubs, and no other URL. Each
              # URL is percent-encoded. robots.txt names it, and the
              # landing page's og:image is absolute. The check reads
              # the redirect stubs from book.toml, apart from the
              # package. It also runs tests/sitemap.sh on copies of the
              # site that it breaks, and expects each to fail and name
              # what is wrong. On copies with added pages whose sitemap
              # the generator writes again, it expects the check to
              # pass.
              sitemap =
                let
                  site = self.packages.${system}.site;
                  book = builtins.fromTOML (builtins.readFile ../../../book.toml);
                  stubs = pkgs.writeText "redirect-stubs" (
                    pkgs.lib.concatMapStrings (key: "docs${key}\n") (
                      builtins.attrNames (book.output.html.redirect or { })
                    )
                  );
                  generator = ../../../pkg-overlays/default/packages/site/sitemap.sh;
                in
                pkgs.runCommand "sitemap" { nativeBuildInputs = [ pkgs.libxml2 ]; } ''
                  bash ${../../../tests/sitemap.sh} ${site} ${site.origin} ${stubs}

                  broken() {
                    rm -rf broken
                    cp -r ${site} broken
                    chmod -R u+w broken
                  }
                  regenerate() {
                    bash ${generator} broken ${site.origin} ${stubs} > sitemap.xml
                    mv sitemap.xml broken/sitemap.xml
                  }
                  expect() {
                    if bash ${../../../tests/sitemap.sh} broken ${site.origin} ''${stubsFile:-${stubs}} > broken.log 2>&1; then
                      echo "the check passes a site where $1"
                      exit 1
                    fi
                    shift
                    for wanted in "$@"; do
                      grep -F "$wanted" broken.log
                    done
                  }
                  passes() {
                    if ! bash ${../../../tests/sitemap.sh} broken ${site.origin} ${stubs} > broken.log 2>&1; then
                      echo "the check fails a site where $1"
                      cat broken.log
                      exit 1
                    fi
                    shift
                    for wanted in "$@"; do
                      if ! grep -F "$wanted" broken/sitemap.xml; then
                        echo "sitemap.xml lacks $wanted"
                        exit 1
                      fi
                    done
                  }

                  # A page whose markup holds a refresh is a page, and
                  # not a redirect stub.
                  broken
                  echo '<div><meta http-equiv="refresh" content="30"></div>' > broken/docs/inline-meta.html
                  regenerate
                  passes "a page holds a refresh in its markup" \
                    "<loc>${site.origin}/docs/inline-meta.html</loc>"

                  # A file name that a URL cannot hold as it is comes out
                  # percent-encoded.
                  broken
                  echo '<p>q and a</p>' > 'broken/docs/q&a b.html'
                  regenerate
                  passes "a file name holds a space and an ampersand" \
                    "<loc>${site.origin}/docs/q%26a%20b.html</loc>"

                  broken
                  echo '<p>q and a</p>' > 'broken/docs/q&a b.html'
                  grep -vF '</urlset>' broken/sitemap.xml > sitemap.xml
                  echo '  <url><loc>${site.origin}/docs/q&amp;a b.html</loc></url>' >> sitemap.xml
                  echo '</urlset>' >> sitemap.xml
                  mv sitemap.xml broken/sitemap.xml
                  expect "a URL holds a raw space" \
                    "sitemap.xml: ${site.origin}/docs/q&a b.html holds a character that a URL does not allow"

                  broken
                  echo docs/faq.html > not-a-stub
                  stubsFile=$PWD/not-a-stub expect "a listed stub is not a redirect page" \
                    "docs/faq.html: book.toml redirects it, and the page is not mdBook's redirect page"

                  broken
                  echo docs/gone.html > missing-stub
                  stubsFile=$PWD/missing-stub expect "a listed stub is missing" \
                    "docs/gone.html: book.toml redirects it, and the site has no such page"

                  broken
                  echo '<p>unlisted</p>' > broken/docs/unlisted.html
                  expect "a page is not listed" \
                    "pages that sitemap.xml does not list:" "docs/unlisted.html"

                  broken
                  rm broken/docs/faq.html
                  expect "an entry names no page" \
                    "sitemap.xml entries that name no page:" "docs/faq.html"

                  broken
                  echo '<urlset>' > broken/sitemap.xml
                  expect "sitemap.xml is not well-formed" "sitemap.xml:"

                  touch $out
                '';
              # No line of code in examples/ or docs/ is wider than
              # the docs show without scrolling, including the pages
              # generated into docs/reference/generated/.
              code-width = pkgs.runCommand "code-width" { } ''
                bash ${../../../tests/code-width.sh} ${source}
                touch $out
              '';
              # Every line-range include in docs/ shows lines whose
              # braces and brackets balance, so no range cuts the
              # snippet it means.
              include-ranges = pkgs.runCommand "include-ranges" { } ''
                bash ${../../../tests/include-ranges.sh} ${../../../.}
                touch $out
              '';
              # No Nix file, and no block of Nix in docs/, refers to the
              # source tree through `self`, as `self.outPath` or
              # `self + "/..."`.
              self-out-path =
                pkgs.runCommand "self-out-path" { nativeBuildInputs = [ pkgs.nix ]; }
                  ''
                    export HOME="$(realpath .)"
                    export NIX_REMOTE="local?root=$HOME/nix-root"
                    bash ${../../../tests/self-out-path.sh} ${../../../.}
                    touch $out
                  '';
              # The flake.nix in the landing page's Get started
              # section is examples/getting-started/flake.nix less its
              # comments. The examples check evaluates that file.
              landing-snippet =
                pkgs.runCommand "landing-snippet" { nativeBuildInputs = [ pkgs.python3 ]; }
                  ''
                    python3 -I ${../../../tests/landing-snippet.py} ${../../../.}
                    touch $out
                  '';
              # The anchor of every relative link in docs/ is an id
              # that mdBook generates on the page the link names.
              # Links in the generated pages are checked too.
              doc-anchors =
                pkgs.runCommand "doc-anchors" { nativeBuildInputs = [ pkgs.python3 ]; }
                  ''
                    python3 -I ${../../../tests/doc-anchors.py} \
                      ${source} ${self.packages.${system}.site}/docs
                    touch $out
                  '';
              # Each function in a namespace that a generated library
              # reference page shows has either a doc comment or a
              # section in docs/reference/lib.md, and not both. A
              # function has a lib.md section when the page's
              # `handWritten` lists it and a heading in the namespace's
              # lib.md section names it. The functions are taken from
              # the evaluated namespace.
              lib-reference-coverage =
                pkgs.runCommand "lib-reference-coverage"
                  {
                    nativeBuildInputs = [ pkgs.python3 ];
                    namespaces = builtins.toJSON (
                      import ../../../tests/lib-reference-exports.nix {
                        inherit lib;
                        inherit (libReference) library pages;
                      }
                    );
                    passAsFile = [ "namespaces" ];
                  }
                  ''
                    python3 -I ${../../../tests/lib-reference-coverage.py} \
                      ${libReference}/entries.json "$namespacesPath" \
                      ${../../../docs/reference/lib.md}
                    touch $out
                  '';
              # The library reference keeps an entry only when the
              # evaluated library has the entry's attribute path. This
              # check runs the filter on the fixture in
              # tests/lib-reference-filter/.
              lib-reference-filter =
                let
                  fixture = import ../../../tests/lib-reference-filter;
                  reference =
                    pkgs.callPackage
                      ../../../pkg-overlays/default/packages/lib-reference/generate.nix
                      {
                        inherit (fixture) pages library repositories;
                      };
                in
                pkgs.runCommand "lib-reference-filter" { nativeBuildInputs = [ pkgs.python3 ]; }
                  ''
                    python3 -I ${../../../tests/lib-reference-filter/check.py} ${reference}
                    touch $out
                  '';
              # Every module of caisson that the docs name, by path or
              # by registry entry, exists in the caisson of the checks.
              # The generated pages are checked too.
              module-names =
                pkgs.runCommand "module-names" { nativeBuildInputs = [ pkgs.python3 ]; }
                  ''
                    python3 -I ${../../../tests/module-names.py} \
                      ${source} ${inputs.caisson}
                    touch $out
                  '';
              # The constructors of every integration in the caisson of
              # the library reference take the arguments that their doc
              # comments list under `# Inputs`. `functionArgs` returns
              # the arguments when the check evaluates, and calls no
              # constructor.
              constructor-inputs =
                pkgs.runCommand "constructor-inputs"
                  {
                    nativeBuildInputs = [ pkgs.python3 ];
                    constructorArgs = builtins.toJSON (
                      import ../../../tests/constructor-args.nix libReference.library
                    );
                    passAsFile = [ "constructorArgs" ];
                  }
                  ''
                    python3 -I ${../../../tests/constructor-inputs.py} \
                      ${libReference}/entries.json "$constructorArgsPath"
                    touch $out
                  '';
              # Every option under `caisson` that the options reference
              # documents has a description and a declared type. The
              # check also runs on the fixture
              # tests/option-declarations-fixture.json, whose options
              # lack them, and expects it to fail and name them.
              option-declarations =
                pkgs.runCommand "option-declarations"
                  {
                    nativeBuildInputs = [ pkgs.python3 ];
                    options = builtins.toJSON optionsReference.optionsNix;
                    passAsFile = [ "options" ];
                  }
                  ''
                    python3 -I ${../../../tests/option-declarations.py} "$optionsPath"
                    if python3 -I ${../../../tests/option-declarations.py} \
                      ${../../../tests/option-declarations-fixture.json} 2> fixture.log; then
                      echo "the check passes the fixture, whose options lack a description or a type"
                      exit 1
                    fi
                    grep -F '`caisson.undescribed` has no description' fixture.log
                    grep -F '`caisson.untyped` has no declared type' fixture.log
                    if grep -F '`caisson.described`' fixture.log; then
                      echo "the check names an option with a description and a type"
                      exit 1
                    fi
                    touch $out
                  '';
              # `elide`, from the caisson that the checks use, returns
              # what each example in its entry of
              # docs/reference/lib-caisson.md shows. The entry shows
              # the paths and the results of tests/elide-example.nix.
              elide-example =
                let
                  examples = import ../../../tests/elide-example.nix;
                  checked = builtins.all (
                    example:
                    let
                      returned = lib.caisson.elide example.paths;
                    in
                    returned == example.expected
                    || throw "elide returns ${builtins.toJSON returned} for an example of tests/elide-example.nix, which expects ${builtins.toJSON example.expected}"
                  ) examples;
                in
                assert checked;
                pkgs.runCommand "elide-example"
                  {
                    nativeBuildInputs = [ pkgs.python3 ];
                    example = builtins.toJSON examples;
                    passAsFile = [ "example" ];
                  }
                  ''
                    python3 -I ${../../../tests/elide-example.py} \
                      ${source} "$examplePath"
                    touch $out
                  '';
            };
          };
      };
  };

}
