#!/bin/sh
# Links FineTune's agent skills into a project, or for every project.
#
#   scripts/install-skills.sh /path/to/project   -> <project>/.claude/skills/finetune-*
#   scripts/install-skills.sh --user             -> ${CLAUDE_CONFIG_DIR:-~/.claude}/skills/finetune-*
#
# The links point back at this checkout, so pulling FineTune updates the
# skills everywhere. Run it again at any time; existing links are refreshed
# and anything that is not a link is left alone.

set -eu

here=$(cd "$(dirname "$0")/.." && pwd)

if [ $# -ne 1 ]; then
    echo "usage: $0 /path/to/project | --user" >&2
    exit 2
fi

if [ "$1" = "--user" ]; then
    target="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills"
else
    if [ ! -d "$1" ]; then
        echo "not a directory: $1" >&2
        exit 1
    fi
    target="$(cd "$1" && pwd)/.claude/skills"
fi

mkdir -p "$target"

for skill in "$here"/skills/*/; do
    name=$(basename "$skill")
    link="$target/$name"
    if [ -e "$link" ] && [ ! -L "$link" ]; then
        echo "skipped $name: $link exists and is not a link" >&2
        continue
    fi
    ln -sfn "${skill%/}" "$link"
    echo "linked $name -> $link"
done
