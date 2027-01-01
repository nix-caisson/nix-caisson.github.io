{ ... }:
{
  # The functions this overlay calls under `lib.caisson.integrations`.
  imports = [ "caisson/integrations" ];

  overlay =
    final: prev:
    let
      # ANCHOR: evaluate
      # Evaluates one configuration for the system of its manifest.
      evaluate =
        args:
        { lib, manifest }:
        let
          integrations = lib.caisson.integrations;
          inherit (manifest) system;
          name = manifest.name or null;
          # Every refusal of the integration opens with
          # `caisson.git-hooks`, and names the configuration.
          messages = {
            context = "caisson.git-hooks";
            what = "the git-hooks configuration `${name}` for ${system}";
          };

          # The source of git-hooks.nix, and the files this overlay
          # imports from it.
          ecosystem = {
            name = "git-hooks";
            inherit (messages) context;
            holds = [
              "nix/call-tools.nix"
              "modules/all-modules.nix"
            ];
          };
          src = integrations.resolveEcosystemSrc ecosystem {
            explicit = args.ecosystemSrc or null;
            inherit manifest;
          };

          # The package set caisson selected for this configuration.
          pkgSets = integrations.pkgSetsForSystem messages manifest system;
          pkgs = integrations.pkgSetOf messages manifest pkgSets;

          # The modules of the class `gitHooks`: those every
          # configuration imports, the selection, and the file of the
          # configuration.
          registry = lib.caisson.modules.gitHooks or { };
          configModule = integrations.configModuleOf {
            inherit lib name;
            integration = "git-hooks";
            configModule = args.configModule or null;
          };
          modules =
            integrations.frameworkModules "gitHooks" registry
            ++ integrations.moduleImportsOf "gitHooks" {
              inherit lib manifest;
            } args registry
            ++ (if configModule == null then [ ] else [ configModule ]);

          # What nix/run.nix of git-hooks.nix gives its modules.
          upstream = {
            _module.args.pkgs = pkgs;
            tools = lib.mkDefault (import "${src}/nix/call-tools.nix" pkgs);
            rootSrc = lib.mkDefault manifest.root;
          };

          # The `ecosystemArgs` of `mkConfigurationWithEcosystemArgs`
          # are merged over the call to `lib.evalModules`.
          special = integrations.ecosystemSpecialArgsOf {
            inherit (messages) context;
          } { inherit lib; } args;
          evaluation = lib.evalModules (
            {
              class = "gitHooks";
              specialArgs = special.value;
              modules = [
                "${src}/modules/all-modules.nix"
                upstream
              ]
              ++ modules
              ++ special.modules;
            }
            // integrations.ecosystemArgsBeside { } args
          );

          # Defer the check of option definitions. caisson evaluates the
          # options under `caisson` with the check off, and forcing any
          # value in `value` runs the check.
          deferred = integrations.deferOptionCheck manifest evaluation;
          inherit (deferred) value confirm;
        in
        {
          inherit (deferred)
            value
            config
            options
            graph
            confirm
            ;
          inherit modules;
          # Where the source came from, and its refusal, which fails
          # this configuration alone.
          ecosystems.git-hooks = integrations.ecosystemAccountOf ecosystem {
            explicit = args.ecosystemSrc or null;
            inherit manifest;
          };
          # Each output is forced after the check, so a misspelled
          # option or a refusal fails it.
          outputs = builtins.mapAttrs (_: confirm) {
            inherit (value.config) run shellHook enabledPackages;
          };
        };
      # ANCHOR_END: evaluate

      # ANCHOR: configuration
      configuration =
        args:
        final.caisson.integrations.mkModuleConfiguration {
          type = "git-hooks";
          perSystem = true;
          selection = {
            class = "gitHooks";
            inherit args;
          };
          defaultPkgs = args.defaultPkgs or null;
          checkCategories.hooks = {
            description = "The git hooks pass on the source tree.";
          };
          checks =
            { outputs, ... }:
            {
              git-hooks = {
                derivation = outputs.run;
                category = "hooks";
                description = "the enabled hooks pass on the source tree";
              };
            };
          evaluate = evaluate args;
        };
      # ANCHOR_END: configuration

      # ANCHOR: integration
      integration = final.caisson.integrations.mkIntegration {
        name = "git-hooks";
        class = "gitHooks";
        mkConfiguration =
          {
            configModule ? null,
            ecosystemSrc ? null,
            defaultPkgs ? null,
            moduleImports ? null,
            extraModuleImports ? null,
          }@args:
          configuration args;
        mkConfigurationWithEcosystemArgs =
          {
            configModule ? null,
            ecosystemSrc ? null,
            defaultPkgs ? null,
            moduleImports ? null,
            extraModuleImports ? null,
            ecosystemArgs ? null,
          }@args:
          configuration args;
      };
    in
    {
      caisson = (prev.caisson or { }) // {
        git-hooks =
          let
            prevNs = prev.caisson.git-hooks or { };
          in
          prevNs
          // integration.namespace
          // {
            types = (prevNs.types or { }) // integration.namespace.types;
          };
      };
    };
  # ANCHOR_END: integration
}
