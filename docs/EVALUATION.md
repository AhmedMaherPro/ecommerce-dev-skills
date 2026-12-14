# Does the skill actually help? (A/B evaluation)

We tested the skills the way they are meant to be used: independent AI agents given realistic store-development tasks, half **with** the skills and half **without**, on the same input files. Every result was scored by a script with objective checks, the same checks for both sides.

## Tasks

| Task | What it tests |
|---|---|
| Magento: admin CSV export of orders by date range | admin authentication base class, ACL, SQL safety, Magento2 standard, file locations, deploy steps |
| WooCommerce: "is this plugin safe to install?" (review) | public REST route, SQL injection, XSS, HPOS, disabled TLS, clear verdict |
| OpenCart 4.0.2.3: "my event never fires" | the 4.0.2 event-syntax change (action separator, `addEvent()` array) |
| Shopify: show the search term and result count | Liquid escaping of visitor input, translations |
| WooCommerce: gift message at checkout | HPOS-safe storage, HPOS declaration, block checkout support, sanitising and escaping |

## Results

| Model | With skills | Without skills |
|---|---|---|
| Top-tier model (5 tasks) | 29 / 29 checks (100%) | 29 / 29 checks (100%) |
| Small model, Haiku (3 hardest tasks) | 18 / 19 (95%) | 15 / 19 (79%) |

### What this means, honestly
- **On the strongest models, the skills did not change the outcome.** The model already knows these platforms well; both sides produced correct, secure code. What the skills added there was process: every skill run ran the official checkers and listed what it could not verify.
- **On smaller models, the skills prevented real bugs.** Many agents run small or mid-size models by default, which makes this the case that matters.
  - Without the skills, the small model misdiagnosed the OpenCart bug: it blamed the folder layout, and its "fix" would still never fire the event.
  - Without the skills, the small model's WooCommerce plugin did not declare HPOS compatibility, so WooCommerce would flag it as incompatible.
- **The evaluation also found a gap in the skills, and it was fixed:** a small-model run placed a Magento layout file under `etc/` instead of `view/adminhtml/layout/`. That leaves the page blank with no error. The Magento skill now has a "where files go" table, and the scanner reports misplaced layouts and templates (rule `MAGENTO-MISPLACED-LAYOUT`). Re-running the same task on the same small model with the fixed skill: the layout was placed correctly and the run scored 9 / 9.

### Limits
- Small sample: 5 tasks on one model and 3 on another, one run each. Treat the numbers as direction, not precision.
- Tasks were static (no live store), except where an agent chose to build a throwaway test store itself.
- The grading scripts are in the evaluation workspace. Each grading rule was checked against the outputs, and three grader bugs that would have scored a correct answer as wrong were fixed before the final numbers.
