# Contributing
1. Branch from `main`; one logical change per PR.
2. Run `pre-commit run -a` and `make test`.
3. Terraform changes: include the plan summary in the PR; Conftest must pass.
4. Architecture changes: add an ADR in `docs/adr/`.
5. Never commit `*.tfvars`, keys or real data.
