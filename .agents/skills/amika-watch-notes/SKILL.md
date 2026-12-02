---
name: amika-watch-notes
description: "This project's notes: rules, decisions, findings. Before reading memory/*.md whole or grepping memory/, or when an error repeats, run `node .context-librarian/cli.mjs search <words>` or `node .context-librarian/cli.mjs show <ID>`."
---
<!-- Written by context-librarian (`init`, `update`); `uninstall all` takes it out. -->

# This project's notes

The project's rules, decisions, findings and where the work stands are kept in `memory/` by context-librarian. Look a note up rather than read those files whole or grep them: a search gives the notes that match, by id and title, and `show` gives one in full.

- `node .context-librarian/cli.mjs search <words>`: the notes that match the words (`--history` searches what past sessions said)
- `node .context-librarian/cli.mjs show <ID>`: one note in full, with where it lives
- `node .context-librarian/cli.mjs brief --topic <words>`: what the notes hold about a task, before you switch to it
- `node .context-librarian/cli.mjs changes`: what changed in the notes since it was last run
- `node .context-librarian/cli.mjs save --kind finding --title "<title>" <body>`: record a finding (`--kind decision` or `--kind rule` for those)
- `node .context-librarian/cli.mjs checkpoint <summary>`: save where things stand, before the context fills up

When a note disagrees with the code, the files or the user, those win.
