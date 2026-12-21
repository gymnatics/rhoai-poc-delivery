# Templates

- `PRD.md`: PRD skeleton (Phase 1). The canonical copy lives in `~/.claude/plans/demos/<name>/` and is symlinked into
  the demo repo (gitignored).
- `run-sheet.html`, `talk-tracks.md`: presenter run sheet and 5/15/45-minute talk tracks (Phase 5).

The demo repo skeleton and the storyboard format are no longer kept here. They live in the template repo
`github.com/gymnatics/rhoai-demo-template` (create with `gh repo create gymnatics/<name> --public --template
gymnatics/rhoai-demo-template --clone`) and the kit's `schema/storyboard.schema.json`
(`github.com/gymnatics/rhoai-demo-kit`), both tested in CI. That way there is one copy of each.
