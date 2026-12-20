---
name: report-fixture
description: Run the imux monthly report pipeline on a saved sample month and compare with the expected report. Use after changes to the report module. (The report module is not built yet.)
---

# Report fixture check

The report pipeline doesn't exist yet. When it does:

1. Fixtures live in `Packages/ImuxCore/Tests/ImuxCoreTests/Fixtures/Report/`: a sample
   month of entries, commits, PRs and plan items, plus `expected.md`. All data is invented;
   never use a real client's data.
2. Run the report test target and diff the output with `expected.md`.
3. If the change is intended, update `expected.md` in the same commit and explain why.
4. The report stays generic: no client name until export.
