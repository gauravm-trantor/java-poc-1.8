# Change readiness: MITIGATE FIRST

**Pin docker/Dockerfile base image eclipse-temurin:8-jre-jammy by its sha256 digest, no ver…**

- Classes: runtime; `HEAD` -> `planned`
- Blast radius: 1 files, 0 lines, areas wt, deployables -, 0 dependent files (import scan); area opinion: no assessment

## Why

- nothing would notice a break in wt: no test imports the touched code and no load or smoke check covers its deployables

## Do first

1. Write a characterization test that pins the current behaviour of docker/Dockerfile (and of what imports it) _(effort M)_

## Checks


Canary: not measured.

## Proof required

- build passes
- deployables start
- tests pass

## Limitations

- Only the inventory was available for this codebase: areas, hotspots and declared checks are known, nothing else was measured for it.
- depcruise.json was not found in C:\Gaurav\Genpact RiskCanvas\POC\java-poc-1.8-programme\.prime\tmp\SBJ17-17\cr\tools; dependents come from the import scan (JS/TS and Python only)
- maat-coupling.csv was not found in C:\Gaurav\Genpact RiskCanvas\POC\java-poc-1.8-programme\.prime\tmp\SBJ17-17\cr\tools; co-change partners come from git log
- Planned change with no head: only the base was measured, so no check can be compared and the verdict cannot be proceed.
- --run was not given: no check or canary was run; coverage and deployables are known from imports and the smoke plan only.
- No readiness.json assessment covers these areas, so no area opinion was available and the verdict cannot be proceed.
