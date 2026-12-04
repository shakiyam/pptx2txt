# TODO

- TODO#1 Replace mypy with ty once ty 1.1.0 or later is installable under the `exclude-newer` cutoff in `[tool.uv]`: in `pyproject.toml`, swap `mypy` for `ty` in the `dev` extra, delete `[tool.mypy]`, and run `make update_uv_lock`; replace the `mypy` Make target with a `ty` target in alphabetical position (drop the `.mypy_cache` mkdir, since ty keeps no cache in the project) and update `all` and its help text; rename the `mypy` job and its `needs` entry in `.github/workflows/ci.yml`; remove `.mypy_cache` from `.gitignore`; update the mypy mentions in AGENTS.md. Verify with `make all` and by confirming `make ty` fails on a deliberately mistyped file in a scratch copy

Next ID: TODO#2
