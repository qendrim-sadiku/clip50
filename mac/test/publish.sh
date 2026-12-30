#!/bin/bash
# Puts the files of a folder on a branch of their own: publish.sh BRANCH FOLDER
set -e
url=$(git config --get remote.origin.url); auth=$(git config --get http.https://github.com/.extraheader || true)
cd "$2"; echo "$GITHUB_SHA" > commit.txt
git init -q -b "$1"; git add -A
git -c user.name=clip50-build -c user.email=clip50-build@users.noreply.github.com commit -qm "Result of $GITHUB_SHA"
git -c "http.https://github.com/.extraheader=$auth" push -qf "$url" "$1"
rm -rf .git
