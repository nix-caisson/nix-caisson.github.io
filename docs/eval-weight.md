# Evaluation Weight

A change to a flake can make every evaluation of it slower, and
nothing fails when that happens. With `lib.caisson.eval-weight`, a
flake check measures what an evaluation costs and fails when the cost
rises above a committed baseline. A change that makes evaluation
slower then fails in CI. caisson uses the check to limit the cost
that caisson adds to an evaluation, and the numbers quoted in these
docs come from it.

In a project that lists caisson in the `projects` argument to
`mkLib`, `lib.caisson` is the part of the project's library that
caisson adds. [Getting started](getting-started.md#flakenix) sets up
such a project.

## Measurement

A scenario is an evaluation to measure. The check runs a pinned Nix
evaluator on each scenario in a sandboxed derivation, with the inputs
passed in explicitly, and records the statistics the evaluator
reports. Some counters are deterministic: thunks, values,
environments, function and primop calls, and total allocations. They
are the same for a fixed set of locks and a fixed Nix version, so the
check can fail on them. CPU and wall-clock time depend on the machine,
so the check reports them and never fails on them.

The same run also counts how often some known pieces of code are
evaluated. The check finds those pieces by stable markers in the
evaluated source, not by line numbers.

- `nixpkgsEvals` counts full nixpkgs instantiations, as stdenv
  bootstraps in `pkgs/stdenv/booter.nix`. `import nixpkgs` boots the
  stdenv once. So does the package set that caisson builds from a
  [package config](guides/package-configs.md), a description of how
  caisson imports nixpkgs.
- `nixpkgsLibEvals` counts how many times the nixpkgs library is
  built from `lib/default.nix`. Nix imports a file from the same
  source only once, so this counts the different library sources
  that the evaluation uses.
- `moduleSystemEvals` counts `evalModules` runs, including
  submodules.

These counts may not rise above the baseline, so an extra nixpkgs
instantiation fails the check. A count below the baseline passes, and
the check prints a note suggesting a tighter baseline.

## mkCheck

```nix
checks.eval-weight = lib.caisson.eval-weight.mkCheck {
  inherit pkgs;
  name = "my-flake";

  scenarios = {
    raw-flake-parts = {
      entry = lib.caisson.root.path + "/tests/eval-weight/raw-flake-parts.nix";
      args = { /* store paths and system for the entry */ };
    };
    minimal-consumer = {
      entry = lib.caisson.root.path + "/tests/eval-weight/minimal-consumer.nix";
      args = { /* ... */ };
    };
  };

  gates = [
    # framework overhead, isolated from ecosystem churn
    {
      name = "my-flake-overhead";
      minuend = "minimal-consumer";
      subtrahend = "raw-flake-parts";
    }
    # loose ceiling on the whole consumer
    {
      name = "minimal-consumer-total";
      scenario = "minimal-consumer";
      maxGrowth = 0.25;
    }
  ];

  baseline =
    builtins.fromJSON (builtins.readFile ./tests/eval-weight/baseline.json);
};
```

- Each entry in `scenarios` has an `entry`, a self-contained file.
  The check imports it inside the sandbox and applies it to `args`,
  where store paths are absolute-path strings. The check forces the
  result strictly, so the entry decides exactly which evaluation is
  measured. An entry that evaluates a flake imports `call-flake.nix`
  from a store path in `args`. `call-flake.nix` is the file that
  [`callConsumerFlake`](reference/lib-caisson.md#lib.caisson.callConsumerFlake)
  uses too.
- `gates` lists the limits the check enforces. By default each
  scenario has a gate. A subtraction gate measures the difference
  between two scenarios. When the cost that caisson adds doubles, a
  total that includes nixpkgs changes little. The difference between
  the two scenarios doubles.
- `baseline` holds the committed metrics. With `null`, the check only
  measures. It prints the metrics and a baseline ready to paste, and
  passes. Commit the baseline, and later runs compare against it. The
  caisson repository keeps it in `tests/eval-weight/baseline.json`. A
  deterministic metric may increase by up to `maxGrowth`, 10% by
  default. The nixpkgs, nixpkgs-lib, and module-system evaluation
  counts may not increase. When a metric drops by a clear margin,
  the check prints a note suggesting a tighter baseline.

## The workflow

1. Write an entry per scenario under `tests/eval-weight/`.
2. Run the check with `baseline = null`, and paste the printed
   baseline into `tests/eval-weight/baseline.json`.
3. Add `mkCheck` to `checks` with the committed baseline.
4. When a gate fails, the report shows which metric moved and by how
   much. Fix the regression, or, for an intended change, update the
   baseline in the same commit, so that a reviewer sees the change and
   the new baseline together.
