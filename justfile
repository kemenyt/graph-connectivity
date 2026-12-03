# graph-connectivity, built with cabal: GHC 9.10 and cabal-install on the PATH, or
# `nix develop` for both.

# List the recipes
default:
    @just --list --unsorted

# Build the library, the executable and the tests
build:
    cabal build all

# Run the test suite
test:
    cabal test all --test-show-details=direct

# Build with warnings as errors, then test
check:
    cabal build all --ghc-options=-Werror
    cabal test all --ghc-options=-Werror

# Print the connectivity of an edge list (a path from where just was called), or of stdin
run file="-":
    @cabal run -v0 graph-connectivity -- {{ if file == "-" { "-" } else { quote(join(invocation_directory(), file)) } }}

# Build the Haddock documentation
docs:
    cabal haddock

# Build and test with Nix, as the flake does
nix-check:
    nix flake check

# Delete the build tree
clean:
    rm -rf dist-newstyle
