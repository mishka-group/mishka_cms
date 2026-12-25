# Decisions

An ADR here is one decision in one file, made from [adr-template.md](adr-template.md) with every heading filled. 0001 is older than
the template and has only its context, decision and consequences.

- Files are numbered in order: `0001-slug.md`. Take the highest number and add one.
- Write one only when all three are true: it is hard to reverse, it surprises a reader without its context, and there was
  a real choice.
- A decision that changes gets a new ADR; the old one says which one replaced it.
- **Look both ways before a commit**: does this change need an ADR, and does it make an old one untrue? Search `docs/adr/` for
  what you change. When the decision changed, write a new ADR; when only a fact in it is wrong, correct it there and say what was
  wrong.
- It gets its line here in the same commit; `test/mishka_cms/agent_files_test.exs` fails on one that is missing and
  on a number used twice.

| Number | Decision | Status |
|---|---|---|
| [0001](0001-error-pages-one-boundary.md) | An error page is drawn inside one boundary | accepted |
