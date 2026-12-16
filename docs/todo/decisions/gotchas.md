# Gotchas

One line each, newest last. Start a line with `path/to/file:` and the fodo commands show it when that file is in your diff.

- 2026-12-16 README.md: symlink to docs/index.md - edit docs/index.md
- 2026-12-16 bashew.sh: everything below 'DO NOT MODIFY' must stay identical to template/script.sh - change the template first, then copy it over
- 2026-12-16 template/script.sh: Script:show_required also lists the Os:require examples from the header doc comments in check/env output
- 2026-12-16 template/script.sh: IO:die ends via Script:exit, which exits with status 0
- 2026-12-16 template/script.sh: in the EXIT trap bash reports $LINENO as 1, so Script:on_exit cannot show the failing line
- 2026-12-16 template/script.sh: IO:fatal/IO:die inside a command substitution $(...) only stops that subshell, the script continues
- 2026-12-16 template/script.sh: IO:die is now an alias of IO:fatal and exits 1 (the earlier gotcha saying it exits 0 is outdated)
