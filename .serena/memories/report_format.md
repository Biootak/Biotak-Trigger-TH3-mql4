# Report format (user rule, 2026-12-12)

Source of truth: `C:\Users\Bioootak\.claude\CLAUDE.md:12-19` and this repo's `AGENTS.md`.

- Reply in Persian unless the user writes in English.
- Simple and line-by-line.
- One short idea per line.
- One instruction/step per line.
- No dense tangled paragraphs.
- No long multi-clause sentences.
- Proof only: file, line number, log line, measured number.
- No adjectives (no praise, no emphasis words).
- English only as literal code/screen names.
- Test steps at the end of every report.
- Tables only when the user asks for a table or a comparison.
- A green compile is not proof of unchanged behaviour: name dependents as `file:line` (Touch rule in AGENTS.md).
- Commit when the work is done (gates green + build at zero errors); never end a finished change waiting to be told to commit.
