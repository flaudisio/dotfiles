#!/usr/bin/env bash
#
# install.sh
#
##

set -o pipefail

BASE_DIR="$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
readonly BASE_DIR

VIM_PLUGINS=(
    https://github.com/editorconfig/editorconfig-vim.git
    https://github.com/grafana/vim-alloy.git
    https://github.com/hashivim/vim-terraform.git
)

LN_OPTS=()

function _usage()
{
    cat << EOF
Usage: $0 [options]

Options:
    -f, --force  Overwrite existing files (default: false)
    -h, --help   Show this message
EOF
}

function install_dotfiles()
{
    local src_path
    local target_dir
    local src_dir

    echo "--> Installing dotfiles..."

    # Ignore current and upper directories
    GLOBIGNORE=".:.."

    for src_path in "${BASE_DIR}/src"/.* ; do
        if [[ -f "$src_path" ]] ; then
            ln -s -v "${LN_OPTS[@]}" "$src_path" "$HOME"
        elif [[ -d "$src_path" ]] ; then
            target_dir="${HOME}/$( basename "$src_path" )"

            mkdir -p -v "$target_dir" || continue

            for src_dir in "${src_path}"/* ; do
                ln -s -v "${LN_OPTS[@]}" "$src_dir" "$target_dir"
            done
        fi
    done
}

function install_vim_plugins()
{
    local plugin_repo
    local plugin_dir

    echo "--> Installing Vim plugins..."

    for plugin_repo in "${VIM_PLUGINS[@]}" ; do
        plugin_dir="${HOME}/.vim/pack/plugins/start/$( basename "${plugin_repo/.git/}" )"

        if [[ ! -d "$plugin_dir" ]] ; then
            echo "--> Installing plugin '$plugin_repo'"

            git clone "$plugin_repo" "$plugin_dir"
        else
            echo "--> Directory '$plugin_dir' already exists, running 'git pull'"

            git -C "$plugin_dir" pull
        fi
    done
}

function install_skills()
{
    local lock="${HOME}/.agents/.skill-lock.json"
    local commit
    local name
    local source

    echo "--> Installing agent skills from the global lock..."

    if ! command -v npx > /dev/null || ! command -v jq > /dev/null ; then
        echo "--> Skipping agent skills: 'npx' or 'jq' not found"
        return 0
    fi

    # shortcut: only GitHub entries are restored, extend the jq filter when the
    # lock gains other source types. --no-lockfile keeps the lock (a symlink into
    # this repository) untouched.
    while IFS=$'\t' read -r name source commit ; do
        echo "--> Installing skill '$name'"

        npx skills add "${source}@${commit}" --skill "$name" -g -y --no-lockfile
    done < <( jq -r '
        .skills | to_entries[]
        | select(.value.commit and .value.sourceType == "github")
        | [ .key, .value.source, .value.commit ]
        | @tsv' "$lock" )
}

function main()
{
    while [[ $# -gt 0 ]] ; do
        case $1 in
            -f|--force)
                LN_OPTS+=( --force )
            ;;
            -h|--help)
                _usage
                exit 0
            ;;
            *)
                echo "Invalid argument: $1"
                _usage
                exit 2
            ;;
        esac

        shift
    done

    install_dotfiles
    install_vim_plugins
    install_skills

    echo "--> Done"
}

main "$@"
