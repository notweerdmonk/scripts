#
# expect_utils - Tcl logging, script path, and source loading helpers
# Copyright (C) 2026 notweerdmonk
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in
# all copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
# SOFTWARE.
#

## @file expect_utils.tcl
#  @author notweerdmonk
#  @brief Common logging, script-path, and source-loading helpers.
#
#  Defines the @c expect_utils namespace and exports its public procedures.
#  The namespace also maintains a configurable prefix width used by
#  @c status when formatting log messages.
#
#  @usage
#  source expect_utils.tcl
#  expect_utils::status info "app" "starting up"
#  expect_utils::source_scripts "lib" "utils.tcl helpers.tcl"
#
#  @author
#  @date

## @namespace expect_utils
#  @brief Utilities for formatted status output and loading Tcl scripts.
#
#  Public procedures are exported from this namespace. The
#  @c prefix_width variable stores the current log-prefix width.

namespace eval expect_utils {
    namespace export prefixwidth datetime status
    namespace export scriptpath scriptname scriptdir
    namespace export source_script source_scripts

    ## Width, in characters, used to format status-message prefixes.
    variable prefix_width 12

    ## @brief Get or update the configured status-prefix width.
    #
    #  With an empty @p token, this procedure gets the current width when
    #  @p width is zero, or sets the width to @p width otherwise. With a
    #  non-empty @p token, it ensures the configured width can accommodate
    #  the token, rounding up to a multiple of @p width if necessary.
    #
    #  @param width Width to set or use as the rounding interval. A value
    #               of zero uses the current configured width when checking
    #               a non-empty token.
    #  @param token Prefix token to check, or an empty string to get or set
    #               the width directly.
    #  @return The width that was configured before this call.
    proc prefixwidth {width token} {
        variable prefix_width
        set prev_width $prefix_width

        if {$token eq ""} {
            if {$width == 0} {
                return $prefix_width
            }

            set prefix_width $width
            return $prev_width
        }

        if {$width == 0} {
            set width $prefix_width
        }

        set token_len [string length $token]
        if {$token_len > $width} {
            set new_width [expr ($token_len / $width) * $width]
            if {$token_len % $width} {
                set new_width [expr $new_width + $width]
            }
            set prefix_width $new_width
        }
        return $prev_width
    }

    ## @brief Return the current date and time as a formatted string.
    #
    #  The timestamp uses the local time zone and the format
    #  @c YYYY-MM-DD\ HH:MM:SS.
    #
    #  @return The current local date and time.
    proc datetime {} {
        return [clock format [clock seconds] -format {%Y-%m-%d %H:%M:%S}]
    }

    ## @brief Write a formatted status message.
    #
    #  The message includes the prefix, a timestamp, and a severity label.
    #  Debug, info, warning, and error labels receive ANSI color formatting.
    #  Warning and error messages are written to standard error; other
    #  messages are written to standard output. The output stream is flushed
    #  after the message is written.
    #
    #  @param type Severity or custom label for the message.
    #  @param prefix Prefix shown at the beginning of the message.
    #  @param message Message text to write.
    #  @param newline If non-zero, prepend a newline to the formatted output.
    #  @return Nothing.
    proc status {type prefix message {newline 0}} {
        variable prefix_width
        set output_stream stdout
        switch -- $type {
            debug {
                set logtype "\033\[34m[format %-8s DEBUG]\033\[0m"
            }
            info {
                set logtype "\033\[32m[format %-8s INFO]\033\[0m"
            }
            warning {
                set output_stream stderr
                set logtype "\033\[33m[format %-8s WARNING]\033\[0m"
            }
            error {
                set output_stream stderr
                set logtype "\033\[31m[format %-8s ERROR]\033\[0m"
            }
            default {
                set logtype "\033\[1m[format %-8s $type]\033\[0m"
            }
        }
        set output "\[[format %-*s $prefix_width $prefix]\]\[[datetime]\]\[$logtype\] $message"
        if {$newline} {
            set output [string cat "\n" $output]
        }
        puts $output_stream $output
        flush $output_stream
    }

    ## @brief Return the normalized path of the currently evaluated script.
    #
    #  The path is obtained from Tcl's @c info\ script command and
    #  normalized using @c file\ normalize.
    #
    #  @return The normalized script path.
    proc scriptpath {} {
        return [file normalize [info script]]
    }

    ## @brief Return the directory containing the current script.
    #
    #  @return The directory component of [scriptpath].
    proc scriptdir {} {
        return [file dirname [scriptpath]]
    }

    ## @brief Return the current script's filename without its extension.
    #
    #  @return The root name of the current script's filename.
    proc scriptname {} {
        return [file rootname [file tail [scriptpath]]]
    }

    ## @brief Source one Tcl script from a directory.
    #
    #  Joins @p path and @p name to form the script path, then evaluates
    #  that script using Tcl's @c source command.
    #
    #  @param path Directory containing the script.
    #  @param name Script filename to source.
    #  @return The result of the sourced script, if any.
    proc source_script {path name} {
        source [file join $path $name]
    }

    ## @brief Source multiple Tcl scripts from a directory.
    #
    #  Iterates over @p names and sources each script by calling
    #  [source_script] with @p path and the current filename.
    #
    #  @param path Directory containing the scripts.
    #  @param names Tcl list of script filenames to source.
    #  @return The result of the final sourced script, if any.
    #
    #  @usage
    #  source_scripts "path" "name1 name2 name3"
    #  source_scripts "path" [list name1 name2 name3]
    proc source_scripts {path names} {
        foreach name $names {
            source_script $path $name
        }
    }
}
