<!-- Send this to the `dev` branch. `main` holds releases, and a script writes `dist`. -->

## What changes for a user, and why

<!-- One to three sentences. Add "Closes #123" if there is an issue. -->

## Who wrote it

<!-- Name the coding agent and the model, or write "by hand". -->

- [ ] A person has read the whole diff

## Checks

<!-- Paste the last lines of `just check`. Name each check that said SKIP. -->

- [ ] The base branch is `dev`
- [ ] `just check` passes
- [ ] `CHANGELOG.md` says what a user will notice, under `[Unreleased]`

## If you changed a skill

- [ ] Its Iron Laws, Red Flags and tables of excuses are still there
- [ ] Its cases in `evals/<skill>/` cover the new behavior, or I say below why not

<!-- Did you run the evals? Paste the result. You do not have to: they cost money. -->

## If you added a file outside `skills/` that the plugin needs

- [ ] It is on the list in `scripts/build-dist.sh`

## If this makes a page in `docs/` wrong

<!-- Name the page. You do not have to fix it. -->
