#
# fifo_utils - Tcl helpers for line-oriented communication over named FIFOs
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

## @file fifo_utils.tcl
#  @author notweerdmonk
#  @brief Helpers for line-oriented communication over named FIFOs.
#  @details
#  This file defines the \c fifo_utils namespace. Its procedures configure
#  FIFO channels, send sequence-tagged records, and read and validate FIFO
#  records with timeouts.
#
#  Text messages use records in the form \c {seq\ DATA\ text}, followed by
#  \c {seq\ END}. Event records use the form \c {seq\ event}.
#
#  FIFO channels must be opened by the caller before these procedures are used.
#  The reader channel should be paired with a writer that remains open while
#  communication is in progress.

## @namespace fifo_utils
# @brief Namespace containing FIFO communication helpers.

namespace eval fifo_utils {
    namespace export \
        configure_fifos \
        send_event \
        send_text_lines \
        receive_text \
        receive_text_lines \
        receive_event \
        on_fifo_readable \
        read_fifo_line \
        read_fifo_lines

    ## @brief Configure channels for line-oriented FIFO I/O.
    # @param[in] to Open FIFO channel used for writing.
    # @param[in] from Open FIFO channel used for reading.
    # @details
    # The writing channel is line-buffered. The reading channel is
    # nonblocking and line-buffered.
    proc configure_fifos {to from} {
        fconfigure $to -buffering line -translation lf
        fconfigure $from -blocking 0 -buffering line -translation lf
    }

    ## @brief Write and flush a sequence-tagged event record.
    # @param[in] channel Open FIFO channel used for writing.
    # @param[in] seq Sequence identifier for the exchange.
    # @param[in] event Event name to send.
    # @details
    # Writes a Tcl-list record containing \c seq and \c event.
    # @throw Tcl error if writing to or flushing the channel fails.
    proc send_event {channel seq event} {
        puts $channel [list $seq $event]
        flush $channel
    }

    ## @brief Send a sequence of text lines followed by an end marker.
    # @param[in] channel Open FIFO channel used for writing.
    # @param[in] seq Sequence identifier for the message.
    # @param[in] lines List of text lines to send.
    # @details
    # Each text line is sent as a \c {seq\ DATA\ text_line} record. A
    # \c {seq\ END} record follows the data records. Each element of
    # \c lines must not contain a literal newline.
    # @throw Tcl error if a text line contains a newline or channel I/O fails.
    proc send_text_lines {channel seq lines} {
        foreach text_line $lines {
            if {[string first "\n" $text_line] >= 0} {
                error "Each text_line must be one physical line"
            }
            puts $channel [list $seq DATA $text_line]
        }
        puts $channel [list $seq END]
        flush $channel
    }

    ## @brief Read and validate a two-field text record.
    # @param[in] channel Open FIFO channel used for reading.
    # @param[in] expected_seq Expected sequence identifier.
    # @param[in] timeout_ms Maximum time to wait for the record, in milliseconds.
    # @return The record's second field.
    # @throw Tcl error if the read times out, the writer closes, or the record
    #        is malformed or has an unexpected sequence identifier.
    proc receive_text {channel expected_seq timeout_ms} {
        set line [read_fifo_line $channel $timeout_ms]
        if {[catch {set fields [lrange $line 0 end]}]} {
            error "Malformed FIFO record: $line"
        }
        if {[llength $fields] != 2} {
            error "Expected two fields in FIFO record, got: $line"
        }

        if {[lindex $fields 0] ne $expected_seq} {
            error "Expected '$expected_seq', got '$line'"
        }

        return [lindex $fields 1]
    }

    ## @brief Receive a multiline text message and validate its records.
    # @param[in] channel Open FIFO channel used for reading.
    # @param[in] expected_seq Expected sequence identifier for every record.
    # @param[in] line_count Expected number of data lines, or \c -1 to read
    #        until the \c END record.
    # @param[in] timeout_ms Maximum total time to receive the message, in
    #        milliseconds.
    # @return The received data lines joined with newline characters.
    # @throw Tcl error if the count is invalid, a read times out, the writer
    #        closes, or a record is malformed or has an unexpected sequence.
    proc receive_text_lines {channel expected_seq line_count timeout_ms} {
        if {![string is integer -strict $line_count] || $line_count < -1} {
            error "line_count must be -1 or a nonnegative integer"
        }

        set deadline [expr {[clock milliseconds] + $timeout_ms}]
        set text_lines {}

        while {1} {
            set remaining [expr {$deadline - [clock milliseconds]}]
            if {$remaining <= 0} {
                error "Timed out receiving FIFO text for sequence $expected_seq"
            }

            set record [read_fifo_line $channel $remaining]

            if {[catch {llength $record} field_count] || $field_count < 2} {
                error "Malformed FIFO record: $record $field_count"
            }
            if {[lindex $record 0] ne $expected_seq} {
                error "Expected sequence $expected_seq, got: $record"
            }

            switch -- [lindex $record 1] {
                DATA {
                    if {$field_count != 3} {
                        error "Expected '$expected_seq DATA text', got: $record"
                    }
                    if {$line_count >= 0 && [llength $text_lines] >= $line_count} {
                        error "Received more than $line_count text lines: [llength $text_lines]"
                    }
                    lappend text_lines [lindex $record 2]
                }
                END {
                    if {$field_count != 2} {
                        error "Expected '$expected_seq END', got: $record"
                    }
                    if {$line_count >= 0 && [llength $text_lines] != $line_count} {
                        error "Expected $line_count text lines, received [llength $text_lines]"
                    }
                    return [join $text_lines "\n"]
                }
                default {
                    error "Unknown FIFO record type: $record"
                }
            }
        }
    }

