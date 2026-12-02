# This is free and unencumbered software released into the public domain.
# 
# Anyone is free to copy, modify, publish, use, compile, sell, or
# distribute this software, either in source code form or as a compiled
# binary, for any purpose, commercial or non-commercial, and by any
# means.
# 
# In jurisdictions that recognize copyright laws, the author or authors
# of this software dedicate any and all copyright interest in the
# software to the public domain. We make this dedication for the benefit
# of the public at large and to the detriment of our heirs and
# successors. We intend this dedication to be an overt act of
# relinquishment in perpetuity of all present and future rights to this
# software under copyright law.
# 
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
# EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
# MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
# IN NO EVENT SHALL THE AUTHORS BE LIABLE FOR ANY CLAIM, DAMAGES OR
# OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE,
# ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR
# OTHER DEALINGS IN THE SOFTWARE.
# 
# For more information, please refer to <https://unlicense.org>
# Adhere to strict mode another day

# config-loader.bash
# notweerdmonk 2026
#
# Load configuration files for a package/module/script.
#
# Search locations (lowest to highest priority):
#   1. System-wide: /etc/<name>.conf, /etc/<name>/<name>.conf
#   2. User-local:  ~/.config/<name>.conf, ~/.config/<name>/<name>.conf
#   3. Current dir: ./<name>.conf, ./.<name>.conf
#
# Files are sourced in that order, so settings in higher-priority locations
# override settings from lower-priority ones. Only source configuration files
# you trust: sourcing a Bash file executes its contents.
#
# Usage:
#   CONFIG_NAME=myapp
#   load_config
#
#   load_config myapp

load_config() {
    local name="${1:-${CONFIG_NAME:-}}"
    local config_home="${XDG_CONFIG_HOME:-${HOME:?HOME is not set}/.config}"
    local file
    local -a candidates=()

    if [[ -z "$name" ]]; then
        printf 'Error: provide a name as an argument or set CONFIG_NAME.\n' >&2
        return 2
    fi

    # Keep the name to a single safe path component.
    if [[ ! "$name" =~ ^[A-Za-z0-9._-]+$ ]]; then
        printf 'Error: invalid configuration name: %s\n' "$name" >&2
        return 2
    fi

    # System-wide candidates (loaded first).
    candidates+=(
        "/etc/${name}.conf"
        "/etc/${name}/${name}.conf"
    )

    # User-local candidates.
    candidates+=(
        "${config_home}/${name}.conf"
        "${config_home}/${name}/${name}.conf"
    )

    # Current-directory candidates (loaded last, so they take precedence).
    candidates+=(
        "./${name}.conf"
        "./.${name}.conf"
    )

    for file in "${candidates[@]}"; do
        # Missing files are optional; reject unreadable files rather than
        # silently skipping a configuration the user may expect to load.
        if [[ -e "$file" ]]; then
            if [[ ! -f "$file" || ! -r "$file" ]]; then
                printf 'Error: configuration is not a readable regular file: %s\n' "$file" >&2
                return 1
            fi

            # shellcheck disable=SC1090
            source "$file"
        fi
    done
}
