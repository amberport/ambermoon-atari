# doc_tables: generated parts of the developer documentation

| Tool | Writes |
|---|---|
| `module_table.py` | `docs/developer/appendix-d-modules.md`: every module of Thalion's `MODULES.S`. Needs Thalion's source (`AMBER_URCODE`). What a module is for is the table `WHAT` in the tool |
| `event_table.py` | `docs/developer/appendix-e-events.md`: the event types with their fields, and what `Query` and `Modify` can do. Needs Thalion's source |
| `excerpts.py` | the code blocks marked `<!-- excerpt FILE LABEL LINES -->` in `docs/developer/*.md`, from our own source |

All take `--check`: compare, write nothing, stop on a difference. Run
them after a change of a chapter, `excerpts.py` also after a change of a
routine that a chapter shows.

Neither writes lines of Thalion's source: `module_table.py` and
`event_table.py` write names and what follows from the fields,
`excerpts.py` refuses files outside this repository.
