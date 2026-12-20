# Skills for Claude in this repo

Claude Code loads these from `.claude/skills/` when you work in this folder.

## Written for imux

| Skill | Use |
| --- | --- |
| design-system | imux's design rules; load before any UI change |
| design-review | Checklist review of UI changes |
| perf-check | Instruments trace against the performance budget |
| privacy-check | Network, secrets, file access and logging review |
| add-provider | Add a time tracking provider |
| add-module | Add a module (Code, Plans, Brief, Recap, Report) |
| widget-check | Widget in every size and mode (once the widget exists) |
| report-fixture | Report pipeline against a sample month (once it exists) |
| release | Version, changelog, notarized build, draft release; stops before publishing (run it yourself: `/release`) |

## From other authors (copied, unchanged except for removed images, evals and metadata files)

| Skill | Source | Version | License |
| --- | --- | --- | --- |
| swiftui-expert-skill | github.com/avdlee/swiftui-agent-skill | commit 5d05fea (2026-12-14) | MIT, see its LICENSE |
| widgetkit, app-intents, swiftdata | github.com/dpearson2699/swift-ios-skills | commit 0f7263c (2026-12-14) | PolyForm Perimeter 1.0.0, see each LICENSE |
| xcodebuildmcp | npm package xcodebuildmcp 2.7.0 (github.com/getsentry/XcodeBuildMCP) | 2.7.0 | MIT, see its LICENSE |
| macos-design-guidelines | github.com/ehmo/platform-design-skills (`skills/macos`) | commit 38dad6e (2026-11-29) | MIT, see its LICENSE (copied from the repository root) |

These are written mostly for iOS, or for Apple's defaults; where they disagree with
`docs/design.md` or the design-system skill, the imux rules win. For example,
macos-design-guidelines says never to replace the system accent color, but imux has its
own palettes with Persimmon as the default. The swift-ios-skills license is not an
open-source license: it allows use and sharing with its notice, but not building a
product that competes with those skills. Update a copied skill by replacing its folder
from the source and noting the new commit here.
