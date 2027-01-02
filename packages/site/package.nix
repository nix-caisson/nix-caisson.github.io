# SPDX-License-Identifier: MIT
#
# The website as GitHub Pages serves it: the landing page and the other
# files of site/, the book that mdBook builds from docs/ into
# site/docs/ with the files of examples/ and tests/examples/topside/
# that its pages include, and
# the brand sources of assets/brand/ under
# site/assets/brand/, so other repositories can reference them by URL.
# The library reference pages that `lib-reference` generates, and the
# options reference page that `options-reference` generates, go under
# docs/reference/generated/ before mdBook runs.
# The build writes sitemap.xml from the pages it built, and replaces
# each `@origin@` in the landing page and robots.txt with the URL that
# GitHub Pages serves the site at.
# The output is the directory that .github/workflows/pages.yml uploads.
# flake.nix registers the repository as the source directory
# `websites.nix-caisson-site`.
{ closure-lib, ... }:
{
  lib,
  stdenvNoCC,
  writeText,
  mdbook,
  lib-reference,
  options-reference,
}:
let
  root = closure-lib.caisson.sourceDirs.websites.nix-caisson-site;
  # The URL that GitHub Pages serves the site at: the custom domain set
  # in the repository's Pages settings.
  origin = "https://nix-caisson.org";
  # The redirect stubs that mdBook writes for [output.html.redirect] in
  # book.toml, as paths under site/. The keys are rooted at the book,
  # which builds into site/docs.
  book = builtins.fromTOML (builtins.readFile (root + "/book.toml"));
  redirectStubs = map (key: "docs" + key) (
    builtins.attrNames (book.output.html.redirect or { })
  );
  stubsFile = writeText "redirect-stubs" (
    lib.concatMapStrings (stub: stub + "\n") redirectStubs
  );
in
stdenvNoCC.mkDerivation {
  name = "nix-caisson-site";

  src = lib.fileset.toSource {
    inherit root;
    fileset = lib.fileset.unions [
      (root + "/book.toml")
      (root + "/docs")
      # The guides include the files of the examples, and the samples
      # of topside's output that the examples check compares.
      (root + "/examples")
      (root + "/tests/examples/topside")
      (root + "/theme")
      (root + "/site")
      (root + "/assets/brand")
    ];
  };

  nativeBuildInputs = [ mdbook ];

  postPatch = ''
    mkdir -p docs/reference/generated
    cp ${lib-reference}/*.md docs/reference/generated/
    cp ${options-reference}/options.md docs/reference/generated/
  '';

  passthru = {
    inherit
      lib-reference
      options-reference
      origin
      redirectStubs
      ;
  };

  # mdBook logs an error, such as an include of a missing file, and
  # still exits 0, so the build fails on any ERROR or WARN line in its
  # log and shows those lines.
  buildPhase = ''
    runHook preBuild
    mdbook build 2>&1 | tee mdbook.log
    if grep -E '^ *(ERROR|WARN) ' mdbook.log > mdbook-problems.log; then
      echo "mdBook reported these errors and warnings:"
      cat mdbook-problems.log
      exit 1
    fi
    cp -r assets/brand site/assets/brand
    substituteInPlace site/index.html site/robots.txt \
      --replace-fail @origin@ ${origin}
    bash ${./sitemap.sh} site ${origin} ${stubsFile} > sitemap.xml
    mv sitemap.xml site/sitemap.xml
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    cp -r site "$out"
    runHook postInstall
  '';
}
