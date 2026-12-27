# Regenerates packages/deps.json with the upstream mitm-cache updateScript and
# then drops mutable metadata endpoints that are not required to build:
#   https://dl.google.com/play-sdk/index/snapshot(.gz)
#   https://maven.google.com/master-index.xml
#   https://maven.google.com/<group>/group-index.xml
# AGP fetches the Play SDK Index during normal builds, and Android Lint fetches
# the Maven indexes for remote version checks; the APK does not need either.
# A sealed build just 404s on missing metadata and continues (see d403373 for
# the Play SDK precedent), while their contents change as Google publishes
# dependencies, so their recorded hashes would otherwise keep churning
# packages/deps.json.
#
# Run with `nix run .#updateDepsJson` from anywhere inside the repository.
{
  git,
  jq,
  moreutils,
  updateScript,
  writeShellApplication,
}:

writeShellApplication {
  name = "update-deps-json";
  runtimeInputs = [
    git
    jq
    moreutils
  ];

  text = ''
    # The upstream mitm-cache script writes packages/deps.json relative to the
    # current directory, so relocate to the repository root first.
    cd "$(git rev-parse --show-toplevel)"

    '${updateScript}'

    jq '
      del(."https://dl.google.com"."play-sdk/index/snapshot")
      | if (."https://dl.google.com" // {}) | length == 0
        then del(."https://dl.google.com")
        else .
        end
      | (."https://maven.google.com" // {}) as $maven
      | ($maven
        | with_entries(
            select(
              .key != "master-index"
              and ((.key | endswith("/group-index")) | not)
            )
          )
        ) as $filtered
      | if $filtered | length == 0
        then del(."https://maven.google.com")
        else ."https://maven.google.com" = $filtered
        end
    ' "packages/deps.json" | sponge "packages/deps.json"
  '';
}
