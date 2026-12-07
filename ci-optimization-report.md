# CI optimization report

## Checklist

- [x] Read repository guidance, workflows, and their local entry points. Inventory the checks and sample public job timings.
- [x] Gate Build by changed files and remove duplicate feature-branch builds.
- [x] Filter deployment pushes and bound job runtimes while preserving commit-message coverage and deploy behavior.
- [ ] Validate workflows, change detection, and repository commands locally.
- [ ] Record examples, savings, and any owner actions.

## Baseline at `1b417aa`

| Workflow | Triggers | Job and runner | Verification or side effect | Approximate runner time per run |
| --- | --- | --- | --- | --- |
| Build (`build.yml`) | Every push, default `pull_request` activity (`opened`, `synchronize`, `reopened`), manual dispatch | `build`, `ubuntu-22.04` | Deno install, frozen Bun install, full `bun test`, test report upload, `deno task build`, and `static` artifact upload | 23 seconds on a checkout-era run with these steps ([job history](https://github.com/ubiquity/notifications.ubq.fi/actions/runs/41354660405)). |
| Conventional Commits (`conventional-commits.yml`) | Every push | `Conventional Commits`, `ubuntu-latest` | Checks the last commit message in the push event via `ubiquity/action-conventional-commits@master`. A new push has its own commit-message check, including on branches with no PR. | 22–27 seconds across two matching runs ([run 1](https://github.com/ubiquity/notifications.ubq.fi/actions/runs/41354632553), [run 2](https://github.com/ubiquity/notifications.ubq.fi/actions/runs/38306451263)). |
| Cloudflare Deploy (`cloudflare-deploy.yml`) | Push to `development`, manual dispatch | `deploy`, `ubuntu-latest` | Installs Bun and Deno dependencies. Builds and deploys the `static/` assets with Wrangler 4.20.3 when the existing deployment-token condition is met. | 19 seconds for setup and install with build and publish skipped. The public sample has no completed publish. Budget 1–3 runner minutes for a full deployment pending an observed publish ([job history](https://github.com/ubiquity/notifications.ubq.fi/actions/runs/38306451303)). |
| `deploy.yml` / historical Deno Deploy | No file at HEAD. The last Deno workflow, `deno-deploy.yml`, ran on `development` pushes and manual dispatch. | Historical `deploy / Deno Deploy`, Ubuntu | The reusable workflow built and prepared static assets for Deno Deploy. Commit `64d24e1` removed it during the Cloudflare migration documented in README. | Zero current cost. Historical sample failed after 18 seconds ([job history](https://github.com/ubiquity/notifications.ubq.fi/actions/runs/38294198798)). |

The public Actions runs and jobs endpoints were accessible without authentication. Timings use job start and completion timestamps. Newer November runs show different workflow steps from this checkout, so the matching October and November samples above are the baseline. There are no local composite actions, schedules, matrices, or release/publish workflows besides the active Cloudflare deployment. Build calls the package tools and the Deno task that runs `build/esbuild-build.ts` and its two local build plugins. The tests use Bun preloads, shared mocks, and integration-style imports. The checkout's Build workflow runs the full suite and has no separate lint or typecheck step.

## Build rules

- Pull-request events always start Build, including drafts. The `changes` job compares the PR head with its merge base. `development` pushes compare the event's before and after commits to cover the entire push, including deletions and submodule pointer changes. Missing comparison commits or a failed detector trigger full verification. Tag pushes and manual dispatches run full verification directly.
- `build` is skipped for an empty diff or for changes confined to `AGENTS.md`, `README.md`, `ci-optimization-report.md`, and `.github/pull_request_template.md`. Every other path is treated as relevant, including tests, workflows, the detector, toolchain versions, lockfiles, and shared config. Bun's path selector identifies test filenames. It cannot establish the transitive effect of a source edit on this repo's shared preloads, mocks, and tests, so relevant changes run all of `bun test`.
- Build no longer runs on feature-branch pushes. Pull-request updates supersede older runs for the same PR. On `development`, cancellation applies to eligible builds after change detection, so a later docs-only push leaves earlier code verification running. The detector fetches history. Verification uses a shallow checkout and lockfile-keyed Deno and Bun download caches, and still runs the installs, tests, build, and artifact uploads.

## Deployment and commit-message checks

- Cloudflare Deploy filters `development` pushes confined to the four documentation files above and the Build-only detector script. All other changes remain eligible, including workflows, source, static assets, test files, and shared configuration. The ignore list uses exact paths, so hundreds of ignored files cannot fill GitHub's 300-file path-filter window. Manual dispatch always starts the deploy job. The shared concurrency group serializes deploys across refs and lets an in-progress deployment finish. The existing build commands, asset tree, Wrangler version, and credential conditions still apply.
- Conventional Commits still runs on every push, including docs-only, feature branches, and tags. Every pushed head can carry a different message, so the cancellation group includes both ref and SHA. The existing action and check name are retained.
- Timeouts are 3 minutes for `changes`, 5 minutes for Build and Conventional Commits, and 15 minutes for Deploy, with extra headroom for the network and production publish. Checkouts outside `changes` stay shallow, and credential persistence is disabled throughout. Deploy's new caches store dependency downloads. Both workflows still install dependencies and run their existing build commands. No compiled assets or installed `node_modules` are restored.
