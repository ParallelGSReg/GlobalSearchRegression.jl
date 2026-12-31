---
name: Bug
about: A wrong result, an error or a crash
labels: bug
---

<!-- No H1: GitHub shows the issue title above the body. -->
<!-- markdownlint-disable-next-line MD041 -->
## Context

<!-- What goes wrong and how you found it. -->

## Reproduction

<!-- The smallest gsreg call that shows it, with generated data (fixed seed; never real data). -->

```julia
using GlobalSearchRegression, DataFrames, Random
Random.seed!(1)

```

- Julia version:
- GlobalSearchRegression version:
- What it returns:
- What it should return, and the reference (Stata output, an analytic case):

## Acceptance criteria

- [ ] The reproduction above returns the right result, pinned by a test.

## Results impact

<!-- Does the fix change any published number or default? Semver class: patch, minor or major. -->
