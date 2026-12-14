# Contributing

## Ground rules
- Accuracy over coverage. A rule or a sentence in a SKILL.md that is wrong for some platform version does more harm than a missing one. Cite the official documentation in your pull request.
- Every new scan rule needs:
  1. a vulnerable fixture under `tests/fixtures/` that the rule catches, with an assertion in `tests/run.sh`;
  2. a run against at least one real, well-written open-source project for that platform, with the number of findings in the pull request description, to show it does not cry wolf;
  3. any false positive you find added to `tests/fixtures/false-positives/` with a "stays quiet" assertion.
- Keep `SKILL.md` files under about 200 lines. Explain *why* a rule exists, so the agent can handle cases the rule does not name.

## Running the tests
```bash
bash tests/run.sh
shellcheck -S warning skills/commerce-dev/scripts/*.sh tests/run.sh
```
