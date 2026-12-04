#!/usr/bin/gawk -f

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
# bff.gawk

# Brainfuck Formatter
#
# Formats Brainfuck source by indenting commands inside loops, grouping
# repeated commands, and keeping [+] and [-] loops together. Non-Brainfuck
# characters are preserved as text. Input line breaks are removed before
# formatting; the formatter adds its own line breaks.
#
# Usage:
#   bff.awk program.bf
#       Writes the formatted output to program.bf.formatted.
#
#   bff.awk -- -o formatted.bf program.bf
#       Writes the formatted output to formatted.bf.
#
#   bff.awk -- -o - program.bf
#       Writes the formatted output to stdout.
#
#   cat program.bf | ./bff.gawk
#   ./bff.gawk < program.bf
#       Reads stdin and writes to stdout.
#
#   ./bff.gawk -- -o formatted.bf < program.bf
#       Reads stdin and writes to formatted.bf.
#
# Small example program (save the Brainfuck line as example.bf):
#   ++++++++[>++++++++<-]>+.
#
# The example outputs the letter A.
#
# Formatted program:
#   echo ++++++++[>++++++++<-]>+. | bff.awk 
#   ++++ ++++
#   [
#   	>
#   	++++ ++++
#   	<
#   	-
#   ]
#   >
#   +
#   .
#

function usage() {
    print "-- BrainFuck Auto Formatter --"
    print "-- usage: gawk -f bff.gawk [--] [-o <name>] <file>"
    print "-- default out is <file>.formatted"
}

BEGIN {
    input = ""
    output = ""
    end_options = 0
    bad_args = 0

    for (i = 1; i < ARGC; i++) {
        arg = ARGV[i]

        if (arg == "-") {
            if (input == "")
                input = "-"
            else
                bad_args = 1
            delete ARGV[i]
        } else if (arg == "-o") {
            if (i + 1 >= ARGC || ARGV[i + 1] == "") {
                bad_args = 1
                break
            }
            output = ARGV[i + 1]
            delete ARGV[i]
            delete ARGV[i + 1]
            i++
            continue
        } else if (!end_options && arg == "--") {
            end_options = 1
            delete ARGV[i]
        } else if (!end_options && substr(arg, 1, 1) == "-") {
            bad_args = 1
            break
        } else if (input == "") {
            input = arg
            delete ARGV[i]
        } else {
            bad_args = 1
            break
        }
    }

    if (bad_args) {
        usage()
        exit 1
    }

    contents = ""

    if (output == "")
        output = (input == "" || input == "-") ? "-" : input ".formatted"

    if (input == "" || input == "-") {
        while ((status = getline line) > 0)
            contents = contents line
    } else {
        while ((status = getline line < input) > 0)
            contents = contents line
        close(input)

        if (status < 0) {
            print "Error reading input file: " input > "/dev/stderr"
            exit 1
        }
    }

    if (status < 0) {
        print "Error reading input file: " input > "/dev/stderr"
        exit 1
    }

    depth = 0
    last = ""
    equal_count = 0
    result = ""

    for (i = 1; i <= length(contents); i++) {
        c = substr(contents, i, 1)

        # Whitespace inside a run of Brainfuck tokens is discarded.
        if ((c == " " || c == "\t" || c == "\n") && last != "")
            continue

        is_token = (c == "[" || c == "]" || c == "<" || c == ">" ||
                    c == "+" || c == "-" || c == "." || c == ",")

        if (!is_token) {
            if (last != "")
                result = result "\n"
            result = result c
            last = ""
            equal_count = 0
            continue
        }

        # Keep [+] and [-] together on their own indented line.
        if (c == "[" && i + 2 <= length(contents)) {
            middle = substr(contents, i + 1, 1)
            closing = substr(contents, i + 2, 1)

            if ((middle == "+" || middle == "-") && closing == "]") {
                result = result "\n"
                for (j = 0; j < depth; j++)
                    result = result "\t"
                result = result "[" middle "]"
                i += 2
                last = "]"
                equal_count = 0
                continue
            }
        }

        if (c == "]")
            depth--

        if (c != last || c == "[" || c == "]") {
            equal_count = 0
            if (last != "")
                result = result "\n"
            for (j = 0; j < depth; j++)
                result = result "\t"
        } else {
            equal_count++
            if (equal_count % 4 == 0)
                result = result " "
            if (equal_count == 16) {
                result = result "\n"
                for (j = 0; j < depth; j++)
                    result = result "\t"
                equal_count = 0
            }
        }

        if (c == "[")
            depth++

        result = result c
        last = c
    }

    result = result "\n"

    if (output == "-") {
        printf "%s", result
    } else {
        printf "%s", result > output
        close(output)
    }

    exit
}
