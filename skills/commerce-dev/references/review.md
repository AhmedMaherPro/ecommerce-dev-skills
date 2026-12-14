# Code review format

Use this for any review: a pull request, a module, or a third-party extension a merchant is about to install.

## Before writing findings
1. Detect the platform and version (`scripts/detect_platform.sh`), and load the platform skill.
2. Run `scripts/verify.sh <platform> <path>` and keep its output.
3. Read the code paths that handle requests, the database, files, output, payments and personal data first. That is where the costly bugs are.
4. For each suspected issue, trace it far enough to be sure: where the input comes from, what checks it passes, and where it ends up. A finding you have not traced is a question, so label it that way.

## Severity
- **Critical:** exploitable now, or it breaks checkout or orders. Examples: SQL injection, missing admin permission checks, card data in logs, an unverified payment callback that can mark orders paid.
- **High:** a security weakness that needs one more condition to exploit, data loss risk, or failure on a supported platform version. Examples: an IDOR behind a guessable ID, XSS in admin, a missing CSRF token, a broken upgrade path.
- **Medium:** correctness or performance problems under realistic load. Examples: an N+1 query on the category page, disabled full-page cache, a missing index, no timeout on an external call.
- **Low:** standards violations, maintainability, and clarity.

## Output template

```
## Review: <extension or PR name> (<platform> <version>)

Checked with: <commands run and their summary results>
Not checked: <anything you could not run or read, and why>

### Critical
1. <file>:<line>: <what is wrong, in one sentence>
   Impact: <what an attacker or a customer experiences>
   Fix: <the concrete change, with code if short>

### High
...

### Medium
...

### Low
...

### Verdict
<Ship / ship after fixing Critical+High / do not ship>, with one sentence on why.
```

## Rules
- Rank by real impact, not by how easy the finding was to spot.
- Quote the platform rule when a finding is about a platform convention, so the author can look it up.
- If there are no findings at a severity level, leave that section out. Do not pad the review.
- Praise is optional. Accuracy is not: never report a vulnerability you have not traced as confirmed.