    ## @brief Read and validate a sequence-tagged event record.
    # @param[in] channel Open FIFO channel used for reading.
    # @param[in] expected_seq Expected sequence identifier.
    # @param[in] expected_event Expected event name.
    # @param[in] timeout_ms Maximum time to wait for the record, in milliseconds.
    # @throw Tcl error if the read times out, the writer closes, or the record
    #        is malformed or does not match the expected sequence and event.
    proc receive_event {channel expected_seq expected_event timeout_ms} {
        set line [read_fifo_line $channel $timeout_ms]
        if {[catch {set fields [lrange $line 0 end]}]} {
            error "Malformed FIFO record: $line"
        }
        if {[llength $fields] != 2} {
            error "Expected two fields in FIFO record, got: $line"
        }

        if {[lindex $fields 0] ne $expected_seq ||
            [lindex $fields 1] ne $expected_event} {
            error "Expected '$expected_seq $expected_event', got '$line'"
        }
    }

    ## @brief Handle a readable event on a FIFO channel.
    # @param[in] channel Nonblocking FIFO channel being monitored.
    # @details
    # Reads one complete line when available and stores it in the global
    # \c ::fifoWait array. Sets \c ::fifoWait(status) to \c line or \c eof
    # and sets \c ::fifoWait(done) when a line or EOF is received.
    # If no complete line is available yet, the callback leaves the wait
    # state unchanged.
    proc on_fifo_readable {channel} {
        if {[gets $channel line] >= 0} {
            set ::fifoWait(line) $line
            set ::fifoWait(status) line
            set ::fifoWait(done) 1
        } elseif {[eof $channel]} {
            puts stderr "FIFO EOF: pid=[pid] channel=$channel blocked=[fblocked $channel]"
            set ::fifoWait(status) eof
            set ::fifoWait(done) 1
        } else {
            if {[fblocked $channel] != 0} {
                puts stderr "FIFO has no complete line yet: pid=[pid] channel=$channel blocked=[fblocked $channel]"
            }
        }
    }

    ## @brief Wait for and return one line from a FIFO channel.
    # @param[in] channel Nonblocking FIFO channel used for reading.
    # @param[in] timeout_ms Maximum time to wait, in milliseconds.
    # @return One raw FIFO line, without its terminating newline.
    # @throw Tcl error if the read times out or the FIFO writer closes.
    # @warning Uses the shared global \c ::fifoWait state; avoid overlapping
    #          calls in the same interpreter.
    proc read_fifo_line {channel timeout_ms} {
        set ::fifoWait(done) 0
        set ::fifoWait(status) ""
        set ::fifoWait(line) ""

        fileevent $channel readable [list on_fifo_readable $channel]
        set timer [after $timeout_ms {
            set ::fifoWait(status) timeout
            set ::fifoWait(done) 1
        }]
        vwait ::fifoWait(done)

        after cancel $timer
        fileevent $channel readable {}

        switch -- $::fifoWait(status) {
            line    { return $::fifoWait(line) }
            timeout { error "FIFO read timed out after ${timeout_ms}ms" }
            eof     { error "FIFO writer closed the channel" }
        }
    }

    ## @brief Read a fixed number of raw FIFO lines.
    # @param[in] channel FIFO channel used for reading.
    # @param[in] line_count Number of lines to read; must be nonnegative.
    # @param[in] timeout_ms Maximum total time to read all lines, in milliseconds.
    # @return A Tcl list containing the raw FIFO lines.
    # @throw Tcl error if the timeout expires or the FIFO writer closes.
    proc read_fifo_lines {channel line_count timeout_ms} {
        set lines {}
        set deadline [expr {[clock milliseconds] + $timeout_ms}]

        for {set i 0} {$i < $line_count} {incr i} {
            set remaining [expr {$deadline - [clock milliseconds]}]
            if {$remaining <= 0} {
                error "Timed out waiting for $line_count FIFO lines"
            }
            lappend lines [read_fifo_line $channel $remaining]
        }

        return $lines
    }
}
