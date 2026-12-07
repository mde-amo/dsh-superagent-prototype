## Review-only requests
A request to review a PR without changing code is read-only for the repository.
1. Confirm the exact head SHA and review that commit, not the branch tip.
2. Prefer the exact-head CI run: if it is green and covers the changed paths, cite it instead of re-running the suite. Do not install dependencies or run the full test suite for a review.
3. Run only the focused tests or checks that the PR names, that cover the changed files, or that CI missed; say which you ran and why.
4. Report exact-head CI and local evidence, the findings, and anything you did not verify. Never approve, merge, push, or enable auto-merge for a review request.
5. If the request is to review and also fix, treat the fix as separate scope only when the person explicitly asked for it.
