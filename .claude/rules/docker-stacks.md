# Docker stacks: one checkout at a time

Every checkout of this repository (the main one, each worktree under `.claude/worktrees/`, another clone) uses the same Compose project names (`app_dev`, `app_test`), host ports and test subnet. A stack started from a second checkout replaces the first one's containers: an integration run in another clone once recreated and then removed the test db and Redis in the middle of an E2E run here, and every register answered 500.

- **Only the main checkout starts Docker stacks** (`docker-compose.dev.yml`, `docker-compose.test.yml`, `./run_tests.sh integration`, `npm run test:e2e`, `./ci-local.sh` without `--quick`, the smokes). A worktree runs `./ci-local.sh --quick` and hands the Docker checks back.
- **A suite that fails oddly:** before blaming the code, see which checkout started the containers: `docker events --filter type=container --format '{{index .Actor.Attributes "com.docker.compose.project.working_dir"}}'`. Leave another checkout's stack alone.
