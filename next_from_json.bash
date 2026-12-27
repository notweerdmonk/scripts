#!/usr/bin/env bash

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
# For more information, please refer to <https://unlicense.org/>

# notweerdmonk 2026

# next_from_json
# Print and copy values from JSON document containing JSON array. The index is
# stored in an environment variable and incremented with each invocation.

next_from_json ()
{
    local scriptpath="${BASH_SOURCE[0]}"

    usage() {
        local scriptname
        scriptname="$(basename "$scriptpath")"
        printf "Usage: %s [OPTIONS] FILE\n\n" "$scriptname" >&2
        printf "Print and copy values from JSON document containing JSON array. The index is\n" >&2
        printf "stored in an environment variable and incremented with each invocation\n\n" >&2
        printf "OPTIONS\n"
        printf "  -t, --title\t\tPrint the title for current object from JSON document\n" >&2
        printf "  -i, --id\t\tPrint the id for current object from JSON document\n" >&2
        printf "  -r, --reset\t\tReset the JSON array index environment variable\n" >&2
        printf "  -c, --copy [value]\tCopy a value to clipboard provided it is selected,\n" >&2
        printf "  \t\t\totherwise copy the URL\n" >&2
        printf "  \t\t\tPossible values are title, id and url\n" >&2
        printf "\n"
        exit 2
    }

    # Nameref to the shared index variable.
    declare -n i="__NEXT_FROM_JSON_INDEX";
    [[ ! -v i || $i -le 0 ]] && {
        i=0;
    };
    # Parse options until a JSON file argument is found.
    while [[ $# -gt 0 ]]
    do
        case "$1" in
            -t|--title)
                shift
                local showtitle="\(.title)\n"
                ;;
            -i|--id)
                shift
                local showid="YouTube ID: \(.id)\n"
                ;;
            -r|--reset)
                shift
                i=0
                ;;
            -c|--copy)
                # -c: copy the displayed line(s) to the clipboard.
                shift
                local copyline="'\$p'"
                case "$1" in
                    title)
                        shift
                        [[ -v showtitle && -n "$showtitle" ]] && {
                            local copyline="'1p'"
                        }
                        ;;
                    id)
                        shift
                        [[ -v showid && -n "$showid" ]] && {
                            if [[ -v showtitle && -n "$showtitle" ]]; then
                                local copyline="'2p' | awk 'BEGIN { FS=\": \" } { print \$2 }'"
                            else
                                local copyline="'1p' | awk 'BEGIN { FS=\": \" } { print \$2 }'"
                            fi
                        }
                        ;;
                    url)
                        shift
                        ;;
                    *)
                        ;;
                esac
                local docopy="sed -n $copyline | tr -d $'\n' | xclip -selection clipboard"
                unset copyline
                ;;
            *)
                local jsonfile="$1"
                shift
                ;;
        esac
    done

    # Validate the JSON file argument.
    [[ -v jsonfile && -f "$jsonfile" && -r "$jsonfile" ]] || {
        usage
    }

    cmd="jq -r \".[$((i++))] | \\\"$showtitle$showid\(.url)\\\" // empty\" $jsonfile"
    [[ -v docopy && -n "$docopy" ]] && {
        cmd+=" | tee /dev/stderr | $docopy"
    }
    bash -c "$cmd"
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    next_from_json "$@"
fi
