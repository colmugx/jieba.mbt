# Repository Guidelines

## Project Structure & Module Organization

This is a MoonBit workspace for a native Chinese word segmenter.

- `src/` is the public `colmugx/jieba` package. Keep stable API types and methods here.
- `src/internal/core/` contains platform-independent trie, DAG, dynamic programming, HMM, and Viterbi logic.
- `src/internal/adaptor/` owns embedded dictionary and HMM data. Add future storage or platform integrations at this boundary.
- `examples/search/` is an executable workspace module demonstrating search-oriented usage.
- `README.mbt.md` contains documentation; `README.md` is its symlink.
- `pkg.generated.mbti` files are generated public-interface summaries and should be reviewed after API changes.

Each directory containing `moon.pkg` is a package. MoonBit files within one package share a namespace; file names are organizational, not module boundaries.

## Build, Test, and Development Commands

- `moon check` quickly type-checks the workspace; the pre-commit hook runs this.
- `moon build --target native` builds the library and example for the native backend.
- `moon test` runs all black-box and white-box tests.
- `moon test src/jieba_test.mbt --filter "public *"` runs a focused test selection.
- `moon run examples/search --target native` runs the search example. `js` and `wasm-gc` are also supported.
- `moon coverage analyze` reports untested code.
- `moon info && moon fmt` regenerates interfaces and formats all MoonBit sources; run this before submitting.

Enable repository hooks with `git config core.hooksPath .githooks`.

## Coding Style & Naming Conventions

Use `moon fmt`; do not hand-align formatting. Separate top-level declarations with `///|`. Prefer small, cohesive files and keep implementation details under `internal/`. Use lowercase `snake_case` for functions and variables, and `UpperCamelCase` for types and enum constructors. Put deprecated declarations in `deprecated.mbt` within the relevant package.

## Testing Guidelines

Name black-box tests `*_test.mbt` and white-box tests `*_wbtest.mbt`. Prefer public-API tests; use white-box tests only for private algorithm details. Give tests behavioral names such as `test "HMM discovers unknown words"`. Use `assert_eq` or `assert_true` for stable results. For structured snapshots, derive `Debug`, use `debug_inspect`, and update intentional output changes with `moon test --update`.

## Commit & Pull Request Guidelines

The repository has no commit history yet, so no established convention exists. Use short imperative subjects, optionally scoped, for example `core: fix search token offsets`. Keep commits focused.

Pull requests should explain behavior changes, identify affected backends, link relevant issues, and include the commands run. Review `.mbti` diffs explicitly; unexpected interface changes should be removed. Screenshots are unnecessary unless documentation rendering changes.
