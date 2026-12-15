# Changelog

All notable changes to this project will be documented in this file.

## [5.9.0](https://github.com/youversion/platform-sdk-swift/compare/5.8.0...5.9.0) (2026-12-11)


### Features

* **core:** add Platform Audio Bibles APIs ([6860ea3](https://github.com/youversion/platform-sdk-swift/commit/6860ea3e6f2dfe055c9ff75aaea34e66350cb738))
* **reader:** add Lyrics audio playback ([b325be7](https://github.com/youversion/platform-sdk-swift/commit/b325be7bb67ac29c7bbf2a9aaa1783a31155195b))
* **reader:** add More and Less to long saved notes ([420e09d](https://github.com/youversion/platform-sdk-swift/commit/420e09d36c8b2fbd11a0e7dbc67fe73c86084e28))
* **reader:** show saved-notes count badge on Save ([89cfbd7](https://github.com/youversion/platform-sdk-swift/commit/89cfbd701e9f191b53623722a55b77e6dac534e5))
* **ui:** add opt-in BibleCard audio playback ([376502a](https://github.com/youversion/platform-sdk-swift/commit/376502a1f6da1d973863d612ef60440042d70e62))
* **ui:** show the version copyright on the Verse of the Day card ([515bf55](https://github.com/youversion/platform-sdk-swift/commit/515bf5528f2b12fcbab5efe5fe32e5a02a299329))


### Bug Fixes

* **i18n:** sync swift localization from platform-localization ([#323](https://github.com/youversion/platform-sdk-swift/issues/323)) ([eb8aada](https://github.com/youversion/platform-sdk-swift/commit/eb8aada9fe40dfe889c96812deea1aedd8d3b0fe))
* **i18n:** sync swift localization from platform-localization ([#329](https://github.com/youversion/platform-sdk-swift/issues/329)) ([1954c9c](https://github.com/youversion/platform-sdk-swift/commit/1954c9c265aab4150d742ab39628dd5b7bcd497c))
* rendering of classes fe, vp, imte*, ib, and ie ([778d1f6](https://github.com/youversion/platform-sdk-swift/commit/778d1f6ce284f196c53968536d40626591381d6b))
* **ui:** match words-of-Jesus red to other SDKs ([ef497e9](https://github.com/youversion/platform-sdk-swift/commit/ef497e957b4aea800c4713865a0e57e1f650bdba)), closes [#94000](https://github.com/youversion/platform-sdk-swift/issues/94000) [#E4BFC2](https://github.com/youversion/platform-sdk-swift/issues/E4BFC2) [#ff3d4](https://github.com/youversion/platform-sdk-swift/issues/ff3d4) [#94000](https://github.com/youversion/platform-sdk-swift/issues/94000) [#E4BFC2](https://github.com/youversion/platform-sdk-swift/issues/E4BFC2)

## [5.8.0](https://github.com/youversion/platform-sdk-swift/compare/5.7.0...5.8.0) (2026-12-02)


### Features

* add Notes APIs and their Reader UI ([fae365b](https://github.com/youversion/platform-sdk-swift/commit/fae365b1e32c2f52de30590afc13149c3ce19895))
* add Video APIs, plus content library in SampleApp ([92ed6ce](https://github.com/youversion/platform-sdk-swift/commit/92ed6ce9f6b8158268e119c24ae315f2b8821417))
* **api:** centralize HTTP status error mapping ([27da3d6](https://github.com/youversion/platform-sdk-swift/commit/27da3d6be27ec5d02187645c7b25b39144687c25))


### Bug Fixes

* **i18n:** sync swift localization from platform-localization ([#305](https://github.com/youversion/platform-sdk-swift/issues/305)) ([3d043ab](https://github.com/youversion/platform-sdk-swift/commit/3d043abf9cd9ebca641cc28519a622134064e229)), closes [#307](https://github.com/youversion/platform-sdk-swift/issues/307)
* **i18n:** sync swift localization from platform-localization ([#311](https://github.com/youversion/platform-sdk-swift/issues/311)) ([18b4630](https://github.com/youversion/platform-sdk-swift/commit/18b46306c24c829e1baf4f55661ab849980ca386))
* **i18n:** sync swift localization from platform-localization ([#315](https://github.com/youversion/platform-sdk-swift/issues/315)) ([2deecec](https://github.com/youversion/platform-sdk-swift/commit/2deecece0f75d619cf778a811dadbd7254562f2b))
* **i18n:** sync swift localization from platform-localization ([#318](https://github.com/youversion/platform-sdk-swift/issues/318)) ([14f8f01](https://github.com/youversion/platform-sdk-swift/commit/14f8f017942291c10fa5541141e30ec5c61f89c8))
* **logging:** report API failures and token client mismatches ([9fe28f0](https://github.com/youversion/platform-sdk-swift/commit/9fe28f035b87026d18f35ece1aa9c845a8adfa6b))
* **reader:** clarify failed Bible search requests (YPE-6072) ([#288](https://github.com/youversion/platform-sdk-swift/issues/288)) ([859fd39](https://github.com/youversion/platform-sdk-swift/commit/859fd397028778073472fe001ceafd6052752be3))
* **reader:** reset shared highlights before auth notifications ([9eb48d5](https://github.com/youversion/platform-sdk-swift/commit/9eb48d50da016c1227ae5aefc28902249350d724))
* **votd:** refresh expired default access tokens ([43935b9](https://github.com/youversion/platform-sdk-swift/commit/43935b9ae8d2e2c6cd774e646290f27d73fd7847))

## [5.7.0](https://github.com/youversion/platform-sdk-swift/compare/5.6.0...5.7.0) (2026-11-09)


### Features

* **api:** add paginated image search and VOTD image support (YPE-6423) ([523a8c4](https://github.com/youversion/platform-sdk-swift/commit/523a8c472f8b9e996d15501108c130acd0cb1c9d))
* **typography:** render agreed phase 3 styles ([5c5167f](https://github.com/youversion/platform-sdk-swift/commit/5c5167f567c5c796eff8545d8d865f92bbe1f5d3))


### Bug Fixes

* **core:** return empty results on HTTP 204 for images and search ([a473beb](https://github.com/youversion/platform-sdk-swift/commit/a473beb168385d621aa06e3e0d35d8f6fe439b5f))
* **i18n:** sync swift localization from platform-localization ([#298](https://github.com/youversion/platform-sdk-swift/issues/298)) ([84b6b7b](https://github.com/youversion/platform-sdk-swift/commit/84b6b7b34965b2279eb474d6e73cea9ddce2a4e6))
* **sample:** localize VOTD example strings ([297de62](https://github.com/youversion/platform-sdk-swift/commit/297de62fc33fae5354253f5c6ea5bbfd7fe83790))
* **ui:** retain standalone and consecutive "qs" text ([21c8b2a](https://github.com/youversion/platform-sdk-swift/commit/21c8b2a7188bb85ed3727430375bebb27119006a))

## [5.6.0](https://github.com/youversion/platform-sdk-swift/compare/5.5.0...5.6.0) (2026-10-23)


### Features

* add search APIs and UI ([36de8cd](https://github.com/youversion/platform-sdk-swift/commit/36de8cd2784fd0b423cf259201a3d56468f8856e))
* Add verse image APIs and sample code ([06f13ec](https://github.com/youversion/platform-sdk-swift/commit/06f13ec5ca985962ee70c1fcd911ad1502253844))
* **ci:** gate public API additions behind human signoff ([#235](https://github.com/youversion/platform-sdk-swift/issues/235)) ([676cfa3](https://github.com/youversion/platform-sdk-swift/commit/676cfa34c9a81a2ce77956b81ac87efcf8afa6bf))
* **reader:** add chapterHeader view-specific modifier BL-1910 ([#169](https://github.com/youversion/platform-sdk-swift/issues/169)) ([c371e0f](https://github.com/youversion/platform-sdk-swift/commit/c371e0f7b51a0bbc16292cb7c9e3a6fffbd6d844))
* **reader:** draw adjacent highlights as one gapless block (YPE-6252) ([c95f70e](https://github.com/youversion/platform-sdk-swift/commit/c95f70ee53b41396f883033c05e55fa1ebeb1322))
* **reader:** improved navigation and tab bars ([56c2d8a](https://github.com/youversion/platform-sdk-swift/commit/56c2d8a170d1223fea9c1337a11bc6527f12635e))
* **reader:** match React SDK highlight colors (YPE-6251) ([be25cca](https://github.com/youversion/platform-sdk-swift/commit/be25cca06f4b465d289067c3cd0e0a49fb93224b))
* **reader:** recent and trending searches in the search sheet ([84073f6](https://github.com/youversion/platform-sdk-swift/commit/84073f65282791c5202ebc202dadf24c73e0b9e8))
* support 30 new typography and layout classes ([7b9d042](https://github.com/youversion/platform-sdk-swift/commit/7b9d042b0f661ca3fc83d0b3fb162c6e975f5802))


### Bug Fixes

* adjust spacing on the lineSpacing button ([a3eb7dd](https://github.com/youversion/platform-sdk-swift/commit/a3eb7ddfbdc93a06db37f49b7582e702b99c642e))
* **ci:** exclude package declarations from API additions (YPE-6236) ([94083a5](https://github.com/youversion/platform-sdk-swift/commit/94083a587a78a11e66b45eb859f1868c560f8efd))
* **ci:** spell out acknowledgment rules in API signoff comment ([#256](https://github.com/youversion/platform-sdk-swift/issues/256)) ([bee1d39](https://github.com/youversion/platform-sdk-swift/commit/bee1d392ba080bc8c1ce8d70c01fe6439dd5a680))
* disable the font size buttons when appropriate ([227732c](https://github.com/youversion/platform-sdk-swift/commit/227732cc58de2ecf9538d316844d4a957a846233))
* highlight color should extend behind the footnote icons ([efd0346](https://github.com/youversion/platform-sdk-swift/commit/efd0346f1ad6be15732f77857fdd936cd5869674))
* **i18n:** sync swift localization ([906dd9f](https://github.com/youversion/platform-sdk-swift/commit/906dd9fe8ae1143316cf1bdcc0a8ab9f77e2773a))
* **i18n:** sync swift localization from platform-localization ([545e393](https://github.com/youversion/platform-sdk-swift/commit/545e393b88b7111edebc2b5a78bb785d45a48c71))
* **i18n:** sync swift localization from platform-localization ([8a0e7a0](https://github.com/youversion/platform-sdk-swift/commit/8a0e7a00ec4fe160b0c1ec118c161784010d4545))
* **i18n:** sync swift localization from platform-localization ([6312655](https://github.com/youversion/platform-sdk-swift/commit/6312655ddcf4dd3077412ccf6f6e9df63e36a4f3))
* **i18n:** sync swift localization from platform-localization ([2120189](https://github.com/youversion/platform-sdk-swift/commit/21201890ec2477698393721de247d1263fafaea2))
* **i18n:** sync swift localization from platform-localization ([#252](https://github.com/youversion/platform-sdk-swift/issues/252)) ([d9bb097](https://github.com/youversion/platform-sdk-swift/commit/d9bb0976d938df37c6d004edebf4ab5f56e7cf39))
* **i18n:** sync swift localization from platform-localization ([#255](https://github.com/youversion/platform-sdk-swift/issues/255)) ([79c5d6a](https://github.com/youversion/platform-sdk-swift/commit/79c5d6a071be181d060e71e4cfeab9606816fd3d))
* **i18n:** sync swift localization from platform-localization ([#259](https://github.com/youversion/platform-sdk-swift/issues/259)) ([e453670](https://github.com/youversion/platform-sdk-swift/commit/e453670bb7a12356d4501ac92f134a79a53b889f))
* **i18n:** sync swift localization from platform-localization ([#260](https://github.com/youversion/platform-sdk-swift/issues/260)) ([4e040f4](https://github.com/youversion/platform-sdk-swift/commit/4e040f45edfd9252e248f3ecbffcc384c5abee0b))
* **i18n:** sync swift localization from platform-localization ([#270](https://github.com/youversion/platform-sdk-swift/issues/270)) ([a04af85](https://github.com/youversion/platform-sdk-swift/commit/a04af85dfcdaa9748765865cd4d35bd02e44354b))
* **i18n:** sync swift localization from platform-localization ([#279](https://github.com/youversion/platform-sdk-swift/issues/279)) ([12733f4](https://github.com/youversion/platform-sdk-swift/commit/12733f476a4b0768c3d5fd4885b23f03d970e9f6))
* **reader:** use custom search icons consistently ([ad174cf](https://github.com/youversion/platform-sdk-swift/commit/ad174cfa1bd2c11a52a746c7c6f3149a0ccc82fc))
* support Swift Build module paths in API stability checks ([f47814a](https://github.com/youversion/platform-sdk-swift/commit/f47814ad3efc22b1ae453258f70b1894a03d9beb))
* **ui:** align default poetry indentation ([242f4fc](https://github.com/youversion/platform-sdk-swift/commit/242f4fccaddb10f92472aee98fd5bb3967c5aa22))
* **ui:** constrain Bible Card width on wide screens ([7bf7e33](https://github.com/youversion/platform-sdk-swift/commit/7bf7e33a0e3577d36b4370f44d1d2eea0f58dccb))
* **ui:** correct Hebrew acrostic heading direction in some versions ([29784da](https://github.com/youversion/platform-sdk-swift/commit/29784da8106006b362f5503e76183590dcb71aae))
* **ui:** normalize tiny-font line spacing ([31d1161](https://github.com/youversion/platform-sdk-swift/commit/31d11610123dd51ad9b1be0b552c7e16141c5460))
* **versions:** improve search empty state ([9e96667](https://github.com/youversion/platform-sdk-swift/commit/9e96667cb5505a61d26e63fa84b114de358c390b))
* **versions:** request permitted versions once per view model ([#248](https://github.com/youversion/platform-sdk-swift/issues/248)) ([f072807](https://github.com/youversion/platform-sdk-swift/commit/f07280734ea10a3a7f4c8cdba7bef549d3b8c978))

## [5.5.0](https://github.com/youversion/platform-sdk-swift/compare/5.4.0...5.5.0) (2026-08-13)


### Features

* add 2 more accessibility labels ([a70b05f](https://github.com/youversion/platform-sdk-swift/commit/a70b05fcdc9a23c8cf2e1a157e020f657e6d5ac6))
* add excludedVersionIds ([db0666d](https://github.com/youversion/platform-sdk-swift/commit/db0666d7070de4d94445ff0b069373b95732bb13))
* localize SampleApp, and fix RTL layout and chevrons ([d4e13f4](https://github.com/youversion/platform-sdk-swift/commit/d4e13f468b53fe99f047fb4dcf713496147d8a9c))
* obey cache-control headers for Bible content and metadata ([7f673fb](https://github.com/youversion/platform-sdk-swift/commit/7f673fbcbb72a520a547a609be5a83e4602d151c))
* rename "usfm" terminology to "passageId" or "bookId" as appropriate ([3b4de6f](https://github.com/youversion/platform-sdk-swift/commit/3b4de6f85a132423e0c90519c6027df2c5d7a032))
* scroll the picker to the current book, and modernize its visuals ([da7c354](https://github.com/youversion/platform-sdk-swift/commit/da7c354637b60024967542490e35b78b181350f1))
* use Untitled serif instead of Baskerville in version management UI, when it is available ([3cd3c4d](https://github.com/youversion/platform-sdk-swift/commit/3cd3c4dd411fd1e1574e324784d7fa9d98da15bc))


### Bug Fixes

* **ci:** fail closed on permission-lookup errors; use pull_request_target ([#229](https://github.com/youversion/platform-sdk-swift/issues/229)) ([af9f8e5](https://github.com/youversion/platform-sdk-swift/commit/af9f8e5c5a1e88bc380a1222ee1ae5961a966d17))
* **ci:** read the event payload from GITHUB_EVENT_PATH in the App Live bridge (YPE-3011) ([#228](https://github.com/youversion/platform-sdk-swift/issues/228)) ([7a5472b](https://github.com/youversion/platform-sdk-swift/commit/7a5472b957bd5fe09ca8973a7abf1af6016d9a89))
* **i18n:** sync swift localization from platform-localization ([#232](https://github.com/youversion/platform-sdk-swift/issues/232)) ([1136de2](https://github.com/youversion/platform-sdk-swift/commit/1136de2be7bda88144ded9d63d1f9ced9c0dcf31))

## [5.4.0](https://github.com/youversion/platform-sdk-swift/compare/5.3.0...5.4.0) (2026-07-27)


### Features

* add backoff to refresh token process ([fbed37a](https://github.com/youversion/platform-sdk-swift/commit/fbed37a3e4896a29b46b31f0c7e40cddf5034988))
* adjust highlight colors when in dark mode ([1f0e6b6](https://github.com/youversion/platform-sdk-swift/commit/1f0e6b6a9670523ab7646d0d89c21d466137ae72))
* **reader:** drive the reader to a passage via BibleReaderNavigation ([#174](https://github.com/youversion/platform-sdk-swift/issues/174)) ([8b6382a](https://github.com/youversion/platform-sdk-swift/commit/8b6382a451739e1691ff3cb9eb386a11ee06f513)), closes [#190](https://github.com/youversion/platform-sdk-swift/issues/190)
* **reader:** focus a verse in the Bible reader BL-1901 ([#200](https://github.com/youversion/platform-sdk-swift/issues/200)) ([21caa5a](https://github.com/youversion/platform-sdk-swift/commit/21caa5a8836c50a0388a50a77d8cdbc2ee471b45))


### Bug Fixes

* avoid data race while refreshing tokens ([b771cdc](https://github.com/youversion/platform-sdk-swift/commit/b771cdc1f7c9c7cb1df0304d424bed6cca16c6f7))
* language names list prefers the iOS name, but also sends Accept-Language ([193f47f](https://github.com/youversion/platform-sdk-swift/commit/193f47f700ba476fbcb8cafc3d765a7ab600afc7))
* split wall-of-text chapters into 10-verse chunks when necessary ([57053ff](https://github.com/youversion/platform-sdk-swift/commit/57053fff40d4a4b8e7b1c6ee96bbce327b8585a3))

## [5.3.0](https://github.com/youversion/platform-sdk-swift/compare/5.2.3...5.3.0) (2026-07-10)


### Features

* add "scripts/check-api-stability.sh additions" ([b78d76a](https://github.com/youversion/platform-sdk-swift/commit/b78d76ab8877ccaa6ef64560d7012141e3bf8d56))
* highlights ([804b0c1](https://github.com/youversion/platform-sdk-swift/commit/804b0c1a9572756ebb20139468e5be9ae6eb410b))
* **reader:** follow system appearance until the user picks a theme ([#138](https://github.com/youversion/platform-sdk-swift/issues/138)) ([5e7fd4f](https://github.com/youversion/platform-sdk-swift/commit/5e7fd4fd95554309dc541f68590ce4b7945a36b6))
* **reader:** scroll to a verse within its chapter BL-1901 ([#173](https://github.com/youversion/platform-sdk-swift/issues/173)) ([70a423d](https://github.com/youversion/platform-sdk-swift/commit/70a423d43de73be979bc21d53554f54490cb77a4))
* update typography ([61d393c](https://github.com/youversion/platform-sdk-swift/commit/61d393c058fc884e475117246e746819dd129eba))


### Bug Fixes

* add .serialized to child suites that mutate YouVersionPlatformConfiguration ([11c8336](https://github.com/youversion/platform-sdk-swift/commit/11c833644860a555a25b98f44690e9e7697dee4a))
* display footnotes with correct internal formatting as well as size ([ae75831](https://github.com/youversion/platform-sdk-swift/commit/ae7583167a43b9bf357023ac47e101c2c4f745e8))
* harden isSameHexColor ([eded35e](https://github.com/youversion/platform-sdk-swift/commit/eded35e892d49bf00f111dce11f7adfe70e0cdbd))
* ignore unsupported HTML nodes in BibleTextNodeParser ([5dd17c7](https://github.com/youversion/platform-sdk-swift/commit/5dd17c7ad5e99d6b43325b1836b2d0f84a5d606f))
* localization tests now also run locally ([b6b062c](https://github.com/youversion/platform-sdk-swift/commit/b6b062cd23b68639cb9f92eb6827aee4dc5ba084))
* **reader:** adjust reader copyright and footnotes spacing ([41e5f24](https://github.com/youversion/platform-sdk-swift/commit/41e5f24621eb67ecacf0a7c825750b569147686f))
* render small caps using the current font ([0c837c9](https://github.com/youversion/platform-sdk-swift/commit/0c837c95293f42a6d5efb5ab842749258dec0d5b))
* swap values for the muted text color between dark and light ([46d1d07](https://github.com/youversion/platform-sdk-swift/commit/46d1d075bb3e07090840d7e682936cbb2ebc496e))

## [5.2.3](https://github.com/youversion/platform-sdk-swift/compare/5.2.2...5.2.3) (2026-05-27)


### ⚠ BREAKING CHANGES

* footers.
  - Posts a sticky PR comment (via peter-evans/find-comment +
    create-or-update-comment) on both success and failure, with a prominent
    warning when a major bump is detected.
  - Treats a non-zero semantic-release dry-run as a warning only, so a release
    config glitch never blocks unrelated PRs.
- Add an `npm run commitlint` script for local pre-push validation.
- Update AGENTS.md, RELEASING.md, and CONTRIBUTING.md to describe the new
  CI-enforced flow and the local check.

Refs YPE-2398

Co-Authored-By: Craft Agent <agents-noreply@craft.do>

* fix(ci): pin commit-lint actions to SHAs, catch feat! breaking changes, drop edited trigger

Addresses three review comments on the commit-lint workflow:

- Pin peter-evans/find-comment and peter-evans/create-or-update-comment to
  full commit SHAs (v3.1.0 and v4.0.0 respectively). Floating major tags
  could be silently force-pushed to a malicious SHA, and this workflow has
  `pull-requests: write`.
- Detect major releases via semantic-release's own log line ("complete:
  major release" / "release type is major") instead of grepping for the
  literal "BREAKING CHANGE" string. The previous check missed the `feat!:`
  and `fix!:` shorthand, which produces a major bump without emitting the
  footer keyword. Banner now fires correctly for both forms.
- Drop the `edited` PR trigger. It re-ran the full workflow on every PR
  title/body edit despite the workflow only validating commit-range
  contents, not PR metadata. `synchronize` already re-runs on every new
  commit push, which is the only event that can change what we lint.

Refs YPE-2398

Co-Authored-By: Craft Agent <agents-noreply@craft.do>

* fix(ci): make semantic-release dry-run actually compute the next version, expand commit examples

- semantic-release was logging "configured to only run on main" and bailing
  on PR runs because HEAD is `refs/pull/N/merge`, which isn't in the
  `branches` allowlist. The previous `--branches` override was the wrong
  knob: that controls _which_ branch can release, not _which_ branch
  semantic-release thinks it's on. Now we point a local branch at the PR
  merge commit using the base ref name and let semantic-release run as if
  the PR had already merged, which is exactly the preview we want.
- Address review feedback on CONTRIBUTING.md: add a fuller Conventional
  Commits section with type list, version-bump table, six worked examples
  (feat / fix / docs / refactor / chore / breaking change with footer),
  and a note about imperative mood and scopes. Aimed at coding agents and
  humans who haven't internalized the spec.

Refs YPE-2398

Co-Authored-By: Craft Agent <agents-noreply@craft.do>

* fix(ci): strip GitHub Actions env vars so semantic-release dry-run detects the right branch

Previous fix moved git HEAD to a local branch named after the PR base ref,
but semantic-release never looked at git — it relies on env-ci, which
reads GITHUB_ACTIONS + GITHUB_REF + GITHUB_EVENT_NAME and reports the
branch as `refs/pull/N/merge` on PR events. That ref never matches the
configured `branches: ["main"]` allowlist, so the analyzer bails with
"triggered on the branch refs/pull/N/merge ... won't be published"
before computing a version. The --no-ci flag bypasses the CI auth check,
not the env-ci branch detection.

Wrap the semantic-release invocation in `env -u ...` to unset the
GitHub Actions env vars that signal "PR in CI". env-ci then falls back
to git-based detection and sees us on `main` (because of the local
checkout in the previous step), so the analyzer runs end-to-end and the
PR comment shows the real next version.

GITHUB_TOKEN is preserved so the @semantic-release/github plugin's
verifyConditions step still passes.

Refs YPE-2398

Co-Authored-By: Craft Agent <agents-noreply@craft.do>

* docs: annotate commit examples with version bumps and call out squash-merge behavior

Two pieces of contributor feedback on CONTRIBUTING.md:

- Each example now shows the bump it would trigger (MINOR / PATCH /
  NO RELEASE / MAJOR) with concrete before-and-after versions, so
  contributors and agents can see the consequence at a glance.
- Add an explicit callout that this repo squash-merges and that the
  squash commit subject — seeded from the PR title — is what
  semantic-release reads on `main`. Also state that the entire commit
  history back to the last tag is scanned and the highest bump wins.
  This prevents the "all my commits were `feat` but the PR was titled
  `chore: ...` and no release happened" trap.

Refs YPE-2398

Co-Authored-By: Craft Agent <agents-noreply@craft.do>

* refactor(ci): simplify semantic-release dry-run with --branches '**' --no-ci

Replace the env-var stripping + local-branch-rename dance with the
direct CLI override: `--branches '**' --no-ci`. `--branches '**'`
loosens the analyzer's branch allowlist for this invocation only (the
`.releaserc.json` config is untouched, so real releases are still
locked to `main`), and `--no-ci` bypasses the refuse-on-PR check.
Same dry-run output, ~10 fewer lines, no GITHUB_* env juggling.

Refs YPE-2398

Co-Authored-By: Craft Agent <agents-noreply@craft.do>

* fix(ci): scope semantic-release dry-run --branches to the PR head ref only

`--branches '**'` expanded against every branch in the repo (~13) and
tripped semantic-release's max-3-release-branches validation:
ERELEASEBRANCHES "The release branches are invalid". Limit the override
to a single entry — the PR head branch — which is what env-ci already
detects us on. That keeps the allowlist exactly one branch wide, well
under the limit, and aligned with the detected branch so the analyzer
runs end-to-end.

The file config in `.releaserc.json` is still untouched, so real
releases continue to ship only from `main`.

Refs YPE-2398

Co-Authored-By: Craft Agent <agents-noreply@craft.do>

* fix(ci): unset GITHUB_ACTIONS for semantic-release dry-run (canonical workaround)
* **ci:** bump inference, which is all that matters for the
preview. The actual release on `main` still uses the full plugin list
from .releaserc.json (unchanged).

Refs YPE-2398

Co-Authored-By: Craft Agent <agents-noreply@craft.do>

* fix(ci): preserve conventionalcommits preset in dry-run by filtering plugins in place

Previous commit dropped @semantic-release/git's verifyConditions noise
by passing --plugins on the CLI, but that override forfeited the inline
plugin configs from .releaserc.json — most importantly the
`preset: conventionalcommits` on commit-analyzer and
release-notes-generator. The preview then ran against the angular
preset default, which differs from what the real release on `main` uses.

Filter .releaserc.json in place with a short node script instead,
keeping only commit-analyzer and release-notes-generator WITH their
original inline configs. The dry-run now uses the exact same semver-
inference rules as the real release, just without the
verifyConditions-heavy plugins (git, github, changelog, exec) that
neither contribute to version calculation nor work cleanly under the
read-only PR-event GITHUB_TOKEN.

The CI working tree is throwaway, so the in-place rewrite has no
persistence concern. The committed .releaserc.json on `main` is
untouched.

Refs YPE-2398

Co-Authored-By: Craft Agent <agents-noreply@craft.do>

* fix(ci): guard checkout for fork PRs and simplify no-bump preview

Two follow-ups from review on the dry-run-detached-head fix:

- Fall back to `git checkout -B "$HEAD_REF" HEAD` when origin/$HEAD_REF
  doesn't exist (fork PRs). origin is the base repo, so origin/<fork-
  branch> isn't there; without the fallback the checkout silently fails
  and HEAD stays detached. Internal PRs hit the first form and never
  reach the fallback.

- Drop the redundant arrow in the no-bump comment headline. CURRENT and
  NEXT are the same value in that case, so "v5.2.2 -> v5.2.2 (no bump)"
  was just noise; the headline now reads "v5.2.2 (no bump)".

Refs YPE-2398

* fix(ci): replace semantic-release dry-run with direct analyzer call

The previous `semantic-release --dry-run` approach silently failed on
every PR. Even after the detached-HEAD branch-detection fix and the
plugin filter, semantic-release's core `verifyAuth` step runs
`git push --dry-run` to test push permission. The `pull_request`-event
`GITHUB_TOKEN` has `contents: read` only, so the push test fails with
EGITNOPERMISSION and the lifecycle aborts before `analyzeCommits`
executes. The workflow then exits with NEXT empty, NO_BUMP=1,
IS_MAJOR=0 — the comment says "no bump" when the actual answer might
be a major-version release. `--no-ci` skips the CI env check, not the
auth verification; there is no flag to disable the auth check.

Drop the dry-run entirely. Call `@semantic-release/commit-analyzer`
directly from `scripts/preview-release.mjs`. The script:

- Reads the commit-analyzer plugin config from `.releaserc.json` so
  the preview applies the same preset (conventionalcommits) and
  release rules the production release uses on `main`.
- Collects commits in `base..head` via `git log` and feeds them to
  `analyzeCommits()`.
- Computes the next version with `semver.inc(current, releaseType)`.
- Prints JSON `{current, next, release_type, is_major, commit_count}`.
- Routes the analyzer's signale-shaped log to stderr (separate from
  the stdout JSON) so the workflow can capture and surface per-commit
  classification in the PR comment.

The workflow step shrinks from ~100 lines of branch-detection +
plugin-filter + env-var workarounds to ~30 lines of "call the script,
parse the JSON." If the script errors, set -e propagates and the
step fails loudly — no more silent fail-open.

This commit's CI run also serves as a live validation: applied to

### Features

* **release:** manual version-input release, no semantic-release orchestration ([#135](https://github.com/youversion/platform-sdk-swift/issues/135)) ([9918d19](https://github.com/youversion/platform-sdk-swift/commit/9918d1961dc5538ff8d817835db41ffff9462617))


### Bug Fixes

* **ci:** make commit-lint dry-run actually compute the next version (YPE-2398 follow-up) ([#125](https://github.com/youversion/platform-sdk-swift/issues/125)) ([c6ebd45](https://github.com/youversion/platform-sdk-swift/commit/c6ebd455006e7ef0155d83fe88776a7c38f9b47f))
* **ci:** switch release publishing from auto-on-push to manual workflow_dispatch trigger ([#132](https://github.com/youversion/platform-sdk-swift/issues/132)) ([9bd318a](https://github.com/youversion/platform-sdk-swift/commit/9bd318aa4ba002df6d16eaec44afcd002c96cfe7))
* don't display headlines in VotdView ([fe9a6ef](https://github.com/youversion/platform-sdk-swift/commit/fe9a6ef18e609baa6620b1752ab3921568ad92a7))
* Handle BibleReference verse cases in display title, and enforce verseEnd invariant ([cbec1c1](https://github.com/youversion/platform-sdk-swift/commit/cbec1c1c656a2c8c8038e2fc72f545132c631472))
* support system font families in Bible text ([1ada5a2](https://github.com/youversion/platform-sdk-swift/commit/1ada5a20fffe5f180ca3361c2d3e615f7293f9d1))


### Continuous Integration

* replace Husky commit-msg hook with CI commit-lint + release preview ([#117](https://github.com/youversion/platform-sdk-swift/issues/117)) ([1d21411](https://github.com/youversion/platform-sdk-swift/commit/1d214119f6e4792d6c49607f4d37d425df1e20d4)), closes [#1886](https://github.com/youversion/platform-sdk-swift/issues/1886) [#1937](https://github.com/youversion/platform-sdk-swift/issues/1937)

## [5.2.3](https://github.com/youversion/platform-sdk-swift/compare/5.2.2...5.2.3) (2026-05-18)


### Bug Fixes

* **ci:** switch release publishing from auto-on-push to manual `workflow_dispatch` trigger. The Release workflow no longer fires on every merge to `main`; cut releases on demand from the Actions tab (or `gh workflow run release.yml`). See [RELEASING.md](./RELEASING.md).


### Continuous Integration

* replace Husky commit-msg hook with CI commit-lint + release preview ([#117](https://github.com/youversion/platform-sdk-swift/issues/117)) ([1d21411](https://github.com/youversion/platform-sdk-swift/commit/1d214119f6e4792d6c49607f4d37d425df1e20d4))

## [5.2.2](https://github.com/youversion/platform-sdk-swift/compare/5.2.1...5.2.2) (2026-05-15)


### Bug Fixes

* BibleReaderViewModel created on every render ([#122](https://github.com/youversion/platform-sdk-swift/issues/122)) ([8dad856](https://github.com/youversion/platform-sdk-swift/commit/8dad8567eca81ef94d78ee1376a05903178fd76b))

## [5.2.1](https://github.com/youversion/platform-sdk-swift/compare/5.2.0...5.2.1) (2026-05-11)


### Bug Fixes

* normalize bookUSFM case in overlaps/contains and fix chapter-only USFM parsing ([52b9bf5](https://github.com/youversion/platform-sdk-swift/commit/52b9bf5b6b8bfe2b68ed888a5c4b6268eb7233bf))

## [5.2.0](https://github.com/youversion/platform-sdk-swift/compare/5.1.1...5.2.0) (2026-05-08)


### Features

* **reader:** limit versions by language and version id ([#101](https://github.com/youversion/platform-sdk-swift/issues/101)) ([979f5ac](https://github.com/youversion/platform-sdk-swift/commit/979f5ace1e4243bcf840b49f3e426154cd828ea0))

## [5.1.1](https://github.com/youversion/platform-sdk-swift/compare/5.1.0...5.1.1) (2026-05-08)


### Bug Fixes

* **ci:** make pod publish resumable after partial trunk failure ([#112](https://github.com/youversion/platform-sdk-swift/issues/112)) ([77c45d0](https://github.com/youversion/platform-sdk-swift/commit/77c45d0430aab952e35c5840c9c1413111e1b934))

## [5.1.0](https://github.com/youversion/platform-sdk-swift/compare/5.0.0...5.1.0) (2026-05-07)


### Features

* add x-yvp-sdk header reporting SDK version on configured requests ([#103](https://github.com/youversion/platform-sdk-swift/issues/103)) ([2cd621a](https://github.com/youversion/platform-sdk-swift/commit/2cd621a946e091daf832c583906860b812b73293))


### Bug Fixes

* **ci:** fix release script reset stale origin for YPE-2293  ([#105](https://github.com/youversion/platform-sdk-swift/issues/105)) ([1db2e3a](https://github.com/youversion/platform-sdk-swift/commit/1db2e3a76fdd81200c5b7f599a1b0bef4e109ee4)), closes [#1](https://github.com/youversion/platform-sdk-swift/issues/1)
* **ci:** keep release tag on main so semantic-release can find it on next run.  ([#110](https://github.com/youversion/platform-sdk-swift/issues/110)) ([da7b8be](https://github.com/youversion/platform-sdk-swift/commit/da7b8bebec1b72fe82e821e15bad8c87dd76bb8f))
* pluralize versionList.statisticsFormat in all locales ([db0eac4](https://github.com/youversion/platform-sdk-swift/commit/db0eac4e21302c637b525a1751070f8836fa8ec3))

## [5.1.0](https://github.com/youversion/platform-sdk-swift/compare/5.0.0...5.1.0) (2026-05-06)


### Features

* add x-yvp-sdk header reporting SDK version on configured requests ([#103](https://github.com/youversion/platform-sdk-swift/issues/103)) ([2cd621a](https://github.com/youversion/platform-sdk-swift/commit/2cd621a946e091daf832c583906860b812b73293))


### Bug Fixes

* **ci:** fix release script reset stale origin for YPE-2293  ([#105](https://github.com/youversion/platform-sdk-swift/issues/105)) ([1db2e3a](https://github.com/youversion/platform-sdk-swift/commit/1db2e3a76fdd81200c5b7f599a1b0bef4e109ee4)), closes [#1](https://github.com/youversion/platform-sdk-swift/issues/1)
* pluralize versionList.statisticsFormat in all locales ([db0eac4](https://github.com/youversion/platform-sdk-swift/commit/db0eac4e21302c637b525a1751070f8836fa8ec3))

## [5.1.0](https://github.com/youversion/platform-sdk-swift/compare/5.0.0...5.1.0) (2026-05-06)


### Features

* add x-yvp-sdk header reporting SDK version on configured requests ([#103](https://github.com/youversion/platform-sdk-swift/issues/103)) ([2cd621a](https://github.com/youversion/platform-sdk-swift/commit/2cd621a946e091daf832c583906860b812b73293))


### Bug Fixes

* **ci:** fix release script reset stale origin for YPE-2293  ([#105](https://github.com/youversion/platform-sdk-swift/issues/105)) ([1db2e3a](https://github.com/youversion/platform-sdk-swift/commit/1db2e3a76fdd81200c5b7f599a1b0bef4e109ee4)), closes [#1](https://github.com/youversion/platform-sdk-swift/issues/1)
* pluralize versionList.statisticsFormat in all locales ([db0eac4](https://github.com/youversion/platform-sdk-swift/commit/db0eac4e21302c637b525a1751070f8836fa8ec3))

## [5.1.0](https://github.com/youversion/platform-sdk-swift/compare/5.0.0...5.1.0) (2026-05-06)


### Features

* add x-yvp-sdk header reporting SDK version on configured requests ([#103](https://github.com/youversion/platform-sdk-swift/issues/103)) ([2cd621a](https://github.com/youversion/platform-sdk-swift/commit/2cd621a946e091daf832c583906860b812b73293))


### Bug Fixes

* **ci:** fix release script reset stale origin for YPE-2293  ([#105](https://github.com/youversion/platform-sdk-swift/issues/105)) ([1db2e3a](https://github.com/youversion/platform-sdk-swift/commit/1db2e3a76fdd81200c5b7f599a1b0bef4e109ee4)), closes [#1](https://github.com/youversion/platform-sdk-swift/issues/1)
* pluralize versionList.statisticsFormat in all locales ([db0eac4](https://github.com/youversion/platform-sdk-swift/commit/db0eac4e21302c637b525a1751070f8836fa8ec3))

## [5.1.0](https://github.com/youversion/platform-sdk-swift/compare/5.0.0...5.1.0) (2026-05-06)


### Features

* add x-yvp-sdk header reporting SDK version on configured requests ([#103](https://github.com/youversion/platform-sdk-swift/issues/103)) ([2cd621a](https://github.com/youversion/platform-sdk-swift/commit/2cd621a946e091daf832c583906860b812b73293))


### Bug Fixes

* pluralize versionList.statisticsFormat in all locales ([db0eac4](https://github.com/youversion/platform-sdk-swift/commit/db0eac4e21302c637b525a1751070f8836fa8ec3))

## [5.1.0](https://github.com/youversion/platform-sdk-swift/compare/5.0.0...5.1.0) (2026-05-06)


### Features

* add x-yvp-sdk header reporting SDK version on configured requests ([#103](https://github.com/youversion/platform-sdk-swift/issues/103)) ([2cd621a](https://github.com/youversion/platform-sdk-swift/commit/2cd621a946e091daf832c583906860b812b73293))


### Bug Fixes

* pluralize versionList.statisticsFormat in all locales ([db0eac4](https://github.com/youversion/platform-sdk-swift/commit/db0eac4e21302c637b525a1751070f8836fa8ec3))

## [4.10.0](https://github.com/youversion/platform-sdk-swift/compare/4.9.2...4.10.0) (2026-05-06)


### Features

* add x-yvp-sdk header reporting SDK version on configured requests ([#103](https://github.com/youversion/platform-sdk-swift/issues/103)) ([2cd621a](https://github.com/youversion/platform-sdk-swift/commit/2cd621a946e091daf832c583906860b812b73293))

## [5.0.0](https://github.com/youversion/platform-sdk-swift/compare/4.9.1...5.0.0) (2026-05-01)


### ⚠ BREAKING CHANGES

* BibleVersionAPIClient, BibleVersionCaching, and VersionClient have
  been removed from the public API. BibleVersionRepositoryProtocol now requires
  downloadedVersionIds. Callers that implemented this protocol or depended on those
  types must update accordingly.

These classes were never intended to be public, and were not documented, and are unlikely to have been used by anyone, but regardless this is strictly speaking a breaking change.
- class ChapterDiskCache has been removed
- class ChapterDownloadCache has been removed
- class VersionClient has been removed
- class VersionDiskCache has been removed
- class VersionDownloadCache has been removed
- class VersionMemoryCache has been removed
- constructor BibleVersionRepository.init(apiClient:memoryCache:diskCache:downloadCache:) has been removed
- protocol BibleVersionAPIClient has been removed
- protocol BibleVersionCaching has been removed
- var BibleVersionRepositoryProtocol.downloadedVersionIds has been added as a protocol requirement

* chore: remove unnecessary MainActor decoration, and improve an indent

* test: check before and after various changes are performed

* fix!: remove Observable from BibleVersionRepository and ObservableObject from BibleChapterRepository; they were not truly functional conformances anyway

* fix!: remove ObservableObject from BibleHighlightsViewModel; it wasn't ever functional anyway

* chore: continue previous change to BibleHighlightsViewModel

  YouVersionPlatformCore: 2 breaking changes
    - typealias BibleHighlightsViewModel.ObjectWillChangePublisher has been removed
    - class BibleHighlightsViewModel has removed conformance to ObservableObject

* chore: tidy, including changing parameter naming for internal functions

* chore: tidy, add internal protocol for more standard dependency injection

* test: use more standard injection mechanism, and rename to BibleVersionAPIRequestCounter

### Bug Fixes

* reader chrome hides/shows on scroll ([#96](https://github.com/youversion/platform-sdk-swift/issues/96)) ([f467a9b](https://github.com/youversion/platform-sdk-swift/commit/f467a9b692d950848c7feae80cadb51f1f5c42df))


### Code Refactoring

* SwiftUI idioms, naming guidelines ([#90](https://github.com/youversion/platform-sdk-swift/issues/90)) ([2935348](https://github.com/youversion/platform-sdk-swift/commit/293534854c0402e6e4fd6fea2298a934e8aa5a45)), closes [#87](https://github.com/youversion/platform-sdk-swift/issues/87)

## [4.9.1](https://github.com/youversion/platform-sdk-swift/compare/4.9.0...4.9.1) (2026-04-30)


### Bug Fixes

* follow device's dark/light color scheme inside BibleCardView's sheets ([9a101a7](https://github.com/youversion/platform-sdk-swift/commit/9a101a75f9a7d8d0eface0de4db52a3404cf1552))

## [4.9.0](https://github.com/youversion/platform-sdk-swift/compare/4.8.0...4.9.0) (2026-04-22)


### Features

* add (optional) version picking feature to BibleCard ([#84](https://github.com/youversion/platform-sdk-swift/issues/84)) ([656036d](https://github.com/youversion/platform-sdk-swift/commit/656036de69282a0d9981909cf61581103d6a45cc)), closes [#77](https://github.com/youversion/platform-sdk-swift/issues/77)

## [4.8.0](https://github.com/youversion/platform-sdk-swift/compare/4.7.0...4.8.0) (2026-04-20)


### Features

* make all animations aware of reduce motion setting and add corresponding lint rule ([967874f](https://github.com/youversion/platform-sdk-swift/commit/967874f676ae2db021d5e73ba5e5f5c150a44fab))

## [4.7.0](https://github.com/youversion/platform-sdk-swift/compare/4.6.0...4.7.0) (2026-04-20)


### Features

* update sample app to not use deprecated members ([bc5572b](https://github.com/youversion/platform-sdk-swift/commit/bc5572ba77ce0426386b5f5aa2792336b46b08a8))

## [4.6.0](https://github.com/youversion/platform-sdk-swift/compare/4.5.0...4.6.0) (2026-04-20)


### Features

* **reader:** improve verse actions animation and respect accessibility Reduce Motion setting ([#76](https://github.com/youversion/platform-sdk-swift/issues/76)) ([1e63e1e](https://github.com/youversion/platform-sdk-swift/commit/1e63e1e949db40c4e004ad50e1deb295f19ef418))

## [4.5.0](https://github.com/youversion/platform-sdk-swift/compare/4.4.0...4.5.0) (2026-04-17)


### Features

* **reader, ui:** make verse selection underline style configurable ([#69](https://github.com/youversion/platform-sdk-swift/issues/69)) ([7dd27bb](https://github.com/youversion/platform-sdk-swift/commit/7dd27bb33b25851fa1bb21031f489548d12452b4))

## [4.4.0](https://github.com/youversion/platform-sdk-swift/compare/4.3.0...4.4.0) (2026-04-16)


### Features

* **logging:** introduce YouVersionPlatformLogger to silence SDK console spam ([#70](https://github.com/youversion/platform-sdk-swift/issues/70)) ([06a794a](https://github.com/youversion/platform-sdk-swift/commit/06a794a895e3390643f3c6721298142b4ef30a9c))

## [4.3.0](https://github.com/youversion/platform-sdk-swift/compare/4.2.0...4.3.0) (2026-04-13)


### Features

* **reader:** add ability for clients to override behavior when user taps verse ([#67](https://github.com/youversion/platform-sdk-swift/issues/67)) ([6d0dd75](https://github.com/youversion/platform-sdk-swift/commit/6d0dd75177e189b4e2a752cfa789cf620d14958b))

## [4.2.0](https://github.com/youversion/platform-sdk-swift/compare/4.1.0...4.2.0) (2026-03-23)


### Features

* update Bible App logo ([a197689](https://github.com/youversion/platform-sdk-swift/commit/a1976896097754c43d56632d4c172d4d2bc0ca2d))

## [4.1.0](https://github.com/youversion/platform-sdk-swift/compare/4.0.5...4.1.0) (2026-03-12)


### Features

* support tvOS (except BibleReader) ([c2396fe](https://github.com/youversion/platform-sdk-swift/commit/c2396fe054b4545191473fa321b350fbb1adf481))

## [4.0.5](https://github.com/youversion/platform-sdk-swift/compare/4.0.4...4.0.5) (2026-03-12)


### Features

* change default BibleCard font to "STIX Two Text" ([1c514b0](https://github.com/youversion/platform-sdk-swift/commit/1c514b0f8c234ff4cfe6929347505c90f5533ee9))


### Bug Fixes

* size the footnote marker differently due to change in iOS 26.3.1 ([f1d1095](https://github.com/youversion/platform-sdk-swift/commit/f1d10956ef50b1734d2f71839b58c4980b498b9d))

## [4.0.4](https://github.com/youversion/platform-sdk-swift/compare/4.0.3...4.0.4) (2026-03-03)


### Bug Fixes

* adjust max-fields pageSize constant from 5 to 3 ([ec66388](https://github.com/youversion/platform-sdk-swift/commit/ec66388648c2ebea40d2f7b00253e2acea64385d))

## [4.0.3](https://github.com/youversion/platform-sdk-swift/compare/4.0.2...4.0.3) (2026-03-03)


### Bug Fixes

* move more localizable strings out of the code ([a941baa](https://github.com/youversion/platform-sdk-swift/commit/a941baa10ed200a44212726352b46a3da3dcaad5))

## [4.0.2](https://github.com/youversion/platform-sdk-swift/compare/4.0.1...4.0.2) (2026-03-02)


### Bug Fixes

* add Cancel button, and remove divider line below Chapters buttons ([3fcb552](https://github.com/youversion/platform-sdk-swift/commit/3fcb55213b51db9da4f1755bc0799ab139445bad))

## [4.0.1](https://github.com/youversion/platform-sdk-swift/compare/4.0.0...4.0.1) (2026-02-27)


### Bug Fixes

* adjust typography ([beebed6](https://github.com/youversion/platform-sdk-swift/commit/beebed675e58ffa9c8cc96027a9beb7361661e88))

## [4.0.0](https://github.com/youversion/platform-sdk-swift/compare/3.1.0...4.0.0) (2026-02-26)


### ⚠ BREAKING CHANGES

* renames BibleWidgetView to BibleCardView.

### Miscellaneous Chores

* rename BibleWidgetView to BibleCardView ([2d201a7](https://github.com/youversion/platform-sdk-swift/commit/2d201a7d7e066c10b171b3e7ec3b4adb42e5a984))

## [3.1.0](https://github.com/youversion/platform-sdk-swift/compare/3.0.0...3.1.0) (2026-02-25)


### Features

* also add highlight color underneath the verse labels ([ae69fea](https://github.com/youversion/platform-sdk-swift/commit/ae69fead51c2f88f619d5f6b50c3203b4110e0d7))

## [3.0.0](https://github.com/youversion/platform-sdk-swift/compare/2.0.5...3.0.0) (2026-02-25)


### ⚠ BREAKING CHANGES

* The onVerseTap callback of BibleTextView has an additional parameter: footnoteId. This allows the code to understand which footnote has been tapped, of possibly-multiple footnotes. That ID will match the id field of one of the items in the footnote list parameter.

### Features

* support Intro sections ([1577c74](https://github.com/youversion/platform-sdk-swift/commit/1577c744f25a18b10ac6163fbb084a23c334978d))

## [2.0.5](https://github.com/youversion/platform-sdk-swift/compare/2.0.4...2.0.5) (2026-02-24)


### Bug Fixes

* don't render headlines when they're at the end of a passage ([53f3158](https://github.com/youversion/platform-sdk-swift/commit/53f3158b9bcd49c3d2150dcd82e69bd42fa5461a))

## [2.0.4](https://github.com/youversion/platform-sdk-swift/compare/2.0.3...2.0.4) (2026-02-13)


### Bug Fixes

* BibleTextNode whitespace parsing ([63c6fad](https://github.com/youversion/platform-sdk-swift/commit/63c6fad4531fdf1ee8caac4538bf08ae83622842))

## [2.0.3](https://github.com/youversion/platform-sdk-swift/compare/2.0.2...2.0.3) (2026-02-13)


### Bug Fixes

* override font in the footnote text in the footnotesView also ([7a0bcd7](https://github.com/youversion/platform-sdk-swift/commit/7a0bcd753449f88b21c6c4f394131ad96cc0e7ac))

## [2.0.2](https://github.com/youversion/platform-sdk-swift/compare/2.0.1...2.0.2) (2026-02-13)


### Bug Fixes

* use BSB (3034) consistently as the default/preview Bible version ([62ee22a](https://github.com/youversion/platform-sdk-swift/commit/62ee22acbf13f82cdc622fc8b4af36a6135b8254))

## [2.0.1](https://github.com/youversion/platform-sdk-swift/compare/2.0.0...2.0.1) (2026-02-13)


### Bug Fixes

* adjust font family and size in footnotes popup ([2077641](https://github.com/youversion/platform-sdk-swift/commit/20776418c45985e701f4fd62c3ad570feaa387da))

## [2.0.0](https://github.com/youversion/platform-sdk-swift/compare/1.0.1...2.0.0) (2026-01-26)


### ⚠ BREAKING CHANGES

* the LanguageOverview struct's members now are all optional.

Access them now with the normal SwiftUI optional-chaining logic.
Reasoning: when you send the "fields[]" parameter to the UI, it will omit whatever fields weren't requested.

### Performance Improvements

* optimizes API calls getting the lists of Bible versions and language data ([0cb6579](https://github.com/youversion/platform-sdk-swift/commit/0cb6579628da903530ee668a0b2508ba67a9b422))

## [1.0.1](https://github.com/youversion/platform-sdk-swift/compare/1.0.0...1.0.1) (2025-12-22)


### Bug Fixes

* correct colors on the BibleReaderLanguagesView segmented picker ([91c770e](https://github.com/youversion/platform-sdk-swift/commit/91c770ea5c9f8de892673e10fcd7beab486cd7be))

## [1.0.0](https://github.com/youversion/platform-sdk-swift/compare/0.5.1...1.0.0) (2025-12-15)


### ⚠ BREAKING CHANGES

* remove outdated VersionView.swift and ship 1.0 (#28)

### Features

* remove outdated VersionView.swift and ship 1.0 ([#28](https://github.com/youversion/platform-sdk-swift/issues/28)) ([27674b2](https://github.com/youversion/platform-sdk-swift/commit/27674b21e28bbc4da50b206ea152e234cec4792c))

## [0.5.1](https://github.com/youversion/platform-sdk-swift/compare/0.5.0...0.5.1) (2025-12-09)


### Bug Fixes

* **reader:** adjust the Footnote marker image's size to match the font ([4693d37](https://github.com/youversion/platform-sdk-swift/commit/4693d3765939d3de079c7f96684e9e29c32d352c))

# [0.5.0](https://github.com/youversion/platform-sdk-swift/compare/0.4.0...0.5.0) (2025-12-08)


### Features

* **ui:** add footnoteImage option ([f8c91d8](https://github.com/youversion/platform-sdk-swift/commit/f8c91d859051a1d0c8766e5bc5513b95ef1c8709))

# [0.4.0](https://github.com/youversion/platform-sdk-swift/compare/0.3.0...0.4.0) (2025-12-08)


### Features

* **ui:** update Bible App logotype ([2bb116a](https://github.com/youversion/platform-sdk-swift/commit/2bb116abbed26c1f17af89df44983e781cb3dab0))

# [0.3.0](https://github.com/youversion/platform-sdk-swift/compare/0.2.0...0.3.0) (2025-12-05)


### Features

* **reader:** save and load remaining user settings e.g. fontFamily ([5078781](https://github.com/youversion/platform-sdk-swift/commit/50787818a89315db42a09c011c1251df03e492aa))

# [0.2.0](https://github.com/youversion/platform-sdk-swift/compare/0.1.1...0.2.0) (2025-12-03)


### Features

* **core:** use next_page_tokens to fetch all bibles and languages ([bba1b7e](https://github.com/youversion/platform-sdk-swift/commit/bba1b7e09951d663e7ab1859094a550f59a2a0e8))

## [0.1.1](https://github.com/youversion/platform-sdk-swift/compare/0.1.0...0.1.1) (2025-11-17)


### Bug Fixes

* **example:** add link to platform ([#11](https://github.com/youversion/platform-sdk-swift/issues/11)) ([6f8c5a0](https://github.com/youversion/platform-sdk-swift/commit/6f8c5a0c1914f99e93f19a3ae08c9204b9bc30c0))

This project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
