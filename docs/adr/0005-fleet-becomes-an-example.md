# ADR-005: Fleet becomes an example

- **Status:** Superseded by [ADR-020](0020-fleet-in-a-private-repository.md) on 2026-11-15
- **Date:** 2026-08-28
- **Source:** [#1](https://github.com/Sensorica/nixos-holochain/issues/1), issue description, section "Decisions (ADRs, continuing the numbering of the May design doc)"

Since [#85](https://github.com/Sensorica/nixos-holochain/issues/85), the lab's name and the names of its hosts and paths are replaced inside quotes by a description in square brackets.

## Context

From the state of the repository recorded in #1 when the decision was taken (verified 2026-08-28):

> `nix flake check --no-build` fails: every `hosts/edgenode-0*/configuration.nix` imports a `hardware-configuration.nix` that is not in the tree. CI has failed on both pushes (runs 25826332473, 25826848922).

> `colmena` output declares nodes without importing any module.

## Decision

> [The lab's] fleet (5 hosts + workshop ISO + colmena hive) moves to `examples/[the lab's fleet]/` with its own `flake.nix` that takes the root flake as input. The root flake keeps modules, templates and VM checks only, so a community user never evaluates [the lab's] hosts. Committed `hardware-configuration.nix` stubs make each host evaluate; the example README documents replacing them with `nixos-generate-config` output.

## Consequences

The record states no consequences beyond the decision itself.
