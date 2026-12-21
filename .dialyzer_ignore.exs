# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

# Warnings `mix dialyzer` reports that are not defects. Name each one by file, kind and line, with the
# reason above it, so a new warning of the same kind in the same file is still reported.
[
  # Postgrex's own `Postgrex.TypeModule` builds a binary the way its types are encoded, which
  # dialyzer reads as an improper list; the line is in the dependency, not in this project.
  {"deps/postgrex/lib/postgrex/type_module.ex", :improper_list_constr, 1045}
]
