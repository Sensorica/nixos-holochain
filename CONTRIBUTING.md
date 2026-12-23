# Contributing

This repository is a set of NixOS modules other people are meant to run on their own hardware, so the bar is that a change is *shown* to work, not argued to. Everything below is about that.

## Before you write anything

Open an issue describing what you want to add or change. For a new module or a new option it helps to say what the machine should end up doing, and how you would tell whether it did.

## The loop

1. Fork, and branch from `main`.
2. Make the change.
3. Format every `.nix` file you touched with [alejandra](https://github.com/kamadorueda/alejandra): `nix run nixpkgs#alejandra -- .`
4. Check the flake still evaluates: `nix flake check --no-build --all-systems`
5. Build the VM tests your change touches (see below).
6. Regenerate the option reference if you changed any option (see below).
7. Open a PR. Paste the commands you ran and what they printed.

## Every new module needs a VM test

A module is not finished when it evaluates. `nix flake check --no-build` proves that the Nix expression is well typed; it proves nothing about whether the service starts, whether the binary takes the flags the module passes it, or whether the port is open. All three have been wrong here before.

So: a module that creates a service ships a `pkgs.nixosTest` in its own `tests/<what-it-tests>.nix`, wired by one line under `checks` in `nix/checks.nix`, and that test asserts the behaviour, not the configuration. Concretely, prefer

- `machine.wait_for_unit(...)` and `systemctl is-active` over reading the generated unit file,
- a request that returns real data over a listening socket,
- an assertion on a value the service produced over an assertion on a value the module wrote.

Where the sandbox genuinely cannot run the thing (no network, no registry), assert what the module generates, say so in a comment, and exercise the real thing by hand with the transcript in the PR. `vmTestWindtunnel` is the worked example of that compromise.

Add the new check to the build list in `.github/workflows/ci.yml` in the same commit.

Run a single test with:

```bash
nix build .#checks.x86_64-linux.<name> -L
```

These need KVM. On a machine without it they will be extremely slow rather than failing outright.

## The option reference is generated

`docs/module-options.md` is built from the module declarations by `nix build .#options-doc`. It is committed so that it can be read on the web, and CI fails when the committed copy differs from a fresh build. Hand-editing it is therefore always wrong: the next CI run will say so.

After changing, adding or removing any option:

```bash
cp "$(nix build .#options-doc --print-out-paths)" docs/module-options.md
```

in the same commit as the option change. Two things make the difference between a clean regeneration and a noisy one:

- Give any option whose default is a package, a path, or anything else that lands in the Nix store a `defaultText` (`lib.literalExpression` or `lib.literalMD`). Without it the store path is written into the document and every unrelated commit rewrites it.
- Write the description as the answer to "what does this do, and what happens if I get it wrong", not as a restatement of the option name. It is the only documentation most people will read.

Prose about how the modules fit together belongs in `docs/architecture.md`, not in the generated file.

## The publication guard

`checks.publicGuard` fails when a tracked file names the lab (in its path or its content, any case; an address under the GitHub organisation that hosts this repository (a repository URL, a `github:` flake reference, or its Pages site) does not count, unless it points at one of the organisation's private repositories, nor does the README's one credit line, matched exactly), holds an RFC 1918 address outside `tests/`, or sits under `secrets/` without the `.example` suffix.
Today's findings are listed in `tests/public-guard-allowlist.txt`, one `<kind> <path>` per line, and the list only shrinks: the guard also fails on an entry that no longer matches, so a file you fix or move takes its entry with it.
Never add an entry to make a new finding pass; neutral names go in their place (`example.org`, `my-site`), and a real address or a real name belongs in the fleet's own repository.
A file under `secrets/` cannot be allowlisted at all.

```bash
nix build .#checks.x86_64-linux.publicGuard -L
```

## Documentation

Update `docs/` in the same PR as the behaviour it describes. `README.md` has a rule of its own: every statement in it has to be true of the tree at that commit, and every ticked roadmap item cites the PR that closed it.

A change that someone running these modules would notice gets a line under `## [Unreleased]` in [`CHANGELOG.md`](CHANGELOG.md), under the heading that fits. A change that breaks an option, a default or a flake output goes under `### Breaking` and says what to change. Maintainers cut releases as [`docs/releasing.md`](docs/releasing.md) describes.

## Commits and PRs

- Conventional commits (`feat(edgenode): …`, `fix(grafana): …`, `docs: …`), one logical change per commit.
- When an AI assistant wrote a substantial part of a commit, you may say so in one trailer that names it: `Assisted-by: <assistant>`. It is optional. No vendor signature (`Generated with …`), no `Co-Authored-By` for a tool, and no link to a chat session.
- Nothing binary and nothing secret in git. hApp bundles are fetched by hash with `pkgs.fetchurl`; private keys, tokens and passphrases never enter the repository. Public SSH keys are not secrets and are committed in the example fleet on purpose.
- A PR body says what commands prove the change, and what they printed.

## Known upstream advisory

`nix flake show --no-eval-cache` prints one line, `evaluation warning: crane requires at least nixpkgs-26.05, supplied nixpkgs-25.11`. It is holonix `main-0.6`'s own crane-versus-nixpkgs advisory, surfaced because this flake re-exports `packages.<system>.holochain-0_6` and `hc-0_6` for 0.6 fleets; nothing this repository defines warns. A warm evaluation cache hides the line, so any check of it must pass `--no-eval-cache`. Do not remove the 0.6 outputs to silence it.

## Licence

By contributing you agree that your work is licensed under the [MIT License](LICENSE), the same as the rest of the repository and as nixpkgs.
