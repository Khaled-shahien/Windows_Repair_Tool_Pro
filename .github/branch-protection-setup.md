# Branch Protection Setup

Apply these settings manually on GitHub.

## For `main` branch

Settings -> Branches -> Add rule -> Branch name: `main`

- [x] Require a pull request before merging
- [x] Require approvals: 1
- [x] Require status checks to pass before merging
  - Required checks: `Test and build exe`
- [x] Require branches to be up to date before merging
- [x] Do not allow bypassing the above settings
