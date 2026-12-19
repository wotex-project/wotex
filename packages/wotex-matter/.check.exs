[
  parallel: false,
  retry: false,
  skipped: false,
  tools: [
    {:compiler, command: "mix compile --warnings-as-errors"},
    {:deps_get, command: "mix deps.get --check-locked"},
    {:unused_deps, command: "mix deps.unlock --check-unused"},
    {:formatter, command: "mix format --check-formatted"},
    {:mix_audit, command: "mix deps.audit"},
    {:hex_audit, command: "mix hex.audit"},
    {:credo, command: "mix credo --strict"},
    {:doctor, command: "mix doctor --summary"},
    {:sobelow, false},
    {:ex_doc, command: "mix docs --warnings-as-errors", env: %{"MIX_ENV" => "docs"}},
    {:ex_unit, false},
    {:coverage, command: "mix coveralls", env: %{"MIX_ENV" => "test"}},
    {:dialyzer, command: "mix dialyzer"},
    # First-party C, C++ and Rust code through the root tasks (see
    # tooling/packages.yaml): changed-line formatting, static analysis and the
    # native tests, which build into a cached workspace outside the repository.
    {:native_format,
     command: "mix native.lint --no-clippy --package wotex-matter",
     cd: "../..",
     fix: "mix native.lint --fix --no-clippy --package wotex-matter"},
    {:native_lint,
     command: "mix native.lint --tidy --no-format --package wotex-matter",
     cd: "../..",
     deps: [:native_format]},
    {:native_test,
     command: "mix native.test --package wotex-matter", cd: "../..", deps: [:native_lint]},
    {:archive_members,
     command: "mix test bin/archive_members_test.exs --no-start --warnings-as-errors",
     env: %{"MIX_ENV" => "test"}},
    {:archive, command: "mix run --no-start bin/check_archive.exs", deps: [coverage: [status: 0]]},
    {:application_free, command: "mix run --no-start bin/check_application_free.exs"},
    {:diff, command: "git diff --check"},
    {:gettext, false},
    {:npm_test, false}
  ]
]
