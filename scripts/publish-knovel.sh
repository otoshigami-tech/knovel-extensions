#!/bin/bash
# Builds the sites listed in tsconfig.knovel.json and publishes them to the
# "dist" branch, which the Knovel app installs from.
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf .js .dist
npm run -s build:multisrc > /dev/null
npx tsc --project tsconfig.knovel.json
BRANCH=dist npm run -s build:manifest
expected=$(node -p "require('./tsconfig.knovel.json').files.length")
actual=$(node -p "require('./.dist/plugins.min.json').length")
[ "$expected" = "$actual" ] || { echo "Expected $expected sites, built $actual"; exit 1; }
[ "${1:-}" = "--build-only" ] && exit 0

out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
mkdir -p "$out/.dist" "$out/.js/src"
cp .dist/plugins.min.json "$out/.dist/"
cp -r .js/plugins "$out/.js/src/plugins"
node -e '
  const fs = require("fs"), path = require("path");
  for (const p of require("./.dist/plugins.min.json"))
    for (const url of [p.iconUrl, p.customJS, p.customCSS].filter(Boolean)) {
      const file = "public/static/" + url.split("/public/static/")[1];
      const to = path.join(process.argv[1], file);
      fs.mkdirSync(path.dirname(to), { recursive: true });
      fs.copyFileSync(file, to);
    }' "$out"
remote=$(git remote get-url origin)
name=$(git config user.name)
email=$(git config user.email)
cd "$out"
git init -q -b dist
git add -A -f
git -c user.name="$name" -c user.email="$email" commit -q -m "Publish Knovel extensions"
git push -q --force "$remote" dist
echo "Published $actual sites"
