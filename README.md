# Debugger

Logic puzzle for [dandoesgamedev.github.io](https://dandoesgamedev.github.io/): place conditions on a grid, run the bugs, find the failure, fix it.

Play: https://dandoesgamedev.github.io/debugger.io/ (desktop; the layout clips on phones)

| Need | Where |
|---|---|
| Rules and acceptance tests | `specs/mvp-plan.md` |
| Design summary | `specs/design.md` |
| Decisions (append-only) | `specs/decisions.md` |
| Project rules for agents | `CLAUDE.md` |
| Run tests | `tools/test.sh` |
| Rebuild the web export | `tools/build_web.sh`, then commit `web/` |

The hub card comes from `ddgd.json`; the site is the committed `web/` export, published by the **Check and deploy** workflow.
