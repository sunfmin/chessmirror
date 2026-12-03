#!/bin/sh
# Prints every test of the suite, one per line, as `swift test list` names them
# (`<module>.<suite>/<function>`, a free function `<module>/<function>`): the package's tests
# (Tests/ChessmirrorKitTests) and the app's screen tests (App/ScreenTests), which no `swift test`
# reaches. truefit.toml's `[promises] tests`: a promise's `test` check names tests from this.
#
# Read from the sources, not from a build: `swift test list` needs a debug build of the package
# (minutes from cold) and the screen tests an app-hosted bundle on a simulator, past truefit's
# 120s bound for the listing. A test is a `func` after `@Test` (Swift Testing; the suite has no
# XCTest), its suite the type declared at the file's top level whose braces hold it.
set -eu
cd "$(dirname "$0")/.."

list() { # <module> <dir>
    find "$2" -name '*.swift' | sort | while read -r file; do
        awk -v module="$1" '
            {
                line = $0
                gsub(/\\./, "", line)          # escapes, so a \" ends no string
                gsub(/"[^"]*"/, "\"\"", line)    # strings: a brace in one is no block
                sub(/\/\/.*/, "", line)          # comments
            }
            depth == 0 && line ~ /(struct|class|enum|extension|actor) [A-Za-z_]/ {
                match(line, /(struct|class|enum|extension|actor) [A-Za-z_][A-Za-z0-9_]*/)
                split(substr(line, RSTART, RLENGTH), word, " ")
                declared = word[2]
            }
            /@Test/ { pending = 1; top = (depth == 0) }
            pending && line ~ /func [A-Za-z_]/ {
                match(line, /func [A-Za-z_][A-Za-z0-9_]*/)
                name = substr(line, RSTART + 5, RLENGTH - 5)
                if (top) print module "/" name
                else print module "." suite "/" name
                pending = 0
            }
            {
                opened = gsub(/\{/, "{", line); closed = gsub(/\}/, "}", line)
                if (depth == 0 && opened > closed) suite = declared
                depth += opened - closed
            }
        ' "$file"
    done
}

list ChessmirrorKitTests Tests/ChessmirrorKitTests
list ScreenTests App/ScreenTests
