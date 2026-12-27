# Evaluation Weight

With `lib.caisson.eval-weight`, a flake check measures what an
evaluation costs and fails when the cost rises above a committed
baseline. A change that makes evaluation slower then fails in CI,
before anyone notices the slowness. caisson uses it to limit the cost
that caisson adds to an evaluation, and the numbers quoted in these
docs come from it.

## How it measures

A scenario is an evaluation to measure. The check runs a pinned Nix
evaluator on each scenario inside the sandbox of a derivation, with
the inputs passed in explicitly, and records the statistics of the
evaluator. Some counters are deterministic: thunks, values,
environments, function and primop calls, and total allocations. They
are the same for a fixed set of locks and a fixed Nix version, so the
check can fail on them. CPU and wall-clock time depend on the machine,
so the check reports them and never fails on them.

The same run also counts how often some known pieces of code are
evaluated. The check finds those pieces by stable markers in the
evaluated source, not by line numbers:

- `nixpkgsEvals`: full nixpkgs instantiations, counted as the stdenv
  bootstraps of `pkgs/stdenv/booter.nix`. `import nixpkgs` and a
  package set of a caisson package config each boot the stdenv once.
- `nixpkgsLibEvals`: how many times the nixpkgs library is built from
  `lib/default.nix`. Nix imports a file from the same source only
  once, so this counts the different sources of the library that the
  evaluation uses.
- `moduleSystemEvals`: `evalModules` runs, including submodules

These counts may not rise above the baseline. An extra
instantiation of nixpkgs is the regression the check is there to
catch. A count below the baseline passes, and the check prints a note
suggesting a tighter baseline.

## mkCheck

```nix
checks.eval-weight = lib.caisson.eval-weight.mkCheck {
  inherit pkgs;
  name = "my-flake";

  scenarios = {
    raw-flake-parts = {
      entry = self.outPath + "/tests/eval-weight/raw-flake-parts.nix";
      args = { /* store paths and system for the entry */ };
    };
    minimal-consumer = {
      entry = self.outPath + "/tests/eval-weight/minimal-consumer.nix";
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

- **scenarios**: `entry` is a self-contained file. The check imports
  it inside the sandbox and applies it to `args`, where store paths
  are absolute-path strings. The check forces the result strictly, so
  the entry decides exactly which evaluation is measured. An entry
  that evaluates a flake imports `call-flake.nix` from a store path in
  `args`. `call-flake.nix` is the file that
  [`callConsumerFlake`](reference/lib.md#callconsumerflake) uses too.
- **gates**: the limits the check enforces. By default each scenario
  has a gate. A subtraction gate measures the *difference* between
  two scenarios. A 2× regression in caisson is invisible in a total
  that includes nixpkgs, but obvious in the difference.
- **baseline**: with `null`, the check only measures. It prints the
  metrics and a baseline ready to paste, and passes. Commit the
  baseline (the caisson repository keeps it in
  `tests/eval-weight/baseline.json`), and later runs compare against
  it. A deterministic metric may increase by up to `maxGrowth`, 10% by
  default. The counts of nixpkgs, nixpkgs-lib, and module-system
  evaluations may not increase. When a metric drops by a clear margin,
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
