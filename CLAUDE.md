# Notes for Claude

- Shell commands given to the user are in Nushell syntax: that's the shell on
  every machine here (pc, and WezTerm on the Mac). For example `mkdir` without
  `-p`, `"text\n" | save -f file` instead of `printf … >`, `$env.HOME`, and
  backticks or quotes for paths with spaces (Nushell expands `~` only outside
  quotes, or inside backticks).
