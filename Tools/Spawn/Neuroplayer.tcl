# Neuroplayer.tcl, a LWDAQ Tool
#
# Copyright (C) 2007-2026 Kevan Hashemi, Open Source Instruments Inc.
#
# The Neuroplayer records signals from Subcutaneous Transmitters manufactured
# by Open Source Instruments. For detailed help, see:
#
# http://www.opensourceinstruments.com/Electronics/A3018/Neuroplayer.html
#
# The Neuroplayer reads NDF (Neuroscience Data Format) files from disk. It
# provides play-back of data stored on file, with signal plotting and
# processing.
#
# This program is free software: you can redistribute it and/or modify it under
# the terms of the GNU General Public License as published by the Free Software
# Foundation, either version 3 of the License, or (at your option) any later
# version.
#
# This program is distributed in the hope that it will be useful, but WITHOUT
# ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
# FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more
# details.
#
# You should have received a copy of the GNU General Public License along with
# this program.  If not, see <https://www.gnu.org/licenses/>.
#

#
# Neuroplayer_init creates the info and config arrays and the images the
# Neuroplayer uses to hold data in memory. The config array is available through
# the Config button but the info array is private.
#
proc Neuroplayer_init {} {
#
# Here we declare the names of variables we want defined at the global scope.
# Such variables may exist before this procedure executes, and they will endure
# after the procedure concludes. The "upvar #0" assigns a local name to a global
# variable. After the following line, we can, for the duration of this
# procedure, refer to the global variable "Neuroplayer_info" with the local
# name "info". The Neuroplayer_info variable happens to be an array with a
# bunch of "elements". Each element has a name and a value. Here we will refer
# to the "name" element of the "Neuroplayer_info" array with info(name).
#
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	global LWDAQ_Info
#
# We initialise the Neuroplayer with LWDAQ_tool_init. Because this command
# begins with "LWDAQ" we know that it's one of those in the LWDAQ command
# library. We can look it up in the LWDAQ Command Reference to find out more
# about what it does.
#
	LWDAQ_tool_init "Neuroplayer" "182"
#
# If a graphical tool window already exists, we abort our initialization.
#
	if {[winfo exists $info(window)]} {
		return ""
	}
#
# We start setting intial values for the private display and control variables.
#
	set info(play_state) "Idle"
	set info(play_activity) "Idle"
	set info(play_notice) "none"
#
# The Neuroplayer uses four LWDAQ images to hold data. The vt_image and
# af_image are those behind the display of the signal trace and the signal
# spectrum respectively. The buffer_image and data_image are used by the
# play-back process to buffer data from disk and pass data to the Receiver
# Instrument analysis routines respectively.
#
	set info(vt_image) "_Neuroplayer_vt_image_"
	set info(af_image) "_Neuroplayer_af_image_"
	# Both displays start with empty grids.
	set info(vt_clear) 1
	set info(af_clear) 1
	set info(data_image) "_Neuroplayer_data_image_"
	set info(buffer_image) "_Neuroplayer_buffer_image_"
	lwdaq_image_destroy $info(vt_image)
	lwdaq_image_destroy $info(af_image)
	lwdaq_image_destroy $info(data_image)
	lwdaq_image_destroy $info(buffer_image)
#
# The recorder buffer variable holds data that we download from the
# receiver but are unable to write to disk because the recording file
# is locked. The player buffer contains the results of processing for
# times when the characteristics file is locked.
#
	set info(recorder_buffer) ""
	set info(player_buffer) ""
#
# The plot window width and height get set here.
#
	set info(vt_plot_width) "600"
	set info(vt_plot_height) "250"
	lwdaq_image_create -name $info(vt_image) \
		-width $info(vt_plot_width) \
		-height $info(vt_plot_height)
	set info(af_plot_width) "400"
	set info(af_plot_height) "250"
	lwdaq_image_create -name $info(af_image) \
		-width $info(af_plot_width) \
		-height $info(af_plot_height)
#
# Here we specify names for the windows that open up when we click on the
# value-time or amplitude-frequency plots.
#
	set info(vt_view) $info(window)\.vt_view_window
	set info(af_view) $info(window)\.af_view_window
#
# The size of the data and buffer images gets set here. We want both images to
# be large enough to hold the biggest block of messages the Neuroplayer is
# likely to be called upon to display and analyze in one step. With a
# twenty-second time interval and ten subcutaneous transmitters running at 512
# messages per second, we would have a block of roughly 400 kbytes. The space
# available for a single block of data is the square of the image width.
#
	set width "2000"
	lwdaq_image_create -name $info(buffer_image) -width $width -height $width
	lwdaq_image_create -name $info(data_image) -width $width -height $width
#
# When we read data from disk, we read a block of data containing a certain
# number of messages. The size of the block will be proportional to message
# length. We must be sure that the block will be a fraction of the size of our
# buffer image, so as to avoid overflowing the buffer. We must be sure the block
# is small enough that checking and counting message in the block takes less
# than a millisecond. On the other hand, we must be sure that the block contains
# enough messages that the number of times we have to read from disk and count
# messages in each interval is almost always less than ten.
#
	set info(block_size) "10000"
#
# The number of messages records in data and buffer. Includes null messages that
# may be generated by corruption of a recording.
#
	set info(buffer_size) "0"
	set info(data_size) "0"
	set info(max_buffer_bytes) [expr $width * $width]
#
# Properties of data messages.
#
	set info(core_message_length) "4"
	set info(player_payload) "0"
	set info(max_sample) "65535"
	set info(min_id) "1"
	set info(max_id) "255"
	set info(set_size) "16"
#
# Properties of clock messages. The clock period is in clock ticks, where each
# tick is one period of 32.768 kHz. The clock frequency is 128 SPS.
#
	set info(clock_id) "0"
	set info(clock_period) "256"
#
# To permit identification of corrupted archives, we specify a maximum number of
# consecutive non-clock messages in the data stream, which is the maximum number of
# samples we could find between two 128-Hz clock messages.
#
	set info(max_consecutive_non_clocks) "1000"
#
# Purge duplicates turns on re-writing the data with duplicates removed. For
# diagnostic use.
#
	set config(purge_duplicates) "0"
#
# The Overview allows us to select sections of an archive for playback or
# extraction. We discard any previous selection when we initialize the Player.
#
	array unset ::Neuroplayer_overview
	set config(overview_num_samples) "20000"
	set config(overview_activity_fraction) "0.01"
	set info(overview_width) "1000"
	set info(overview_height) "250"
	set info(overview_image) "_Neuroplayer_ov_image_"
	if {$info(gui)} {
		lwdaq_image_destroy $info(overview_image)
		lwdaq_image_create -width $info(overview_width) \
			-height $info(overview_height) \
			-name $info(overview_image)
	}
	set info(overview_fsd) "2"
#
# During play-back and processing, we step through each channel selected by the
# user with the channel_selector parameter. For each channel we create a graph
# of its signal versus time, which we display in the v-t window, and its
# amplitude versus frequency, which we display in the a-t window. The empty
# value for these two graphs is a point at the origin. When we have real data in
# the graphs, each graph point is two numbers: an x and y value, which would
# give time and value or frequency and amplitude. The info(signal) parameter is
# a list of numbers alternating between sample timestamps and sample values. The
# info(values) parameter is a list of sample values. The info(spectrum)
# parameter is a list of numbers alternating between component amplitudes and
# component phases, where the phases are in radians.
#
	set info(channel_code) "0"
	set info(channel_num) "0"
	set info(signal) "0 0"
	set info(spectrum) "0 0"
	set info(values) "0"
#
# The sample values are sixteen-bit unsigned integers. We define their minimum
# and maximum values, and an offset that we can use to displace average-zero
# value series to turn them into unsigned integer series.
#
	set info(sample_offset) "32768"
	set info(sample_min) "0"
	set info(sample_max) "65535"
#
# Parameters that handle auxiliary messages.
#
	set info(aux_messages) ""
#
# Any channel with a activity_threshold samples per second in the playback
# interval will be considered active.
#
	set config(activity_threshold) "14"
#
# During play-back, we obtain a list of all channels in which there exists
# at least one sample. From this list we select any channels from which we
# have received more than activity_threshold samples per second. We include
# these in the active_channels string. Each element of the string takes
# the form "id:qty" where id is the channel number and qty is the number of
# samples received during the playback interval.
#
	set info(active_channels) ""
#
# When we determine a channel's expected sample rate in one routine,
# we want to save the sample rate in a place that other routines can read it.
# The default sample rate is 512.
#
	set info(sps) "512"
#
# The separation of the components of the fourier transform is related to
# the playback interval. We set it to 1 Hz by default.
#
	set info(f_step) "1"
#
# After we reconstruct a channel, we sometimes like to know how many messages we
# received from this channel. We cannot obtain this number from the signal
# string because reconstruction inserts substitute messages whenever a message
# is missing in the signal. So we save the number of messages received in its
# own info array parameter. We also save the number of messages after
# reconstruction and the loss as a percentage. We obtain reception efficiency by
# subtracting the loss from 100%.
#
	set info(num_received) "0"
	set info(num_messages) "0"
	set info(loss) "0"
#
# We set the baseline power values that we use for event detection to a value
# that is impossibly high, in units of k-square-counts.
#
	set config(bp_set) "200.0"
	set info(bp_reset) "10000.0"
#
# For each channel we initialize the number of samples received and the sample
# rate to zero, and the channel status to "None". During reconstruction we
# determine the sample rate and set the status to "Extra" if we receive too many
# samples, "Loss" if we receive too few, and "Okay" otherwise. The activity and
# calibration panels use "Off" to indicate a previously active channel that is
# no longer active.
#
	for {set id $info(min_id)} {$id <= $info(max_id)} {incr id} {
		set info(qty_$id) "0"
		set info(sps_$id) "0"
		set info(status_$id) "None"
	}
	set config(min_reception) "0.8"
	set config(divergence_threshold) "200"
	set config(glitch_threshold) "10000"
	set config(glitch_count) "0"
	set info(max_window_fraction) "0.5"
	set config(extra_fraction) "1.2"
	set config(calibration_include) "Okay Loss Extra"
	set info(calibration_selected) ""
	set config(activity_include) "Okay Loss Extra Off"
	set info(activity_selected) ""
	set config(activity_rows) "23"
#
# When we read and write sets of baseline powers to archive metadata, we can use
# a name to distinguish different sets stored therein, or we can opt for no name
# at all, which is how things were before Neuroplayer version 80.
#
	set info(no_name) "NONAME"
	set config(bp_name) $info(no_name)
#
# When we jump to an event in an event list or event library, we have a variety of
# strategies for choosing the baseline power to apply when we arrive at the new
# location. The "local" strategy is to use the current baseline power. The "read"
# strategy is to read the baseline power out of the metadata. The "event" strategy
# is to use the baseline power stored in the event to which we are jumping.
#
	set config(jump_strategy) "local"
#
# When we come to the end of an archive during playback, we can store the current
# baseline powers in the metadata.
#
	set config(bp_autowrite) "0"
#
# When we start a new archive, we have the option of reading the baseline powers
# out of the metadata.
#
	set config(bp_autoread) "0"
#
# When we start a new archive, we should have the option of resetting the baseline
# powers in case it is an archive un-related to the source of the existing baseline
# powers.
#
	set config(bp_autoreset) "0"
#
# We set the width fraction for the divisions in the graphs.
#
	set config(t_div) "0.1"
	set config(v_div) "0.1"
	set config(overview_t_div) "0.05"
	set config(a_div) "0.1"
	set config(f_div) "0.1"
#
# Log plots require a list of values at which grid lines should appear
#
	set info(log_lines) "0.1 0.2 0.3 0.4 0.5 0.6 0.7 0.8 0.9\
		1 2 3 4 5 6 7 8 9 10 20 30 40 50 60 70 80 90 100 200 300 400 500 600\
		700 800 900 1000 2000 3000 4000 5000 6000 7000 8000 9000 10000\
		20000 30000 40000 50000 60000 70000 80000 90000 100000"
	set info(log_color) "11"
#
# Here we provide a list of color codes we want to use for the value-
# time and amplitude-frequency plots. The list specifies deviations from
# the standard color table, giving an identifier and alternate color
# number for any such change. There are times when you may wish
# to force a more distinct color on two traces. The Neuroplayer_color
# routine takes a channel number and returns a color code that accounts
# for any alterations in the color table.
#
	set config(color_table) "{0 0}"
#
# When the user defines their own processor file, we read the file into a
# local string so that we can apply it quickly to multiple channels. We
# keep this string private because otherwise it would appear in an entry box
# of our configuration array panel.
#
	set info(processor_script) ""
#
# We now define the configuration variables that the user can look at
# and modify in the configuration panel. We begin with the files the
# Neuroplayer uses to record, play back, process, and report.
#
	set config(play_file) [file join $LWDAQ_Info(program_dir) Images M1361626536.ndf]
	set config(play_dir) [file dirname $config(play_file)]
	set config(processor_file) [file join $config(play_dir) Processor.tcl]
	set config(event_file) [file join $config(play_dir) Events.txt]
#
# The verbose flag tells the Neuroplayer to print more process
# information in its text window.
#
	set config(verbose) "0"
#
# The quiet_processing flag stops interval processing from printing
# the chracteristics line to the text window. This saves time when
# saving the results to a characteristics file.
#
	set config(quiet_processing) "0"
#
# For diagnostic purposes we can print out raw messages to the screen when
# verbose flag is set. We enter the number of messages we want displayed in
# the show_message parameter.
#
	set config(show_messages) "0"
	set info(min_show_messages) "20"
#
# The play index is the message number in the archive that is the start
# of the next interval.
#
	set config(play_index) "0"
#
# Timing constants for the player, in seconds. The play_time configuration
# parameter may be set by the user or the player. Immediately after displaying
# an interval, the player will set the config play time equal to the time at the
# end of the interval. The player will save this play time to the info array.
# The next time it has to play an interval, it looks to see if the config play
# time is equal to the saved play time, and if so, it just reads more data from
# the archive without trying to navigate to the correct point in the archive.
# The play time copy is a copy of the play time that the player uses while it is
# processing and displaying an interval, because it is possible that the user
# can change the config play time during such processing and display.
#
	set config(play_time) "0.0"
	set info(play_time_saved) $config(play_time)
	set info(play_time_copy) $config(play_time)
	set info(play_end_time) "0.0"
#
# The jump offset is added to the time of an event, so that the start of the
# event might be centered upon the playback interval. By default, we disable
# the offset by making it zero.
#
	set config(jump_offset) "0.0"
#
# The maximum play time is a value we are certain will be greater than the
# play time in any archive.
#
	set info(max_play_time) "360000"
#
# Constants for sequential playback, in which we go through the entire file,
# looking at all clock messages to determine the play time.
#
	set info(sequential_block_length) "100000"
	set config(sequential_play) "0"
#
# Slow play introduces a delay between display of one interval and the next.
#
	set config(slow_play) "0"
	set config(slow_play_ms) "1000"
	set config(fast_play_ms) $LWDAQ_Info(queue_ms)
#
# By default, the player moves from one file to the next automatically, or
# waits for data to be added to a file if there is no other later file. But
# we can force the player to stop with this configuration parameter. When
# LWDAQ is running as a background process, it will quit at the end of the
# file, which is what we want when we submit the processing of archives to
# a cluster of computers.
#
	set config(play_stop_at_end) "0"
#
#  We navigate event files with an index and the number of events in the list.
#
	set info(num_events) "0"
	set config(event_index) "1"
#
# When we encode event jump buttons in the Neuroplayer text window, we use the
# event identifier to make a tag name.
#
	set info(event_id) "0"
#
# When jumping to events, we can either leave the channel selector string as it
# is, or we can isolate only the channels involved in the event.
#
	set config(isolate_events) "1"
#
# The saved play file name variable allows us to detect when the file name
# has been changed since the last time it was used.
#
	set info(play_file_saved) "None"
#
# The file tail variable allows us to display just the name of the play
# file rather than its full path and name.
#
	set info(play_file_tail) [file tail $config(play_file)]
#
# The play_file_saved_mtime saves the play file modification time, which allows
# us to recognise when the file has been modified, so we re-calculate the
# end time, which is useful when the file is being written to by the Recorder.
#
	set info(play_file_saved_mtime) "0"
#
# Each new NDF file we create will have a metadata string of the following
# size in characters.
#
	set config(ndf_metadata_size) "20000"
#
# The channel list tells the play-back process which channels it should extract
# from the message blocks for analysis. If we want reconstruction of the signal,
# which eliminates bad messages and replaces missing messages, we must specify
# the correct message frequency and the extent of the transmission scatter
# implemented by the tranmsitter. The phrase "5:512:8" specifies channel 5 with
# sample rate 512 and scatter 8. We have default values for frequency, which will
# be used if we do not specify values.
#
	set config(channel_selector) "*"
	set config(default_sps) "32 64 128 256 512 1024 2048 4096"
	set info(standing_values) ""
#
# We save the last clock message value in each message block so we can compare it
# to the first message in the next message block. If the two are not consecutive,
# we issue a warning. The code for "undefined" is -1.
#
	set info(play_previous_clock) -1
#
# The Neuroplayer provides several steps of signal processing. We can turn
# these on and off with the following switches, each of which appears as a
# checkbox in the Neuroplayer panel.
#
	set config(enable_processing) "0"
	set config(save_processing) "0"
	set config(enable_vt) "1"
	if {$info(gui)} {
		set config(enable_af) "1"
	} else {
		set config(enable_af) "0"
	}
	set config(af_calculate) "1"
	set config(alt_calculate) "0"
#
# The reconstruct flag turns on reconstruction. There are few times when we
# don't want reconstruction, but one such time might be when we don't know the
# frequency of the underlying signal.
#
	set config(enable_reconstruct) "1"
#
# We record and play back data in intervals. Here we specify these intervals
# in seconds. The Neuroplayer translates seconds to clock messages.
#
	set config(play_interval) "1.0"
	set info(play_interval_copy) "1.0"
	set info(clocks_per_second) "128"
	set info(ticks_per_clock) "256"
	set info(tick_frequency) [expr $info(clocks_per_second) * $info(ticks_per_clock)]
	set info(max_message_value) "65535"
	set info(value_range) [expr $info(max_message_value) + 1]
	set info(clock_cycle_period) \
		[expr ($info(max_message_value)+1)/$info(clocks_per_second)]
#
# The Neuroplayer will record events to a log, in particular warnings and
# errors generated during playback and recording.
#
	set config(log_warnings) "0"
	set config(log_file) [file join \
		[file dirname $info(settings_file_name)] Neuroplayer_log.txt]
#
# Some errors we don't want to write more than once to the text window, so
# we keep a copy of the most recent error to compare to.
#
	set info(previous_line) ""
#
# Plot display controls, each of which appear in an entry or checkbox.
#
	set config(v_range) "65535"
	set config(v_offset) "0"
	set config(vt_mode) "SP"
	set config(vt_pen_width) "1"
	set config(a_max) "100"
	set config(a_min) "0.0"
	set config(f_min) "0.0"
	set config(f_max) "200"
	set config(af_pen_width) "1"
	set config(log_frequency) "0"
	set config(log_amplitude) "0"
#
# Appearances of widgets.
#
	set info(label_color) "darkgreen"
	set info(variable_bg) "lightgray"
	set info(notice_color) "blue"
	set info(title_color) "purple"
	set info(textbutton_color) "lightblue"
	set info(play_color) "green"
	set info(busy_color) "orange"
	set info(wait_color) "yellow"
	set info(video_color) "cyan"
	set info(debug_color) "green"
	set info(file_tail_width) "16"
#
# We apply a window function to the signal before we take the fourier transform.
# This function smooths the signal to its average value starting
# window_fraction*num_samples from the left and right edges.
#
	set config(window_fraction) "0.1"
#
# We zoom the plots in the separate signal and spectrum view windows.
#
	set config(vt_view_zoom) "2"
	set config(af_view_zoom) "2"
#
# The Neuroclassifier default settings.
#
	set info(classifier_window) $info(window)\.classifier
	set info(handler_window) $info(window).handler
	set info(handler_container) $info(handler_window).hc
	set info(handler_frame) $info(handler_container).hf
	set info(handler_text) "stdout"
	set info(classifier_events) [list]
	set info(classifier_loaded_events) [list]
	set info(classifier_enable_list) [list]
	set info(classifier_continue) "0"
	set info(classifier_state) "Idle"
	set info(classifier_refresh_len) "10"
	set config(classifier_types) ""
	set config(classifier_metrics) ""
	set info(classifier_metrics_saved) ""
	set config(classifier_x_metric) "none"
	set config(classifier_y_metric) "none"
	set info(classifier_match) "0.0"
	set config(classifier_match_limit) "0.1"
	set config(classifier_threshold) "0.0"
	set config(classifier_tmi) "1"
	set info(enable_classifier) "0"
	set info(enable_handler) "0"
	set info(handler_script) ""
	set config(handler_file) "~/Desktop/Handler.tcl"
	set info(classifier_results) [list]
	set config(classifier_library_file) ""
	set config(classifier_escope) "0"
	set info(classifier_map_size) "450"
	set info(classifier_point_size) "10"
#
# The following configuration variable is here for compatibility with older
# processing scripts that defined their handlers themselves. Its presence stops
# a reference to this variable raising an error. Setting its value to one,
# opening the Neuroclassifier window, opening the Event Handler, and checking Enable,
# then closing the Event Handler window will enable the handler.
#
	set config(enable_handler) "0"
#
# The Neuroclassifier colors. We have j for jump button, c for change button, d
# for disable button and disabled event background, se for selected or exact
# match event background, ne for nearest event background, mg for map grid, and
# m for metric.
#
	set info(classifier_j_color) "green"
	set info(classifier_c_color) "orange"
	set info(classifier_d_color) "lightgray"
	set info(classifier_se_color) "lightgreen"
	set info(classifier_ne_color) "lightblue"
	set info(classifier_mg_color) "gray"
#
# The Neuroclassifier short-name parameters, which we will explain. The "sii"
# parameter is "signal identifier index", "cto" is "classifier time offset", and
# "cbo" is "classifier basseline power offset".
#
	set info(sii) "2"
	set info(cto) "1"
	set info(cbo) "2"
#
# Neurotracker panel configuration.
#
	set info(tracker_window) $info(window)\.tracker
	set info(tracker_width) "640"
	set info(tracker_height) "320"
	set info(tracker_border) "4"
#
# Neurotracker calculation settings.
#
	set config(tracker_min_reception) "0.2"
	set config(tracker_decade_scale) "30"
	set config(tracker_extent_radius) "100"
	set config(tracker_sample_rate) "16"
	set config(tracker_filter_divisor) "1"
	set config(tracker_persistence) "None"
	set config(tracker_mark_cm) "0.1"
	set config(tracker_show_coils) "0"
	set config(tracker_background) ""
	set info(tracker_tcb_payload) "2"
	set config(tracker_coordinates) ""
	set info(tracker_range_border) "1.0"
	set info(tracker_range) "-1.0 -1.0 +49.0 +25.0"
	set info(tracker_filter_database) [list \
		"512 0.0125" "256 0.0250" \
		"128 0.0470" "64 0.0900" \
		"32 0.1800" "16 0.3100" \
		"8 0.5200" "1 1.0000"]
#
# The Playback Clock default settings.
#
	set info(datetime_format) {%d-%b-%Y %H:%M:%S}
	set info(datetime_error) "dd-mmm-yyyy hh:mm:ss"
	set info(play_datetime) [Neuroplayer_clock_convert [clock seconds]]
	set config(jump_to_datetime) [Neuroplayer_clock_convert [clock seconds]]
	set info(start_datetime) [Neuroplayer_clock_convert [clock seconds]]
	set info(clock_archive_name) "M0000000000.ndf"
	set info(clock_panel) $info(window)\.clock
#
# Neuroexporter settings.
#
	set info(export_help_url) \
"http://www.opensourceinstruments.com/Electronics/A3018/Neuroplayer.html#Exporting%20Data"
	set info(export_panel) $info(window)\.export
	set info(export_text) $info(window)\.export.text
	set info(edf_panel) $info(export_panel)\.edf
	set info(text_panel) $info(export_panel)\.header
	set config(export_txt_header) ""
	set info(export_start_s) "0000000000"
	set info(export_end_s) $info(export_start_s)
	set info(export_actual_end_s) $info(export_start_s)
	set config(export_start_datetime) [Neuroplayer_clock_convert $info(export_start_s)]
	set config(export_duration) "60"
	set config(export_dir) "~/Desktop"
	set info(export_state) "Idle"
	set info(export_backup) "0"
	set info(export_vfl) ""
	set info(export_concat_pid) "0"
	set config(export_video) "0"
	set info(ffmpeg_extra_frames) "2"
	set config(export_signal) "1"
	set config(export_activity) "0"
	set config(export_centroid) "0"
	set config(export_combine) "0"
	set config(export_powers) "0"
	set config(export_format) "TXT"
	set info(export_run_start) [clock seconds]
	set info(export_size_s) "0"
	set config(export_reps) "1"
	set config(export_activity_max) "10000"
	set config(export_loss_replace) "0"
	set config(export_null_value) "32768"
	set info(export_timestamp) "0"
	set info(export_buffer) [list]
	set info(export_edf_transducer) "SCT"
	set info(export_edf_unit) "uV"
	set info(export_edf_min) "-18000"
	set info(export_edf_max) "+12000"
	set info(export_edf_lo) "-32768"
	set info(export_edf_hi) "+32767"
	set info(export_edf_filter) "unknown"
#
# Video playback parameters. We define executable names for ffmpeg.
#
	set info(video_library_archive) \
		"http://www.opensourceinstruments.com/ACC/Videoarchiver.zip"
	set info(videoarchiver_dir) [file join $LWDAQ_Info(program_dir) Videoarchiver]
	if {![file exists $info(videoarchiver_dir)]} {
		set info(videoarchiver_dir) \
			[file normalize [file join $LWDAQ_Info(program_dir) .. Videoarchiver]]
	}
	set config(video_dir) $LWDAQ_Info(working_dir)
	set info(video_min_interval) "1.0"
	set config(video_speed) "1.0"
	set info(video_state) "Idle"
	set info(video_scratch) [file join $info(videoarchiver_dir) Scratch]
	set info(video_export_scratch) [file join $info(video_scratch) Exporter]
	set info(video_export_log) [file join $info(video_export_scratch) export_log.txt]
	set config(video_export_clean) "1"
	set config(video_pad_max) "3600"
	set info(video_blank_s) "60"
	set config(video_enable) "0"
	set info(video_channel) "none"
	set info(video_process) "0"
	set info(video_cache) [list]
	set info(video_check_ms) "200"
	set info(video_check_prev) "0"
	set info(max_video_files) "100"
	set os_dir [file join $info(videoarchiver_dir) $LWDAQ_Info(os)]
	if {$LWDAQ_Info(os) == "Windows"} {
		set info(ffmpeg) [file join $os_dir ffmpeg/bin/ffmpeg.exe]
		set config(video_scale) "0.5"
		set config(video_zoom) "2.0"
	} elseif {$LWDAQ_Info(os) == "MacOS"} {
		set info(ffmpeg) [file join $os_dir ffmpeg]
		set config(video_scale) "1.0"
		set config(video_zoom) "1.0"
	} elseif {$LWDAQ_Info(os) == "Linux"} {
		set info(ffmpeg) [file join $os_dir ffmpeg/ffmpeg]
		set config(video_scale) "0.5"
		set config(video_zoom) "2.0"
	} elseif {$LWDAQ_Info(os) == "Raspbian"} {
		set info(ffmpeg) "/usr/bin/ffmpeg"
		set config(video_scale) "0.5"
		set config(video_zoom) "2.0"
	} else {
		Neuroplayer_print "WARNING: Video playback not supported\
			 on operating system \"$LWDAQ_Info(os)\"."
		set info(ffmpeg) "/usr/bin/ffmpeg"
		set config(video_scale) "0.5"
		set config(video_zoom) "2.0"
	}
#
# The Save button in the Configuration Panel allows you to save your own
# configuration parameters to disk a file called settings_file_name. This
# file was declared earlier in LWDAQ_tool_init. Now we check to see
# if there is such a file, and if so we read it in and execute the TCL
# commands it contains. Each of the commands sets an element in the
# configuration array. Try pressing the Save button and look for the
# settings file in ./Tools/Data. You can open it and take a look.
#
	if {[file exists $info(settings_file_name)]} {
		uplevel #0 [list source $info(settings_file_name)]
	}
#
# We use the value of bp_set to initialize the baseline powers to one common
# value.
#
	for {set id $info(min_id)} {$id <= $info(max_id)} {incr id} {
		set info(bp_$id) $config(bp_set)
	}
#
# We have file tail variables that we display in the Neuroplayer
# window. We set these now, after we have read in the saved settings.
#
	foreach n {play processor event} {
		set info($n\_file_tail) [file tail $config($n\_file)]
	}
#
# We are done with initialization. We return a 1 to show success.
#
	return ""
}

#
# Neuroplayer_configure calls the standard LWDAQ tool configuration
# routine to produce a window with an array of configuration parameters
# that the user can edit.
#
proc Neuroplayer_configure {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info
	LWDAQ_tool_configure Neuroplayer 4
	return ""
}

#
# Neuroplayer_clock_convert converts between integer seconds and the datetime
# format given in the configuration array. If the input is in integer seconds,
# it gets converted into our datetime format. If the input is in the datetime
# format, it gets converted into integer seconds. If the format is incorrect,
# we return the value zero.
#
proc Neuroplayer_clock_convert {datetime} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {[string is integer $datetime]} {
		set newformat [clock format $datetime -format $info(datetime_format)]
	} else {
		if {[catch {
			set newformat [clock scan $datetime -format $info(datetime_format)]
		} error_result]} {
			set newformat 0
			Neuroplayer_print "ERROR: Invalid time \"$datetime\",\
				should be $info(datetime_error)."
		}
	}
	return $newformat
}

#
# Neuroplayer_print writes a line to the text window. If the color specified
# is "verbose", the message prints only when the verbose flag is set, and in
# black. Warnings and errors are always printed in the warning and error colors.
# In addition, if the log_warnings is set, the routine writes all warnings and
# errors to the Neuroplayer log file. The print routine will refrainn from
# writing the same error message to the text window repeatedly when we set the
# color to the key word "norepeat". The routine always stores the previous line
# it writes, so as to compare in the case of a norepeat requirement. Note that
# the final print to a text window uses LWDAQ_print, which will not try to print
# to a target with a widget-style name when graphics are disabled.
#
proc Neuroplayer_print {line {color "black"}} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {$color == "norepeat"} {
		if {$info(previous_line) == $line} {return ""}
		set color black
	}
	set info(previous_line) $line

	if {[regexp "^WARNING: " $line] || [regexp "^ERROR: " $line]} {
		append line " ([Neuroplayer_clock_convert [clock seconds]]\)"
		if {[regexp -nocase [file tail $config(play_file)] $line]} {
			set line [regsub "^WARNING: " $line "WARNING: $info(play_datetime) "]
			set line [regsub "^ERROR: " $line "ERROR: $info(play_datetime) "]
		}
		if {$config(log_warnings)} {
			LWDAQ_print $config(log_file) "$line"
		}
	}
	if {$config(verbose) \
			|| [regexp "^WARNING: " $line] \
			|| [regexp "^ERROR: " $line] \
			|| ($color != "verbose")} {
		if {$color == "verbose"} {set color black}
		LWDAQ_print $info(text) $line $color
	}
	return ""
}

#
# Neuroplayer_print_event prints an event to the text window with a link
# embedded in the file name so that we can click on the event and jump to it.
# If we don't specify an event, the routine prints the current event to the
# window.
#
proc Neuroplayer_print_event {{event ""}} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {![winfo exists $info(window)]} {return ""}

	if {$event == ""} {
		set event "$info(play_file_tail) $info(play_time_copy)\
			\"$config(channel_selector)\"\
			\"Event in $info(play_interval_copy)-s interval\""
	}

	set t $info(text)
	set i [incr info(event_id)]
	$t tag bind event_$i <Button> [list LWDAQ_post [list Neuroplayer_jump $event 0]]
	$t insert end "<J>" "event_$i textbutton"
	$t insert end " $event\n"
	$t see end

	return $event
}

#
# Neuroplayer_play_time_format stops the play time from becoming corrupted
# by rounding errors, and makes sure that there is always one number after the
# decimal point, while at the same time dropping unecessary trailing zeros.
#
proc Neuroplayer_play_time_format {play_time} {
	if {![string is double -strict $play_time]} {
		Neuroplayer_print "ERROR: Bad play time \"$play_time\", assuming 0.0s."
		return "0.0"
	}
	set play_time [format %.6f $play_time]
	if {![regexp {[0-9]+\.[0-9]+} $play_time]} {
		set play_time [format %.1f $play_time]
	}
	while {[regexp {[0-9]0$} $play_time]} {
		set play_time [string range $play_time 0 end-1]
	}
	return $play_time
}

#
# Neuroplayer_pick allows the user to pick a new play_file, processor_file,
# event_file, play_dir, or video_dir. In the special case of the video_dir
# we clear the video file cache when we select a new video directory.
#
proc Neuroplayer_pick {name {post 0}} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	# Abort if we don't have graphics.
	if {!$info(gui)} {return ""}

	# If we call this routine from a button, we prefer to post
	# its execution to the event queue, and this we can do by
	# adding a parameter of 1 to the end of the call.
	if {$post} {
		LWDAQ_post [list Neuroplayer_pick $name]
		return ""
	}

	if {[regexp "_file" $name]} {
		set fn [LWDAQ_get_file_name 0 [file dirname [set config($name)]]]
		if {![file exists $fn]} {
			Neuroplayer_print "WARNING: File \"$fn\" does not exist."
			return $fn
		}
		set config($name) $fn
		set info($name\_tail) [file tail $fn]
		return $fn
	}
	if {[regexp "_dir" $name]} {
		set dn [LWDAQ_get_dir_name [set config($name)]]
		if {![file exists $dn]} {
			Neuroplayer_print "WARNING: Directory \"$dn\" does not exist."
			return $dn
		}
		set config($name) $dn
		if {$name == "video_dir"} {
			set info(video_cache) [list]
			Neuroplayer_print "Clearing video cache:\
				new or refreshed video directory" verbose
		}
		return $dn
	}
	return ""
}

#
# Neuroplayer_list prints a list of NDF files and their metadata
# comments. The routine takes as input a list of files. If the list
# is empty, it asks the user to select the files to list. The list
# contains links to open an archive in the Player, to open in the
# overview window, and to edit metadata.
#
proc Neuroplayer_list {{index 0} {fl ""}} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	# Get a list of files.
	if {$fl == ""} {
		set fl [LWDAQ_get_file_name 1]
		if {$fl == ""} {
			return ""
		}
	}
	set fl [lsort -dictionary $fl]

	# If the index is greater than zero, we look for a matching list window. If
	# we find it, we raise it and return.
	if {$index > 0} {
		set w $info(window)\.list_$index
		if {[winfo exists $w]} {
			raise $w
			return ""
		}
	}

	# If the index is zero, find a free window name.
	if {$index == 0} {
		set index 1
		while {[winfo exists [set w $info(window)\.list_$index]]} {
			incr index
		}
	}

	# Now we have the index providing an unused list name, so we create the window.
	toplevel $w
	wm title $w "List of [llength $fl] Selected Archives"

	# We will write the list in a text widget with text bindings.
	LWDAQ_text_widget $w 70 40
	LWDAQ_enable_text_undo $w.text
	$w.text tag configure textbutton -background $info(textbutton_color)
	$w.text tag bind textbutton <Enter> {%W configure -cursor arrow}
	$w.text tag bind textbutton <Leave> {%W configure -cursor xterm}

	# Present all the files.
	set i 1
	foreach fn $fl {
		LWDAQ_print -nonewline $w.text "[file tail $fn]   " $info(title_color)
		if {[catch {LWDAQ_ndf_data_check $fn} error_message]} {
			LWDAQ_print $w.text ""
			LWDAQ_print $w.text "ERROR: $error_message.\n"
			continue
		}
		$w.text tag bind s_$i <Button> [list LWDAQ_post \
			[list Neuroplayer_jump "[file tail $fn] 0.0 * Selected from list"]]
		$w.text insert end "  Step  " "s_$i textbutton"
		$w.text insert end "   "
		$w.text tag bind e_$i <Button> [list LWDAQ_post \
			[list Neuroplayer_metadata_view $fn]]
		$w.text insert end "  Metadata  " "e_$i textbutton"
		$w.text insert end "   "
		$w.text tag bind o_$i <Button> [list LWDAQ_post \
			[list Neuroplayer_overview $fn]]
		$w.text insert end "  Overview  " "o_$i textbutton"
		$w.text insert end "\n"
		set metadata [LWDAQ_ndf_string_read $fn]
		set comments [LWDAQ_xml_get_list $metadata "c"]
		foreach c $comments {
			$w.text insert end [string trim $c]\n
		}
		$w.text insert end "\n"
		incr i
		LWDAQ_support
	}

	# Returnn successful.
	return ""
}

#
# Neuroplayer_metadata_write writes the contents of a text window, which is
# $w.text, into the metadata of a file $fn. We use this procedure in the Save
# button of the metadata display window.
#
proc Neuroplayer_metadata_write {w fn} {
	LWDAQ_ndf_string_write $fn [string trim [$w.text get 1.0 end]]\n
	return ""
}

#
# Neuroplayer_metadata_view reads the metadata from an NDF file called $fn and
# displays the metadata string in a metadata viewing panel. You can edit the
# string and save it to the same file with a Save button.
#
proc Neuroplayer_metadata_view {fn} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	# Determine the file name.
	switch $fn {
		"play" {set fn $config(play_file)}
		default {
			if {![file exists $fn]} {
				Neuroplayer_print "ERROR: File \"$fn\" does not exist."
				return ""
			}
		}
	}

	# Check the file.
	if {[catch {LWDAQ_ndf_data_check $fn} error_message]} {
		Neuroplayer_print "ERROR: Checking archive, $error_message."
		return ""
	}

	# If the metadata viewing panel exists, destroy it. We are going to make a
	# new one.
	set w $info(window)\.metadata
	if {[winfo exists $w]} {destroy $w}

	# Create a new top-level text window that is a child of the Neuroplayer
	# window. Bind the Command-S key to save the metadata.
	toplevel $w
	wm title $w "[file tail $fn] Metadata, Neuroplayer $info(version)"
	LWDAQ_text_widget $w 60 20
	LWDAQ_enable_text_undo $w.text
	LWDAQ_bind_command_key $w s [list Neuroplayer_metadata_write $w $fn]

	# Create the Save button.
	frame $w.f
	pack $w.f -side top
	button $w.f.save -text "Save" -command [list Neuroplayer_metadata_write $w $fn]
	pack $w.f.save -side left

	# Print the metadata to the text window.
	LWDAQ_print $w.text [LWDAQ_ndf_string_read $fn]

	return ""
}

#
# Neuroplayer_seek_time determines the index of the clock message that occurs
# just before seek_time and also just after seek time. If the seek time lies
# exactly upon a clock message, the before and after clock messages will be the
# same. When the routine searches through an archive for the correct clock
# messages, it starts at the beginning and proceeds in steps small enough to be
# less than one complete clock cycle. The clock messages use their sample value
# to measure time. The sample value counts up from zero to max_sample and then
# drops to zero again. The clock messages arrive at clocks_per_second. If
# max_sample = 65536 and clocks_per_second = 128, as is the case for our
# telemetry receivers, one complete clock cycle is 65536 / 128 Hz =  512 s. If
# the archive is uncorrupted, it will contain a continuous sequence of clock
# messages with incrementing sample values, with the exception of clock messages
# with value max_sample, which will be followed by a message with sample value
# zero. The seek routine finds time points in the archive quickly because it
# does not have to look at all the clock messages in the archive. If the archive
# is severely corrupted, with blocks of null messages and missing data, the seek
# routine can fail to notice jumps in the clock messages and so fail to note
# that its time calculation is invalid. As an alternative to jumping through the
# archive, the Neuroplayer_sequential_time routine starts at the first clock
# message and counts clock messages, adding one clock period to its measurement
# of archive time for every clock message, irrespective of the values of the
# messages. Both routines take the same parameters and return four numbers:
# lo_time, lo_index, hi_time, and hi_index. The "end clock" is the clock message
# that follows the last message in the archive. The end clock is not itself
# included in the archive. If our Neurorecorder was free-running during our
# recording, the end clock will be the first message in the next archive. If our
# Neurorecorder was re-synchronizing, the end clock will have been discarded and
# never written to disk. Even if the archive consists entirely of clock
# messages, the seek routine assumes that the clock message corresponding to the
# end of the archive is the one that would follow the final clock message in the
# archive. The routine will choose the time of the end clock for hi_time and
# hi_index if the seek time is equal to or greater than the length of the
# archive. If the seek time is -1, the routine takes this to mean that it should
# find the end time of the archive, which will be the time and index of the end
# clock, even though this clock is not included in the archive. Note that the
# index of a message is its index in the archive's data block, when we divide
# the block into messages. Messages are at least core_message_length long, and
# my have an arbitrary payload attached to the end, as given by the payload
# parameter in the NDF's metadata. The byte address of a message is the byte
# number of the first byte of the message within the archive's data block. The
# return string "0 2 0 2" means time zero occurs at message index 2 in the
# archive. The message with index 2 is the third message in the data block of
# the archive. We might obtain such a result when we specify seek time of 0 and
# apply it to an archive that, for some reason, does not start with a clock
# message. We can pass in optional values for lo_time and lo_index, where the
# seek should start from these values. The lo_time should be the play time that
# is correct for message lo_index within the file.
#
proc Neuroplayer_seek_time {fn payload seek_time {lo_time 0.0} {lo_index 0}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {$config(sequential_play)} {
		return [Neuroplayer_sequential_time $fn $payload $seek_time $lo_time $lo_index]
	}

	set jump_scale 0.1
	set message_length [expr $info(core_message_length) + $payload]

	if {$seek_time < 0} {set seek_time -1}
	if {$lo_index == 0} {set lo_time 0.0}
	set hi_time $lo_time
	set hi_index $lo_index

	scan [LWDAQ_ndf_data_check $fn] %u%u data_start data_length
	set end_index [expr round($data_length / $message_length) - 1]

	set f [open $fn r]
	fconfigure $f -translation binary
	set jump_size $info(max_message_value)
	set value -1
	set previous_clock_value -1
	set clock_time $lo_time
	set previous_clock_time $lo_time
	set index $lo_index
	set previous_clock_index $lo_index
	set num_consecutive_non_clocks -1
	while {$index <= $end_index} {
		# We read the index'th message in the archive and read its
		# id, value, and timestamp from the file.
		seek $f [expr $data_start + ($message_length * $index)]
		binary scan [read $f $message_length] cSc id value timestamp
		set id [expr $id & 0xff]
		set value [expr $value & 0xffff]
		set timestamp [expr $timestamp & 0xff]

		if {($id == 0) & ($timestamp != 0)} {
			# We have found a clock message. The id is zero and the timestamp is
			# not zero. If the timestamp were zero, this would be either a null
			# message or a corrupted clock message. All clock messages have a
			# non-zero firmware number in their timestamp field.
			set num_consecutive_non_clocks 0

			# Check to see if this is the first clock message we have found.
			if {$previous_clock_value < 0} {
				# If this is the first clock message, as indicated by the
				# negative previous_clock_value, we intialize our clock message
				# tracking.
				set previous_clock_value $value
				set previous_clock_time $lo_time
				set clock_time $lo_time
			} else {
				# If this is not our first clock message, we save the existing
				# clock time and calculate the new clock time using the
				# difference in the clock message values. We never jump more
				# than max_message_value messages through an archive, so we are
				# certain that the difference in the values gives us an
				# unambiguous measurement of the time difference.
				if {$previous_clock_value != $value} {
					set previous_clock_time $clock_time
					set clock_time [expr $clock_time \
						+ 1.0 * ($value - $previous_clock_value) / $info(clocks_per_second)]
					if {$value < $previous_clock_value} {
						set clock_time [expr $clock_time + $info(clock_cycle_period)]
					}
				}
			}
			if {($clock_time > $seek_time) && ($seek_time > 0)} {
				if {$jump_size == 1} {
					# We moved one message at a time from the previous clock,
					# which had time less than the seek time, and now we arrive
					# at a clock with time greater than the seek time. So the
					# previous and current clocks straddle the seek time. The
					# two times should be separated by exactly one clock period,
					# but their indices can be separated by many transmitter
					# messages. If there are missing clock messages in the
					# recording, the two times can be separated by many clock
					# periods, as when there is missing data from a recording.
					set lo_time $previous_clock_time
					set lo_index $previous_clock_index
					set hi_time $clock_time
					set hi_index $index
					set index [expr $end_index + 1]
				} else {
					# We jumped past the clock that is just after the seek time,
					# or there is no such clock just after the seek time. We
					# don't know which yet, but to find out, we reduce the jump
					# size and go back to the previous clock. We must restore
					# the clock time to the previous clock time and the index to
					# the previous clock index.
					set jump_size [expr round($jump_scale*$jump_size)]
					set clock_time $previous_clock_time
					set index $previous_clock_index
				}
			} else {
				if {$clock_time == $seek_time} {
					# This is the ideal case of seek time within the archive
					# range and we find a clock that has exactly that time. Thus
					# the lo and hi clocks are the same.
					set lo_time $clock_time
					set lo_index $index
					set hi_time $lo_time
					set hi_index $lo_index
					set index [expr $end_index + 1]
				} else {
					# The clock time is still less than the seek time, so we
					# must keep going to find a higher clock time. We jump
					# farther into the archive, after saving the current clock
					# value and index.
					set previous_clock_value $value
					set previous_clock_index $index
					set index [expr $index + $jump_size]
					if {$index > $end_index} {
						if {$jump_size == 1} {
							# Our previous clock message is the last message in
							# the archive. The next clock message is the end
							# clock, and our clock time is either less than the
							# seek time or we are seeking the end time. So we
							# use the index that is just past the end of the
							# archive and we increment our clock time by one
							# clock period to get both the lo and hi clocks.
							set lo_time [expr $clock_time + 1.0/$info(clocks_per_second)]
							set lo_index $index
							set hi_time $lo_time
							set hi_index $lo_index
						} else {
							# We jumped past the end of the archive, missing
							# some messages between our current clock and the
							# end. So reduce the jump size and go back to the
							# previous clock.
							set jump_size [expr round($jump_scale*$jump_size)]
							set index $previous_clock_index
						}
					}
				}
			}
		} else {
			# This message is not a clock message. Either we have just jumped to
			# this location in the archive, ready to search for the next clock
			# message, or we have been stepping through the archive one message
			# at a time performing the search. We must step to the next message.
			# The message may be a null message or a corrupted clock message or
			# a valid data message. In all cases, we take a step forward.
			incr index

			# We keep track of the number of non-clocks. If we encounter more
			# than is possible in valid data, we force another jump. If this
			# jump takes us past the end of the archive, we set the time and
			# index parameters as best we can.
			incr num_consecutive_non_clocks
			if {$num_consecutive_non_clocks >= $info(max_consecutive_non_clocks)} {
				set num_consecutive_non_clocks 0
				set index [expr $index + $jump_size]
				if {$index > $end_index} {
					set lo_time [expr $clock_time + 1.0/$info(clocks_per_second)]
					set lo_index $index
					set hi_time $lo_time
					set hi_index $lo_index
					break
				}
			}

			if {$index > $end_index} {
				# Our index now points past the end of the archive, to the end
				# clock.
				if {$jump_size <= 1} {
					# The jump size is 1, which means we have examined every
					# message between the previous clock and the end clock. So
					# we can determine the end clock time by adding a clock
					# period to the previous clock time. We know that the
					# previous clock time was either less than the seek time or
					# we were seeking the end clock, so we will use the end
					# clock for both our clocks.
					set lo_time [expr $clock_time + 1.0/$info(clocks_per_second)]
					set lo_index $index
					set hi_time $lo_time
					set hi_index $lo_index
				} else {
					# The jump size is more than 1, so we may have jumped over a
					# clock message that lies between the previous clock and the
					# end clock. We must go back to the previous clock and use a
					# smaller jump size.
					set index $previous_clock_index
					set jump_size [expr round($jump_scale*$jump_size)]
				}
			}
		}

		LWDAQ_support
	}

	close $f

	if {$num_consecutive_non_clocks >= $info(max_consecutive_non_clocks)} {
		Neuroplayer_print "WARNING: Archive [file tail $fn] severely corrupted,\
			consider sequential navigation."
	}

	return "$lo_time $lo_index $hi_time $hi_index"
}

#
# Neuroplayer_sequential_time has the same format as Neuroplayer_seek_time
# but proceeds through the archive calculating time by counting every single
# clock message. We use this routine with corrupted archvies, in which the time
# represented by the values of the clock messages is so distorted as to be useless.
# Instead of using the clock message values, we assume every clock message represents
# a time increment of one clock period, and we search through every clock message
# to find the correct time.
#
proc Neuroplayer_sequential_time {fn payload seek_time {lo_time 0.0} {lo_index 0}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	set message_length [expr $info(core_message_length) + $payload]
	set block_length [expr $message_length * $info(sequential_block_length)]
	set image_width [expr round(sqrt($block_length)) + 10]
	set image_name "_Neuroplayer_sequential_image_"
	lwdaq_image_destroy $image_name
	lwdaq_image_create -width $image_width -height $image_width	-name $image_name

	if {$seek_time < 0} {set seek_time -1}
	if {$lo_index == 0} {set lo_time 0.0}
	set hi_time $lo_time
	set hi_index $lo_index

	scan [LWDAQ_ndf_data_check $fn] %u%u data_start data_length
	set end_index [expr ($data_length / $message_length) - 1]

	set f [open $fn r]
	fconfigure $f -translation binary

	set clock_time $lo_time
	set index $lo_index
	set done 0
	while {!$done} {
		seek $f [expr $data_start + ($index * $message_length)]
		set data [read $f $block_length]
		set data_size [string length $data]

		lwdaq_data_manipulate $image_name clear
		lwdaq_data_manipulate $image_name write 0 $data

		if {$seek_time >= 0} {
			set target_lo [expr ($seek_time - $clock_time) * $info(clocks_per_second)]
			set target_lo [expr round($target_lo - fmod($target_lo,1))]
			set target_hi [expr $target_lo + 1]
		} else {
			set target_lo -1
			set target_hi -1
		}

		set clocks [lwdaq_receiver $image_name \
			"-payload $payload \
			-size [expr $data_size / $message_length] \
			clocks $target_lo $target_hi -1"]
		scan $clocks %d%d%d%d%d%d num_errors num_clocks num_messages \
			local_lo_index local_hi_index last_index
		set block_end_time [expr $clock_time \
			+ 1.0 * $num_clocks / $info(clocks_per_second)]

		if {$seek_time >= 0} {
			if {$block_end_time > $seek_time} {
				set lo_index [expr $index + $local_lo_index]
				set lo_time [expr $clock_time \
					+ 1.0 * $target_lo / $info(clocks_per_second)]
				if {$lo_time == $seek_time} {
					set hi_index $lo_index
					set hi_time $lo_time
				} else {
					set hi_index [expr $index + $local_hi_index]
					set hi_time [expr $clock_time \
						+ 1.0 * $target_hi / $info(clocks_per_second)]
				}
				set done 1
			} else {
				set lo_index $last_index
				set lo_time [expr $block_end_time - 1.0 / $info(clocks_per_second)]
				set hi_index [expr $index + $num_messages]
				set hi_time $block_end_time
				set clock_time $block_end_time
			}
		} else {
			set lo_index [expr $index + $num_messages]
			set lo_time $block_end_time
			set hi_index $lo_index
			set hi_time $lo_time
			set clock_time $block_end_time
			if {$index >= $end_index} {
				set done 1
			}
		}
		set index [expr $index + ($data_size / $message_length)]
		if {$index > $end_index} {set done 1}
		LWDAQ_support
	}

	close $f

	return "$lo_time $lo_index $hi_time $hi_index"
}

# Neuroplayer_end_time determines the time interval spanned by a file.
# It calls Neuroplayer_seek_time with value -1 to obtain the length of
# the archive. We curtail the end time to two decimal places in order to
# avoid display problems for archives that have unusual end times as a result
# of data loss during recording.
#
proc Neuroplayer_end_time {fn payload {ref_time 0} {ref_index 0}} {
	scan [Neuroplayer_seek_time $fn $payload -1 $ref_time $ref_index] \
		%f%u%f%u lo_time lo_index hi_time hi_index
	set end_time [Neuroplayer_play_time_format $hi_time]
	if {fmod($end_time,1) != 0} {
		set end_time [format %.2f $end_time]
	}
	return $end_time
}

#
# Neuroplayer_filter applies a band-pass or band-stop filter to the current
# signal. We will first explain how the band-pass filter works. The routine
# takes the discrete Fourier transform and eliminates or attenuates its
# components according to four frequencies we specify in Hertz as arguments to
# the routine. These are band_lo_end, band_lo_center, band_hi_center, and
# band_hi_end. All components below band_lo_end and above band_hi_end are
# eliminated. All components between band_lo_center and band_hi_center are left
# intact and unaltered. The components between band_lo_end and band_lo_center
# are scaled linearly so that a component at band_lo_end is multiplied by zero,
# a component half-way between band_lo_end and band_lo_center is multiplied by
# one half, and a component at band_lo_center is multiplied by one. The same
# linear scaling occurs from band_hi_end down to band_hi_center, but in the
# opposite frequency direction. By this means, the routine obtains the spectrum
# of a band-pass filtered signal. A band-stop filter it obtains by taking the
# band-pass spectrum and subtracting it from the original spectrum. We select a
# band-stop filter by clearing the bandpass flag to zero. This flag is set by
# default, so our default filter is a band-pass filter. We implement a high-pass
# filter by setting band_lo_end and band_lo_center to zero. We implement lo-pass
# by setting band_hi_center and band_hi_end to a frequency greater than or equal
# to half the signal sample rate. The routine returns the total power of the
# remaining components, which is the sum of their squares. If either "show" or
# "replace" is set, the routine calculates the inverse transform of the filtered
# signal, which is what the filtered signal looks like. The values it obtains
# from the inverse transform are rounded to the nearest integer, so they remain
# sixteen-bit ADC counts. If the zero-frequency component has been removed by
# the filtering, the filtered signal will contain negative values. Any time the
# filter removes the zero-frequency component, we add to the filtered signal
# values a sample offset so as to bring the values into the range 0-65535. If,
# after adding this offset, the value is still less than zero, we clip to zero,
# and if it becomes greater than 65535, we clip to 65535. If "show" is set, the
# routine plots the inverse transform in the value versus time display. If
# "replace" is set, the routine replaces the original info(values) string with
# the filtered values strin. The routine does not replace the info(signal)
# string, which will still contain the reconstructed signal as a list of numbers
# alternating between signal timestamps and signal values. By default, show and
# replace are cleared and bandpass is set.
#
proc Neuroplayer_filter {band_lo_end band_lo_center \
		band_hi_center band_hi_end \
		{show 0} {replace 0} {bandpass 1}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	# Check the inputs.
	foreach f "$band_lo_end $band_lo_center $band_hi_center $band_hi_end" {
		if {![string is double -strict $f]} {
			error "invalid frequency \"$f\""
		}
	}
	if {$band_lo_end > $band_lo_center} {
		error "cannot have band_lo_end > band_lo_center"
	}
	if {$band_lo_center > $band_hi_center} {
		error "cannot have band_lo_center > band_hi_center"
	}
	if {$band_hi_center > $band_hi_end} {
		error "cannot have band_hi_center > band_hi_end"
	}

	# Check the current spectrum.
	if {[llength $info(spectrum)] <= 1} {
		error "no spectrum exists to filter"
	}

	# Filter the current spectrum and calculate the total power.
	set filtered_spectrum ""
	set f 0
	set band_power 0.0
	foreach {a p} $info(spectrum) {
		if {($f > $band_lo_end) && ($f < $band_lo_center)} {
			set b [expr $a*($f-$band_lo_end)/($band_lo_center-$band_lo_end)]
		} elseif {($f >= $band_lo_center) && ($f <= $band_hi_center)} {
			set b $a
		} elseif {($f > $band_hi_center) && ($f < $band_hi_end)} {
			set b [expr $a*($f-$band_hi_center)/($band_hi_end-$band_hi_center)]
		} else {
			set b 0.0
		}
		if {!$bandpass} {set b [expr $a - $b]}
		append filtered_spectrum "$b $p "
		set band_power [expr $band_power + ($b * $b)/2.0]
		set f [expr $f + $info(f_step)]
	}

	# If show or replace, take the inverse transform. We round the inverse
	# transform values so as to make them integers. Our exporter expects the
	# values to be unsigned sixteen-bit values 0-65535. If our inverse transform
	# contains negative values, as it will for any filter function that excludes
	# the zero-frequency component, we must offset the values so that they
	# remain in the range 0-65536.
	if {$show || $replace} {
		set saved_config [lwdaq_config]
		lwdaq_config -fsd 0
		set filtered_values [lwdaq_fft $filtered_spectrum -inverse 1]
		eval lwdaq_config $saved_config
		if {[lindex $filtered_spectrum 0] == 0} {
			set offset_values [list]
			foreach v $filtered_values {
				set vv [expr $v + $info(sample_offset)]
				if {$vv < $info(sample_min)} {set vv $info(sample_min)}
				if {$vv > $info(sample_max)} {set vv $info(sample_max)}
				lappend offset_values $vv
			}
			set filtered_values $offset_values
		}
	}

	# If show, plot the filtered signal to the screen. If our frequency band
	# does not include zero, we add the zero-frequency component to every sample
	# value so that the filtered signal will be super-imposed upon the
	# unfiltered signal in the display.
	if {$show} {
		set filtered_signal ""
		set timestamp 0
		foreach v $filtered_values {
			append filtered_signal "$timestamp $v "
			incr timestamp
		}
		Neuroplayer_plot_signal [expr $info(channel_num) + 32] $filtered_signal
	}

	# If replace, replace the existing info(values) string with the new
	# filtered values.
	if {$replace} {
		set info(values) $filtered_values
	}

	# Return the power.
	return $band_power
}

#
# Neuroplayer_band_power selects the frequency components in info(spectrum) that
# lie between band_lo and band_hi Hertz (inclusive), calculates the sum of their
# squares and divides the sum by two. The result is a measure fo the power of
# the signal in the specified frequency band. If show is set, the routine plots
# the filtered signal on the screen by taking the inverse transform of the
# selected frequency components. If replace is set, the routine calculates the
# inverse transform of the filtered signal, making it available to the calling
# routine in the info(values) variable. Note that the routine does not change
# info(signal), which contains the reconstructed signal values and their
# timestamps, nor the spectrum of the signal. By default, the routine does not
# plot nor does it perform the inverse transform, both of which take time and
# slow down processing. The show parameter, if not zero, is used to scale the
# signal for display.
#
proc Neuroplayer_band_power {band_lo band_hi {show 0} {replace 0}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	# Check the inputs.
	foreach f "$band_lo $band_hi" {
		if {![string is double -strict $f]} {
			error "invalid frequency \"$f\""
		}
	}
	if {$band_lo > $band_hi} {
		error "cannot have band_lo_end > band_lo_center"
	}

	# Check the current spectrum.
	if {[llength $info(spectrum)] <= 1} {
		error "no spectrum exists to filter"
	}

	# We call Neuroplayer_filter with sharp upper and lower edges to
	# the pass band, and so obtain the power, plot the inverse, and prepare
	# the inverse if requested.
	return [Neuroplayer_filter $band_lo $band_lo $band_hi $band_hi $show $replace]
}

#
# Neuroplayer_band_amplitude calls Neuroplayer_band_power and converts the
# power into a standard deviation of the signal, which is the root mean square
# amplitude.
#
proc Neuroplayer_band_amplitude {band_lo band_hi {show 0} {replace 0}} {
	set power [Neuroplayer_band_power $band_lo $band_hi $show $replace]
	if {[string is double $power]} {
		return [expr sqrt($power)]
	} else {
		return $power
	}
}

#
# Neuroplayer_contiguous_band_power accepts a low and high frequency
# to define a range of frequencies to be analyzed, and then a number of
# contiguous bands into which to divide that range. It returns the power
# of the signal in each band separately in units of square counts.
#
proc Neuroplayer_contiguous_band_power {flo fhi num} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	# Check inputs.
	if {![string is double -strict $flo]} {
		error "invalid frequency \"$flo\""
	}
	if {![string is double -strict $fhi]} {
		error "invalid frequency \"$fhi\""
	}
	if {$flo >= $fhi} {
		error "cannot have flo >= fhi"
	}
	if {![string is integer -strict $num]} {
		error "invalid number of bands \"$num\""
	}

	# Calculate band width.
	set width [expr 1.0*($fhi-$flo)/$num]

	# Go through spectrum and add powers to consecutive bands until
	# we have passed fhi or readed the end of the spectrum.
	set band_powers ""
	set f 0.0
	set pwr 0.0
	foreach {a p} $info(spectrum) {
		if {$f >= $flo + $width} {
			append band_powers "[format %.2f $pwr] "
			set pwr [expr ($a * $a)/2.0]
			set flo [expr $flo + $width]
			if {$flo >= $fhi} {break}
		} elseif {$f >= $flo} {
			set pwr [expr $pwr + ($a * $a)/2.0]
		}
		set f [expr $f + $info(f_step)]
	}

	return $band_powers
}

#
# Neuroplayer_notice records the current activity even when we are running
# without graphics. The play state determines what we do next. For example,
# the state remains Play while the activity is Wait. With graphics, we show
# the state as text and the activity as the background color of the notice.
#
proc Neuroplayer_notice {activity} {
	upvar #0 Neuroplayer_info info

	if {![winfo exists $info(window)]} {return ""}
	switch $activity {
		"Idle"  {set color white}
		"Play"  {set color $info(play_color)}
		"Busy"  {set color $info(busy_color)}
		"Wait"  {set color $info(wait_color)}
		"Video" {set color $info(video_color)}
		default {error "Unknown Neuroplayer activity \"$activity\"."}
	}
	set info(play_activity) $activity
	LWDAQ_set_bg $info(play_notice) $color
	return ""
}

#
# Neuroplayer_command handles the various control commands generated by the play
# buttons. It refers to the LWDAQ event queue with the global queue_events
# variable. The routine is designed to execute immediately and instantly, so it
# does not do anything other than set up futuer actions on the queue.
#
proc Neuroplayer_command {action} {
	upvar #0 Neuroplayer_info info
	global LWDAQ_Info

	# There are certain circumstances under which refuse to perofrm the
	# requested action and complain about it too.
	if {($action == "Play") && ($info(classifier_state) == "Reprocess")} {
		Neuroplayer_print "ERROR: Cannot play during Reprocess."
		return ""
	}
	
	# A stop command should clear all pending button commands.
	if {$action == "Stop"} {
		LWDAQ_queue_clear "Neuroplayer_command*"
	}
	
	# Determine if there are any player events pending.
	set event_executing [string match "Neuroplayer_play*" $LWDAQ_Info(current_event)]
	set event_pending 0
	foreach event $LWDAQ_Info(queue_events) {
		if {[string match "Neuroplayer_play*" $event]} {
			set event_pending 1
		}
	}

	# Deal with Neuroplayer actions.
	if {$action != $info(play_state)} {
		if {!$event_executing} {
			set info(play_state) $action
			if {!$event_pending} {
				if {$action != "Stop"} {
					LWDAQ_post Neuroplayer_play
				} else {
					set info(play_state) "Idle"
				}
			}
		} else {
			if {$action != "Stop"} {
				LWDAQ_post [list Neuroplayer_command $action]
			} else {
				set info(play_state) $action
			}
		}
	}

	# Any Neuroplayer command interrupts the flow of video, so whenever the user
	# commands the player, we stop any running video.
	if {$info(video_state) != "Idle"} {
		set info(video_state) "Stop"
	}
	
	# The stop command should stop the classifier as well.
	if {$action == "Stop"} {
		Neuroclassifier_stop
	}

	return "$action"
}

#
# Neuroplayer_signal extracts or reconstructs the signal from one channel in the
# data image. It updates info(num_received) and info(standing_values). It sets
# info(sps) and info(num_messages). It returns the extracted or reconstructed
# signal. The returned signal format is a space-delimited string giving a
# sequence of messages. Each message is a timestamp followed by a sample value.
# The timestamp is an integer number of clock ticks from the beginning of the
# playback interval. The timestamps and sample values alternate in the return
# string, separated by single spaces. The "extracted" signal is a list of
# messages that exist in the data image. The "reconstructed" signal is the
# extracted signal with substitute messages inserted and bad messages removed.
# We expect info(sps) messages per second of playback. To perform extraction and
# reconstruction, the routine calls lwdaq_receiver from the lwdaq library. See
# the Receiver Manual for more information, and also the LWDAQ Command
# Reference. The routine takes two optional parameters, channel_code and
# status_only. The channel code is of the form "id" or "id:f", where "id" is the
# channel number and "f" is its nominal sample rate in samples per second. If
# the channel code is omitted or empty, we use info(channel_code). If
# status_only is true, we determine the nominal sample rate and reception status
# and return "0 0" without extracting or reconstructing the signal.
#
proc Neuroplayer_signal {{channel_code ""} {status_only 0}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	# Set the loss to 100% in case we encounter an error, we want the processor
	# to know there's no signal.
	set info(loss) 100.0

	# We split the channel code into id and sample rate.
	if {$channel_code == ""} {set channel_code $info(channel_code)}
	set parameters [split $channel_code ":"]
	set id [lindex $parameters 0]
	if {![string is integer -strict $id]} {
		Neuroplayer_print "ERROR: Invalid signal identifier \"$id\"."
		return "0 0"
	}

	# We look up how many messages were received in the activity string.
	set num_received 0
	if {[regexp " $id:(\[0-9\]*)" " $info(active_channels)" m a]} {
		set num_received $a
	}

	# We obtain the nominal sample rate from the channel code, if specified.
	# Otherwise, the sample rate will be an empty string.
	set sps [lindex $parameters 1]

	# We guess the sample rate if it is not already set to an integer value. We
	# select the lowest sample rate in the default list for which the number of
	# messages received is less than the number expected in the playback
	# interval multiplied by extra_fraction. If no sample rate satisfies this
	# condition, we use the highest rate in the list.
	if {![string is integer -strict $sps]} {
		set fl [lsort -integer -decreasing [string trim $config(default_sps)]]
		set sps [lindex $fl 0]
		foreach f $fl {
			if {![string is integer -strict $f]} {
				Neuroplayer_print "ERROR: Invalid sample rate \"$f\" in default list."
				return "0 0"
			}
			if {$num_received < [expr $config(extra_fraction) \
				* $f * $info(play_interval_copy)]} {
				set sps $f
			}
		}
	}
	if {$num_received > [expr $config(extra_fraction) \
			* $sps * $info(play_interval_copy)]} {
		if {$info(status_$id) != "Extra"} {
			Neuroplayer_print \
				"WARNING: Extra samples on channel $id\
				at $config(play_time) s in [file tail $config(play_file)]."
			set info(status_$id) "Extra"
		}
	} elseif {$num_received < [expr $config(min_reception) \
			* $sps * $info(play_interval_copy)]} {
		set info(status_$id) "Loss"
	} else {
		set info(status_$id) "Okay"
	}
	set info(sps_$id) $sps

	# If we are here only to determine the status and nominal sample rate of the
	# transmitter, we return now with an empty signal string.
	if {$status_only} {
		return "0 0"
	}

	# Set global parameters.
	set info(num_received) $num_received
	set info(sps) $sps

	# We calculate the number of messages expected and the period
	# of the nominal sample rate in clock ticks.
	set num_expected [expr $sps * $info(play_interval_copy)]
	set period [expr round(1.0 * $info(ticks_per_clock) \
		* $info(clocks_per_second) / $sps)]

	# Determine the standing value of the signal from its previous interval. If
	# the first message in the interval is missing, we will use this standing
	# value as a substitute. If there is no standing value, we extract the
	# signal and use the first extracted value as our standing value. We add the
	# new standing value to our standing value list.
	set standing_value_index [lsearch -index 0 $info(standing_values) $id]
	if {$standing_value_index < 0} {
		set signal [lwdaq_receiver $info(data_image) \
			"-payload $info(player_payload) -size $info(data_size) extract $id"]
		if {![LWDAQ_is_error_result $signal] && ([llength $signal] > 0)} {
			lappend info(standing_values) "$id [lindex $signal 1]"
		} else {
			lappend info(standing_values) "$id 0"
		}
		set standing_value_index [expr [llength $info(standing_values)] - 1]
	}
	set standing_value [lindex $info(standing_values) $standing_value_index 1]

	# Reconstruct or extract the signal.
	if {$config(enable_reconstruct)} {
		# Reconstruction involves extraction, then filling in missing
		# messages and eliminating bad messages. We may need to bring
		# one or more messages from the previous interval to add to the
		# start of this one, as a consequence of transmission scatter.
		# We have a standing value in case the first message is missing.
		# The reconstruction always returns the nominal number of messages.
		set signal [lwdaq_receiver $info(data_image) \
			"-payload $info(player_payload)\
			-size $info(data_size)\
			-glitch $config(glitch_threshold)\
			reconstruct $id $period $standing_value"]

		# Check for an error in reconstruction.
		if {[LWDAQ_is_error_result $signal]} {
			Neuroplayer_print $signal
			set signal "0 0"
			return $signal
		}

		# Reconstruction can fail if the transmit sample rate is slightly too
		# high or too low as a result of a fault in the on-board oscillator. We
		# check for this mode of failure now, and if we find it, we reconstruct
		# once again, but this time with the "divergent" option set true. We
		# deem the clocks to be divergent if the number of messages received
		# plus the number of messages missing diverges from the ideal number of
		# messages by more than the divergence threshold. When the clocks are
		# divergent with 100% reception, we will receive close to the ideal
		# number of messages, but many of them will be displaced from their
		# timing windows because the transmitter clock is too slow or too fast.
		# Each empty window increments our count of missing messages. Divergent
		# clocks give rise to a large number of missing messages while at the
		# same time the number of messages received remains high. For short
		# intervals, our divergence threshold will be hard to attain, which is
		# the behavior we desire, because divergent clocks do not cause a
		# problem for short intervals.
		scan [lwdaq_image_results $info(data_image)] %d%d%d%d%d%d \
			num_clocks num_ideal num_bad num_missing standing_value num_glitches
		if {$num_received + $num_missing - $num_ideal > $config(divergence_threshold)} {
			Neuroplayer_print "Channel [format %2d $id],\
				sample rate out of range, adapting reconstruction." verbose
			set signal [lwdaq_receiver $info(data_image) \
				"-payload $info(player_payload)\
				-size $info(data_size) \
				-glitch $config(glitch_threshold)\
				-divergent 1\
				reconstruct $id $period $standing_value"]
		}
	} else {
		# Extraction returns the messages with matching id in the recording.
		# There is no detection of duplicate of bad messages, no filling in
		# of missing messages. Thus we may get more or fewer messages than
		# the nominal number.
		set signal [lwdaq_receiver $info(data_image) \
			"-payload $info(player_payload)\
			-size $info(data_size) \
			extract $id $period"]
	}

	# Check for an error in reconstruction or extraction.
	if {[LWDAQ_is_error_result $signal]} {
		Neuroplayer_print $signal
		set signal "0 0"
		return $signal
	}

	# Set the standing values and image result string. Print a message if we are
	# set to verbose output, summarizing the reconstruction.
	set results [lwdaq_image_results $info(data_image)]
	scan [lwdaq_image_results $info(data_image)] %d%d%d%d%d%d \
		num_clocks num_messages num_bad num_missing \
			standing_value num_glitches
	if {$config(enable_reconstruct)} {
		set info(loss) [expr 100.0 * $num_missing / $num_expected]
		Neuroplayer_print "Channel [format %2d $id],\
			[format %4.1f $info(loss)]% loss,\
			$num_messages reconstructed,\
			$num_received received,\
			$num_bad bad,\
			$num_missing missing." verbose
	} else {
		set info(loss) [expr 100.0 - 100.0 * $num_messages / $num_expected]
		Neuroplayer_print "Channel [format %2d $id],\
			[format %4.1f $info(loss)]% loss,\
			$num_messages extracted,\
			$num_received received." verbose
	}
	lset info(standing_values) $standing_value_index 1 $standing_value
	set info(num_messages) $num_messages
	set config(glitch_count) [expr $config(glitch_count) + $num_glitches]

	return $signal
}

#
# Neuroplayer_values extracts the sample values from the signal. If
# reconstruction is disabled, we adjust the number of values to match the number
# of samples we expect in the playback interval. We repeat the last value if we
# have too few and remove values from the end of the list if we have too many.
#
proc Neuroplayer_values {{signal ""}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {$signal == ""} {set signal $info(signal)}

	set values ""
	foreach {t v} $signal {append values "$v "}

	if {!$config(enable_reconstruct)} {
		set missing [expr round($info(sps) * $info(play_interval_copy) \
			- [llength $values])]
		for {set m 1} {$m <= $missing} {incr m} {
			append values "[lindex $values end] "
		}
		for {set m $missing} {$m < 0} {incr m} {
			set values [lreplace $values end end]
		}
	}

	return $values
}

#
# Neuroplayer_color returns a color code that is equal to the identifier
# it is passed, unless there is a color switch value in the color table.
#
proc Neuroplayer_color {id} {
	upvar #0 Neuroplayer_config config

	set index [lsearch -index 0 $config(color_table) $id]
	if {$index >= 0} {
		return [lindex $config(color_table) $index 1]
	} else {
		return $id
	}
}

#
# Neuroplayer_spectrum calculates the discrete Fourier transform of the
# signal. It returns the spectrum as a sequence of real numbers separated by
# spaces. Each pair of numbers is the amplitude and phase of a component in the
# transform. The k'th pair represent a sinusoidal component of frequency k/NT,
# where T is the sample period and N is the number of samples. We have k = 0 to
# (N/2)-1. We note that the playback interval has length NT. If the sample
# frequency is f_s, we have f_s = 1/T. For a f_s = 512 SPS and NT = 1 s, we have
# 256 pairs of numbers, k = 0 to 255, the k'th component having frequency k/1 =
# k Hz. Each pair consists of a amplitude, a, and a phase, p, and represents a
# single sinusoidal component of frequency k/NT whose value at sample n is equal
# to a*cos(2*pi*k*n/N - p). Here we have sample n occurring at time nT. The
# final pair is the amplitude and phase of the 255-Hz component. We have not yet
# accounted for the 256-Hz component, which is the highest frequency we can
# represent with 512 SPS. The k=0 pair is the first pair, and is an exception.
# The first number in the k=0 pair is the average value of the signal and the
# second number is the amplitude of the N/2'th component. This final component
# has phase 0 or pi, and we represent this phase with the sign of the amplitude,
# positive for phase 0 and negative for phase pi. If we pass an empty string to
# the routine, it uses info(values). The procedure calls the lwdaq_fft. You can
# read more about the Fourier transform routine in the LWDAQ Command Reference.
#
proc Neuroplayer_spectrum {{values ""}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	upvar result result

	if {$values == ""} {set values $info(values)}
	set info(f_step) [expr 1.0/$info(play_interval_copy)]
	set spectrum [lwdaq_fft $values \
		-window [expr round([llength $values] * $config(window_fraction))]]
	if {[LWDAQ_is_error_result $spectrum]} {
		Neuroplayer_print $spectrum
		set spectrum "0 0"
	}

	LWDAQ_support
	return $spectrum
}

#
# Neuroplayer_overview opens an archive for examination with the Overview. If we
# are running with graphics, we create the Overview window or raise it if it
# already exists. If we already have the archive open in the Overview, we leave
# the selected interval unchanged and return an empty string. When we open a new
# archive, we select the entire archive and return the graphs provided by
# Neuroplayer_overview_plot. We can set plot_now to zero to skip the selection
# of points and return an empty string. We might do so if we want to extract an
# excerpt or select a shorter interval before plotting.
#
proc Neuroplayer_overview {{fn ""} {plot_now 1}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_overview ov_config
	global LWDAQ_Info

	# Use play file if none specified.
	if {$fn == ""} {
		set fn $config(play_file)
	}

	# If the file does not exist, complain.
	if {![file exists $fn]} {
		Neuroplayer_print "ERROR: File \"$fn\" does not exist for overview."
		return ""
	}

	# If we have closed the Overview window, discard its old settings. Without
	# graphics we keep the settings in the overview array between calls.
	set w $info(window)\.overview
	set existing_window [expr {$info(gui) && [winfo exists $w]}]
	if {$existing_window} {
		raise $w
	} elseif {$info(gui)} {
		array unset ov_config
	}

	# Check whether we are looking at the same archive.
	set fn [file normalize $fn]
	if {[info exists ov_config(fn)] && ($ov_config(fn) == $fn)} {
		return ""
	}

	# Read the payload length and determine the end time before replacing the
	# current archive in the Overview.
	set ov_config(w) $w
	set ov_config(state) "Seeking"
	if {[catch {
		set metadata [LWDAQ_ndf_string_read $fn]
		set payload [LWDAQ_xml_get_list $metadata "payload"]
		if {![string is integer -strict $payload]} {set payload 0}
		set t_end [Neuroplayer_end_time $fn $payload]
	} error_message]} {
		set ov_config(state) "Idle"
		Neuroplayer_print "ERROR: $error_message."
		return ""
	}

	# Select the entire archive. If we cannot obtain a UNIX time from the file
	# name, we use zero for the start time of the archive.
	set ov_config(fn) $fn
	set ov_config(fn_tail) [file tail $fn]
	if {![regexp {([0-9]{10})\.ndf} $ov_config(fn_tail) match atime]} {
		set atime 0
	}
	set ov_config(atime) $atime
	set ov_config(payload) $payload
	set ov_config(t_end) $t_end
	set ov_config(t_min) 0.0
	set ov_config(t_max) $t_end
	set ov_config(activity) ""
	set ov_config(state) "Idle"

	if {$existing_window} {
		$ov_config(plot) delete cursor
		$ov_config(photo) blank
	} elseif {$info(gui)} {
		# Create the Overview window and a photo in which to plot our graphs.
		toplevel $w
		wm title $w "Archive Overview, Neuroplayer $info(version)"
		set ov_config(photo) [image create photo "_Neuroplayer_ov_photo_"]
		set ov_config(cursor_cc) 0

		# Make a frame for the plot.
		set f $w.plot
		frame $f
		pack $f -side top -fill x

		# Create graph display. We create a canvas widget and display a lwdaq
		# image in the widget.
		set plot $f.canvas
		set zoom [LWDAQ_get_lwdaq_config display_zoom]
		canvas $plot -bd 2 -relief sunken \
			-width [expr round($zoom*$info(overview_width)) + 1] \
			-height [expr round($zoom*$info(overview_height)) + 1]
		pack $plot -side top -expand 1
		$plot create image 0 0 -anchor nw -image $ov_config(photo)
		bind $plot <Double-Button-1> \
			[list LWDAQ_post [list Neuroplayer_overview_jump %x %y]]
		set ov_config(plot) $plot

		# Create value controls.
		set f $w.value
		frame $f
		pack $f -side top -fill x
		label $f.notice -textvariable Neuroplayer_overview(state) \
			-fg $info(notice_color) -bg white -width 10
		pack $f.notice -side left -expand yes
		button $f.plot -text "Plot" -command \
			[list LWDAQ_post Neuroplayer_overview_plot]
		pack $f.plot -side left -expand yes
		button $f.excerpt -text "Excerpt" -command \
			[list LWDAQ_post Neuroplayer_overview_excerpt]
		pack $f.excerpt -side left -expand yes
		foreach a "SP CP NP" {
			set b [string tolower $a]
			radiobutton $f.$b -variable Neuroplayer_config(vt_mode) \
				-text $a -value $a
			pack $f.$b -side left -expand no
		}
		foreach v {v_range v_offset} {
			label $f.l$v -text $v -width [string length $v]
			entry $f.e$v -textvariable Neuroplayer_config($v) -width 5
			pack $f.l$v $f.e$v -side left -expand yes
		}
		label $f.cursor -text "  " \
			-bg [lwdaq tkcolor [Neuroplayer_color $ov_config(cursor_cc)]]
		set ov_config(cursor_label) $f.cursor
		pack $f.cursor -side left -expand yes
		bind $f.cursor <ButtonPress> {
			incr Neuroplayer_overview(cursor_cc)
			set color [lwdaq tkcolor [Neuroplayer_color \
				$Neuroplayer_overview(cursor_cc)]]
			$Neuroplayer_overview(cursor_label) configure -bg $color
			$Neuroplayer_overview(plot) itemconfigure "cursor" -fill $color
		}
		button $f.pf -text "Prev_NDF" -command \
			[list LWDAQ_post [list Neuroplayer_overview_newndf -1]]
		button $f.nf -text "Next_NDF" -command \
			[list LWDAQ_post [list Neuroplayer_overview_newndf +1]]
		pack $f.pf $f.nf -side left -expand yes

		# Create time controls
		set f $w.time
		frame $f
		pack $f -side top -fill x
		label $f.tfn -text "Archive:"
		label $f.lfn -textvariable Neuroplayer_overview(fn_tail) -width 14
		pack $f.tfn $f.lfn -side left -expand yes
		label $f.lt_min -text "t_min"
		entry $f.et_min -textvariable Neuroplayer_overview(t_min) -width 6
		bind $f.et_min <Return> [list LWDAQ_post Neuroplayer_overview_plot]
		label $f.lt_max -text "t_max"
		entry $f.et_max -textvariable Neuroplayer_overview(t_max) -width 6
		bind $f.et_max <Return> [list LWDAQ_post Neuroplayer_overview_plot]
		label $f.lt_end -text "t_end"
		label $f.et_end -textvariable Neuroplayer_overview(t_end) -width 6
		label $f.ls -text "Select:" -anchor e
		entry $f.es -textvariable Neuroplayer_config(channel_selector) -width 30
		bind $f.es <Return> [list LWDAQ_post Neuroplayer_overview_plot]
		pack $f.lt_min $f.et_min $f.lt_max $f.et_max \
			$f.lt_end $f.et_end $f.ls $f.es -side left -expand yes

		# Create activity display
		set f $w.activy
		frame $f
		pack $f -side top -fill x
		switch $LWDAQ_Info(os) {
			"MacOS" {set width 100}
			"Windows" {set width 90}
			"Linux" {set width 90}
			default {set width 90}
		}
		label $f.la -text "Samples (id:qty):" -anchor e
		label $f.ea -textvariable Neuroplayer_overview(activity) \
			-anchor w -width $width -bg $info(variable_bg)
		pack $f.la $f.ea -side left -expand yes
	}

	if {$plot_now} {return [Neuroplayer_overview_plot]}
	return ""
}

#
# Neuroplayer_overview_jump jumps to the point in the overview archive that lies
# under the coordinates (x,y) in the overview graph. We call it after a mouse
# double-click in the graph. We round the jump-to time to the nearest second so
# that accompanying synchronous video will have a key frame to show at the start
# of the interval.
#
proc Neuroplayer_overview_jump {x y} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_overview ov_config

	# Check the window and declare the overview array.
	if {![winfo exists $info(window)]} {return ""}
	if {![info exists ov_config]} {return ""}
	if {![winfo exists $ov_config(w)]} {return ""}

	# Calculate the play time.
	set ptime [expr round( 1.0 \
		* $x \
		/ $info(overview_width) \
		* ($ov_config(t_max) - $ov_config(t_min)) \
		+ $ov_config(t_min) \
		- (0.5 * $config(play_interval)) )]
	if {$ptime < 0} {set ptime 0}

	# Jump to the new location, using the file nake to seek the playback tree.
	Neuroplayer_jump "$ov_config(fn_tail) [format %.1f $ptime] \
			\"$config(channel_selector)\" \"Overview Jump\"" 0
	return ""
}

#
# Neuroplayer_overview_cursor draws a vertical line over the plot to show the
# midpoint of the current playback interval, assuming the file displayed is the
# current play file.
#
proc Neuroplayer_overview_cursor {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_overview ov_config

	# Check the window and declare the overview array.
	if {![winfo exists $info(window)]} {return ""}
	if {![info exists ov_config]} {return ""}
	if {![winfo exists $ov_config(w)]} {return ""}

	# Delete the old cursor, if any.
	$ov_config(plot) delete cursor

	# Check to see if the overview is showing the play file.
	if {[file tail $config(play_file)] != [file tail $ov_config(fn)]} {
		return ""
	}

	# Check to see if the play time is in the overview time span.
	if {($info(play_time_copy) < $ov_config(t_min)) \
		|| ($info(play_time_copy) > $ov_config(t_max))} {
		return ""
	}

	# Detect zero width interval.
	if {$ov_config(t_max) - $ov_config(t_min) <= 0} {
		Neuroplayer_print "ERROR: Cannot draw cursor on zero width overview."
		return ""
	}

	# Draw the new cursor.
	set x [expr round(1.0 \
		* ($info(play_time_copy)  \
			+ (0.5 * $info(play_interval_copy)) \
			- $ov_config(t_min)) \
		* $info(overview_width) \
		/ ($ov_config(t_max) - $ov_config(t_min)))]
	$ov_config(plot) create line "$x 0 $x $info(overview_height)" -tag "cursor" \
		-fill [lwdaq tkcolor [Neuroplayer_color $ov_config(cursor_cc)]]

	return ""
}

#
# Neuroplayer_overview_plot selects points from the current interval of the
# Overview archive. We return a list of alternating channel numbers and graphs.
# Each graph is a list of time and value pairs. With graphics enabled, we plot
# these same graphs in the Overview window using the Player's display settings.
#
proc Neuroplayer_overview_plot {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_overview ov_config

	# Check that we have an archive open and the Overview is idle.
	if {![info exists ov_config(fn)]} {return ""}
	if {$ov_config(state) != "Idle"} {return ""}
	if {$info(gui)} {
		set w $ov_config(w)
		if {![winfo exists $info(window)] || ![winfo exists $w]} {return ""}
	}

	# Check that the archive exists and is an ndf file. Extract the
	# data start address and data length.
	if {[catch {
		scan [LWDAQ_ndf_data_check $ov_config(fn)] %u%u data_start data_length
	} error_message]} {
		Neuroplayer_print "ERROR: Checking archive, $error_message."
		return ""
	}

	# Delete the old cursor, if any, and draw a grid on the overview graph.
	set ov_config(activity) ""
	if {$info(gui)} {
		$ov_config(plot) delete cursor
		lwdaq_graph "0 0" $info(overview_image) -fill 1 \
			-x_min 0 -x_max 1 -x_div $config(overview_t_div) \
			-y_min 0 -y_max 1 -y_div $config(v_div) \
			-color 1
		lwdaq_draw $info(overview_image) $ov_config(photo)
		LWDAQ_update
	}

	# Check the input parameters.
	if {$ov_config(t_min) < 0} {set ov_config(t_min) 0}

	# Create an array of graphs, one for each possible channel.
	for {set id $info(min_id)} {$id <= $info(max_id)} {incr id} {
		if {($config(channel_selector) == "*") \
			|| ([lsearch $config(channel_selector) "$id"] >= 0) \
			|| ([lsearch $config(channel_selector) "$id\:*"] >= 0) } {
			set graph($id) ""
		}
	}
	if {[lsearch $config(channel_selector) "0"] >= 0} {
		set graph(0) ""
	}

	# Seek the clock message just before and just after the plot interval.
	set ov_config(state) "Seeking"
	LWDAQ_update
	scan [Neuroplayer_seek_time $ov_config(fn) $ov_config(payload) $ov_config(t_min)] \
		%f%u%f%u ov_config(t_min) index_min dummy1 dummy2
	scan [Neuroplayer_seek_time $ov_config(fn) $ov_config(payload) $ov_config(t_max)] \
		%f%u%f%u dummy1 dummy2 ov_config(t_max) index_max

	# Read num_samples messages from the archive at random locations.
	set ov_config(state) "Reading"
	set ave_step [expr 2.0 * ($index_max - $index_min) / $config(overview_num_samples)]
	set message_length [expr $info(core_message_length) + $ov_config(payload)]
	set addr [expr $data_start + $message_length * $index_min]
	set addr_end [expr $data_start + $message_length * $index_max]
	set f [open $ov_config(fn) r]
	fconfigure $f -translation binary
	set samples ""
	while {$addr < $addr_end} {
		LWDAQ_support
		seek $f $addr
		binary scan [read $f $message_length] cSc id value timestamp
		set id [expr $id & 0xff]
		set value [expr $value & 0xffff]
		if {[info exists graph($id)] || ($id == 0)} {
			lappend samples "$id $value"
			set addr [expr $addr + $message_length * round(1 + ($ave_step-1)*rand())]
		} else {
			set addr [expr $addr + $message_length]
		}
	}
	close $f

	# Go through the list of messages, calculating the time of each message by
	# interpolating between the times of existing clock messages. We assume that
	# less than one clock cycle period of 512 s passes between clock messages so
	# that we can keep time by looking at the clock message values.
	set ov_config(state) "Analyzing"
	set offset_time -1
	set lo_time $ov_config(t_min)
	set time_step 0
	set previous_clock_index 0
	set clock_cycles 0
	set previous_clock 0
	for {set sample_num 0} {$sample_num < [llength $samples]} {incr sample_num} {
		LWDAQ_support
		scan [lindex $samples $sample_num] %u%u id value
		if {$id == 0} {
			if {$value < $previous_clock} {incr clock_cycles}
			set previous_clock $value
			set lo_time [expr $info(clock_cycle_period) * $clock_cycles \
				+ (1.0 * $previous_clock / $info(clocks_per_second))]
			if {$offset_time < 0} {set offset_time $lo_time}
			set lo_time [expr $lo_time - $offset_time]
			set next_clock_sample_num [lsearch -start \
				[expr $sample_num + 1] -index 0 $samples 0]
			if {$next_clock_sample_num > 0} {
				set next_clock [lindex $samples $next_clock_sample_num 1]
				set hi_time [expr $clock_cycles * $info(clock_cycle_period) \
					+ (1.0 * $next_clock / $info(clocks_per_second)) - $offset_time]
				if {$next_clock < $previous_clock} {
					set hi_time [expr $hi_time + $info(clock_cycle_period)]
				}
				set time_step [expr ($hi_time - $lo_time) \
					/ ($next_clock_sample_num - $sample_num)]
			} else {
				set hi_time [expr $ov_config(t_max) - $ov_config(t_min)]
				set time_step [expr ($hi_time - $lo_time) \
					/ ([llength $samples] - $sample_num)]
			}
			set previous_clock_index $sample_num
			set archive_time [expr $lo_time + $ov_config(t_min)]
		} else {
			set archive_time [expr $lo_time \
				+ $time_step * ($sample_num - $previous_clock_index) \
				+ $ov_config(t_min)]
		}
		if {[info exists graph($id)]} {
			append graph($id) "[format %.3f $archive_time] $value "
		}
	}

	# Apply a glitch filter to the graphs of values and check their lengths.
	if {$config(glitch_threshold) > 0} {
		set saved_config [lwdaq_config]
		lwdaq_config -fsd $info(overview_fsd)
		for {set id $info(min_id)} {$id <= $info(max_id)} {incr id} {
			if {[info exists graph($id)]} {
				set filtered_graph [lwdaq glitch_filter_y \
					$config(glitch_threshold) $graph($id)]
				if {![LWDAQ_is_error_result $filtered_graph]} {
					set graph($id) $filtered_graph
				}
			}
		}
		eval lwdaq_config $saved_config
	}

	# Create the plot viewing ranges from the user parameters.
	if {$info(gui)} {
		set ov_config(state) "Plotting"
		if {$config(vt_mode) == "CP"} {
			set v_min [expr $config(v_offset) - ($config(v_range) / 2) ]
			set v_max [expr $config(v_offset) + ($config(v_range) / 2) ]
			set ac 1
		} elseif {$config(vt_mode) == "NP"} {
			set v_min 0
			set v_max 0
			set ac 0
		} else {
			set v_min $config(v_offset)
			set v_max [expr $config(v_offset) + $config(v_range)]
			set ac 0
		}
	}

	# Collect the graphs in order of increasing channel number. When we select
	# all channels, we omit those with fewer points than the activity threshold.
	set graphs [list]
	for {set id 0} {$id <= $info(max_id)} {incr id} {
		if {![info exists graph($id)]} {continue}
		if {($config(channel_selector) == "*") \
			&& ([llength $graph($id)] / 2 < \
			[expr $config(overview_activity_fraction)\
			* $config(overview_num_samples)])} {continue}
		LWDAQ_support
		append ov_config(activity) "$id:[expr [llength $graph($id)] / 2] "
		lappend graphs $id $graph($id)
		if {!$info(gui) || ![winfo exists $w]} {continue}
		lwdaq_graph $graph($id) $info(overview_image) \
			-x_min $ov_config(t_min) -x_max $ov_config(t_max) \
			-y_min $v_min -y_max $v_max \
			-color [Neuroplayer_color $id] -ac_couple $ac
		lwdaq_draw $info(overview_image) $ov_config(photo)
	}

	# Re-draw the cursor and return the graphs.
	if {$info(gui)} {Neuroplayer_overview_cursor}
	set ov_config(state) "Idle"
	return $graphs
}

#
# Neuroplayer_overview_excerpt writes the selected interval of the archive to a
# new NDF file, including all channels. We name the file Xt.ndf and save it in
# the same directory as the original archive. We obtain "t" by adding t_min to
# the UNIX time taken from the original file name and rounding the sum to the
# nearest second. If we cannot obtain the UNIX time from the file name, we use
# zero in its place. We copy the original metadata and append a comment giving
# the original file name and the time interval extracted. We return the name of
# the new file.
#
proc Neuroplayer_overview_excerpt {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_overview ov_config

	set ov_config(t_min) [expr round($ov_config(t_min))]
	set ov_config(t_max) [expr round($ov_config(t_max))]

	# Check that the archive exists and is an ndf file. Extract the
	# data start address and data length.
	if {[catch {
		scan [LWDAQ_ndf_data_check $ov_config(fn)] %u%u data_start data_length
	} error_message]} {
		Neuroplayer_print "ERROR: Checking archive, $error_message."
		return ""
	}

	set ov_config(state) "Excerpt"
	LWDAQ_support

	scan [Neuroplayer_seek_time $ov_config(fn) $ov_config(payload) $ov_config(t_min)] \
		%f%u%f%u ov_config(t_min) index_min dummy1 dummy2
	scan [Neuroplayer_seek_time $ov_config(fn) $ov_config(payload) $ov_config(t_max) ] \
		%f%u%f%u dummy1 dummy2 ov_config(t_max) index_max
	set message_length [expr $info(core_message_length) + $ov_config(payload)]
	set addr [expr $data_start + $message_length * $index_min]
	set addr_end [expr $data_start + $message_length * $index_max]

	set excerpt_atime [expr round($ov_config(atime) + $ov_config(t_min))]
	set excerpt_fn [file join [file dirname $ov_config(fn)] "X$excerpt_atime\.ndf"]
	set metadata [LWDAQ_ndf_string_read $ov_config(fn)]
	LWDAQ_ndf_create $excerpt_fn $config(ndf_metadata_size)
	LWDAQ_ndf_string_write $excerpt_fn $metadata
	LWDAQ_ndf_string_append $excerpt_fn \
		"<c>Excerpt from $ov_config(fn_tail) spanning\
		$ov_config(t_min)-$ov_config(t_max) s.\
		[Neuroplayer_clock_convert [clock seconds]]</c>"
	set f [open $ov_config(fn) r]
	fconfigure $f -translation binary
	seek $f [expr $data_start + ($message_length * $index_min)]
	set contents [read $f [expr $message_length * ($index_max - $index_min)]]
	close $f
	LWDAQ_ndf_data_append $excerpt_fn $contents

	Neuroplayer_print "Created $excerpt_fn spanning\
		$ov_config(t_min)-$ov_config(t_max) of $ov_config(fn_tail)."

	set ov_config(state) "Idle"
	return $excerpt_fn
}

#
# Neuroplayer_overview_newndf finds the file that is the one $step places
# after the overview file in the Player Directory Tree, opens the new file in
# the Overview and returns its graphs.
#
proc Neuroplayer_overview_newndf {step} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_overview ov_config

	# Show that we are searching for the requested file.
	set ov_config(state) "Searching"
	LWDAQ_update

	# We obtain a list of all NDF files in the playback directory tree. If we
	# cannot find the current file in the directory tree, we abort.
	set fl [LWDAQ_find_files $config(play_dir) "*.ndf"]
	set fl [LWDAQ_sort_files $fl]
	set index [lsearch $fl $ov_config(fn)]
	if {$index < 0} {
		Neuroplayer_print "ERROR: Overview cannot find\
			$ov_config(fn_tail) in playback directory tree."
		set ov_config(state) "Idle"
		return ""
	}

	# We add step to the index of the current file to move forward or backward
	# in the sorted list. If the new index is out of range, we abort.
	set file_name [lindex $fl [expr $index + $step]]
	if {$file_name == ""} {
		Neuroplayer_print "ERROR: Overview failed to step=$step,\
			no such NDF file in playback directory tree."
		set ov_config(state) "Idle"
		return ""
	}

	# Open the new archive just as we would from the Player.
	set ov_config(state) "Idle"
	return [Neuroplayer_overview $file_name]
}

#
# Neuroclassifier_open opens the Neuroclassifier panel, which provides access to
# all Neuroclassifier functions, including the Batch Classifier. The open
# routine itself does not perform any classifier functions. All routines with
# names beginning with "Neuroclassifier" are providing services to the
# Neuroclassifier and Batch Classifier. The Neuroclassifier allows us to view,
# jump to, and manipulate a library of events. The Batch Classifier allows us to
# classify signal intervals using the library. The Neuroclassifier lists events
# like this:
#
#	archive.ndf time channel event_type baseline_power m1 m2...
#
# The Neuroclassifier expects an interval processor to produce characteristics
# lines in the same format, except the line can contain characteristics for
# multiple channels. The baseline power should be in units of kilo-square
# counts. The remaining characteristics are "metrics", each of which represent
# some property of the signal in the current playback interval, and which vary
# between 0 to 1, with 0.5 being roughly in the middle of the expected range. We
# reserve three event type words for the processor to allocate to each interval
# before classification, "N" for "Normal", meaning no event has occurred, "U"
# for "Unclassified", meaning the event has not yet been compared to a set of
# reference events for classification, and "L" for "Loss", meaning reception is
# poor.
#
# The Neuroclassifier arbitrates access to its event library by means of the
# classifier_state variable. When the Neuroclassifier is available, its state is
# "Idle". When occupied, its state is the name of the process occupying it.
# Each routine that requires access to the library checks the state before
# proceeding. Routines that provide services to other processes accept an
# optional caller argument. If the caller is the process occupying the
# Neuroclassifier, we allow the operation to proceed. An empty caller indicates
# an interactive command from the user. We print the results of interactive
# commands for the user's benefit, while commands issued by other processes
# execute silently.
#
proc Neuroclassifier_open {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	# All this routine does is create a graphical user interface, so if graphics
	# are not available, return immediately.
	if {!$info(gui)} {return ""}

	# Open the classifier window.
	set w $info(classifier_window)
	if {[winfo exists $w]} {
		raise $w
		return $w
	}
	toplevel $w
	wm title $w "Neuroclassifier for Neuroplayer $info(version)"

	# Create the classifier user interface.
	frame $w.controls1
	pack $w.controls1 -side top -fill x

	set f $w.controls1
	label $f.notice -width 15
	set info(classifier_notice) $f.notice
	Neuroclassifier_notice
	pack $f.notice -side left -expand yes

	label $f.rl -text "Match:" -fg $info(label_color)
	label $f.rv -textvariable Neuroplayer_info(classifier_match) -width 5
	pack $f.rl $f.rv -side left -expand yes

	label $f.mrl -text "Limit:" -fg $info(label_color)
	entry $f.mre -textvariable Neuroplayer_config(classifier_match_limit) -width 4
	pack $f.mrl $f.mre -side left -expand yes

	label $f.etl -text "Threshold:" -fg $info(label_color)
	entry $f.ete -textvariable Neuroplayer_config(classifier_threshold) -width 4
	pack $f.etl $f.ete -side left -expand yes

	foreach a {Stop} {
		set b [string tolower $a]
		button $f.$b -text $a -command [list Neuroplayer_command $a]
		pack $f.$b -side left -expand yes
	}

	foreach a {Continue Step Back Batch Handler} {
		set b [string tolower $a]
		button $f.$b -text $a -command [list LWDAQ_post [list Neuroclassifier_$b]]
		pack $f.$b -side left -expand yes
	}
	
	frame $w.controls2
	pack $w.controls2 -side top -fill x
	set f $w.controls2

	foreach a {x y} {
		label $f.$a\ml -text "$a\:" -fg $info(label_color)
		menubutton $f.$a\m -menu $f.$a\m.m -textvariable \
			Neuroplayer_config(classifier_$a\_metric) \
			-relief raised -indicatoron 1
		set info(classifier_$a\_menu) [menu $f.$a\m.m]
		pack $f.$a\ml $f.$a\m -side left -expand yes
	}

	label $f.tmil -text "Index:" -fg $info(label_color)
	entry $f.tmie -textvariable Neuroplayer_config(classifier_tmi) -width 2
	pack $f.tmil $f.tmie -side left -expand yes

	foreach a {Add Purge Refresh Load Reload Save Reprocess Compare} {
		set b [string tolower $a]
		button $f.$b -text $a -command [list LWDAQ_post [list Neuroclassifier_$b]]
		pack $f.$b -side left -expand yes
	}

	frame $w.data
	pack $w.data -side top -expand yes -fill both

	frame $w.data.metrics
	pack $w.data.metrics -side left

	set zoom [LWDAQ_get_lwdaq_config display_zoom]
	set size [expr round($zoom*$info(classifier_map_size))]
	set c [canvas $w.data.metrics.map -height $size -width  $size -bd 2 -relief sunken]
	set info(classifier_map) $c
	pack $c -side left -fill y

	frame $w.data.events
	pack $w.data.events -side left -expand yes -fill both

	set t [LWDAQ_text_widget $w.data.events 50 10 1 1]
	$t configure -state disabled
	$t tag configure jumpbutton -background $info(classifier_j_color)
	$t tag configure changebutton -background $info(classifier_c_color)
	$t tag configure togglebutton -background $info(classifier_d_color)
	$t tag configure disabled -background $info(classifier_d_color)
	foreach tag {jumpbutton changebutton togglebutton} {
		$t tag bind $tag <Enter> {%W configure -cursor arrow}
		$t tag bind $tag <Leave> {%W configure -cursor xterm}
	}
	set info(classifier_text) $t

	frame $w.controls3
	pack $w.controls3 -side top -fill x
	set info(classifier_enable_metric_frame) $w.controls3

	# If we reopen during reprocessing, the final refresh will fill the window.
	if {$info(classifier_state) == "Idle"} {Neuroclassifier_refresh}
	return ""
}

#
# Neuroclassifier_sigmoidal takes a value greater than zero and returns a value
# between zero and one. It takes as parameters a center and an exponent for
# its sigmoidal function. The result is formatted to three decimal places.
#
proc Neuroclassifier_sigmoidal {x center exponent} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {$x <= 0.001} {set x 0.001}
	return [format %.3f [expr 1.0 / (1.0 + pow($center/$x,$exponent))]]
}

#
# Neuroclassifier_notice updates the Neuroclassifier's notification label. It does
# not adjust the classifier state, but it uses the state to decide what to
# present in the notification label. It takes three optional arguments: caller
# name, forground color, and background color. These have default values empty,
# white, and black respectively. If the Neuroclassifier is busy, and the name is
# empty, the notice routine picks "Reprocess" or "Refresh" based upon the
# existence of the reprocessing index. If we pass any other name while busy, the
# routine does nothing. If we are not busy, and the name is empty, we display
# the numebr of entries in the current Neuroclassifier library. If the name we pass
# is not empty, we display the name. This last application of the routine is the
# one we use to display the most recent event classification with its
# processor-provided color coding in the notification label. 
#
proc Neuroclassifier_notice {{name ""} {fg white} {bg black}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {![winfo exists $info(classifier_window)]} {return ""}
	if {$info(classifier_state) != "Idle"} {
		if {$name != ""} {return ""}
		set notice $info(classifier_state)
	} elseif {$name == ""} {
		set notice "[llength $info(classifier_events)] Events"
	} else {
		set notice $name
	}
	$info(classifier_notice) configure -text $notice -fg $fg -bg $bg
	return ""
}

#
# Neuroclassifier_active tells us if the Neuroclassifier is performing classification
# on each new playback interval. It considers graphical and non-graphical users
# of the Neuroclassifier. Non-graphical users will enable the classifier with its
# enable flag. Graphical users enable it by opening the Neuroclassifier window.
#
proc Neuroclassifier_active {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	set active 0
	if {$config(enable_processing)} {
		if {$info(classifier_state) == "Reprocess"} {
			set active 1
		} elseif {[winfo exists $info(classifier_window)]} {
			set active 1
		} elseif {$info(enable_classifier)} {
			set active 1
		} elseif {$info(enable_handler) && ($info(handler_script) != "")} {
			set active 1
		}
	}
	return $active
}

#
# Neuroclassifier_plot takes an event and plots it at a point in the map
# given by the x and y metrics selected by the user. These metrics come from
# the characteristics provided with the event string. The color of the point
# on the map is given by the list of event types and colors in the Neuroclassifier
# types parameter. The relationship between the names of metrics and their
# location in the characteristics is given by the Neuroclassifier metrics
# parameters. Point (0,0) is the lower-left corner of the map. Point (1,1)
# is the upper-right corner. The tag allows the routine to tag the point
# it plots. If the tag is "displayed", we plot the point as a white square
# with tag "displayed" and "event". Otherwise, the routine deletes all points
# with tag $tag and plots the new point with the event type color.
#
proc Neuroclassifier_plot {tag event} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info
	global LWDAQ_Info

	# Abort if running in no-graphics mode.
	if {![winfo exists $info(window)]} {return ""}
	if {![winfo exists $info(classifier_window)]} {return ""}

	# Set up scaling.
	set zoom [LWDAQ_get_lwdaq_config display_zoom]
	set pointsize [expr round($zoom*$info(classifier_point_size))]
	set size [expr round($zoom*$info(classifier_map_size))]
	set c $info(classifier_map)

	set x 0
	set y 0
	set metric_index [expr $info(sii)+$info(cbo)+1]
	foreach metric $config(classifier_metrics) {
		set m [lindex $event $metric_index]
		if {$m == ""} {break}
		if {[string match -nocase $metric $config(classifier_x_metric)]} {
			set x [expr $m * $size]
		}
		if {[string match -nocase $metric $config(classifier_y_metric)]} {
			set y [expr $size * (1 - $m)]
		}
		incr metric_index
	}

	set type [lindex $event [expr $info(sii)+$info(cto)]]
	set color white
	foreach {et fc} [string trim "$config(classifier_types) Unknown black"] {
		if {[string match -nocase $et $type]} {
			set color $fc
		}
	}

	if {$tag != "displayed"} {
		# For library events, we create a point with the color
		# corresponding to the type, and we set the point so that
		# clicking on it jumps to the event.
		$c delete $tag
		set point [$c create rectangle $x $y \
			[expr $x+$pointsize] [expr $y+$pointsize] \
			-fill $color -tag "event $tag"]
		set key [lrange $event 0 $info(sii)]
		$c bind $tag <Button> [list LWDAQ_post [list Neuroclassifier_jump $key]]
	} else {
		# For displayed events, we plot a white point and we leave
		# it to the classifier processing routine to delete all
		# displayed points before arranging to plot the new set
		# of displayed points.
		set point [$c create rectangle $x $y \
			[expr $x+$pointsize] [expr $y+$pointsize] \
			-fill white -tag "event displayed"]
	}

	# Set the classification label text and color.
	if {$color != "black"} {
		Neuroclassifier_notice $type black $color
	} else {
		Neuroclassifier_notice $type black white
	}

	return $point
}

#
# Neuroclassifier_find takes an argument that claims to specify an event and
# returns an index to a matching event in the event library or a negative index
# to indicate that no such event exists. We can specify an event with an index
# or an event descriptor string. If we provide an index, the routine checks that
# the index is within range for the list. If we provide a descriptor, the
# descriptor should specify the archive name, play time, and telemetry channel
# number. The routine looks through the event list and returns the index of the
# first event that matches the descriptor, or a negative error code otherwise.
# The enabled-only flag tells the routine to ignore events that are disabled. An
# attempt to find a disabled event returns a negative value.
#
proc Neuroclassifier_find {event {enabled_only 0}} {
	upvar #0 Neuroplayer_info info

	# If we have an integer, interpret it as an event index and make sure that
	# the index is within bounds for the event list. If we cannot find the 
	# event, return an error code.
	if {[string is integer -strict $event]} {
		set index $event
		if {($index < 0) || ($index >= [llength $info(classifier_events)])} {
			return -1
		}
		if {$enabled_only && ![lindex $info(classifier_enable_list) $index]} {
			return -2
		}
	} else {
	# If we have a descriptor, look for it and return the index of the first
	# matching event. Note that there should be only one such event in the
	# list, and our event-add routine checks for duplication. If we cannot
	# find the event, return an error code.
		lassign $event fn pt id
		set index 0
		foreach reference $info(classifier_events) {
			if {([lindex $reference 0] eq $fn) \
					&& ([lindex $reference 1] == $pt) \
					&& ([lindex $reference 2] == $id) \
					&& (!$enabled_only || [lindex $info(classifier_enable_list) $index])} {
				break
			}
			incr index
		}
		if {$index == [llength $info(classifier_events)]} {
			return -3
		}
	}
	return $index
}

#
# Neuroclassifier_event returns the current library event if we can find it,
# or the event we were passed otherwise.
#
proc Neuroclassifier_event {event} {
	upvar #0 Neuroplayer_info info

	set index [Neuroclassifier_find $event]
	if {$index >= 0} {
		set event [lindex $info(classifier_events) $index]
	}
	return $event
}

#
# Neuroclassifier_highlight adds a highlight to one line of the event display.
# Text lines and map tags start at one, while the library starts at zero.
#
proc Neuroclassifier_highlight {index color} {
	upvar #0 Neuroplayer_info info

	if {($index < 0) || ![winfo exists $info(classifier_window)]} {return ""}
	set t $info(classifier_text)
	set line [expr $index + 1]
	if {[$t tag ranges event_$line] == ""} {return ""}
	set text_index $line.0
	$t tag add hilite $text_index $line.end
	$t tag configure hilite -background $color
	$t tag lower hilite
	$t see $text_index
	return $text_index
}

#
# Neuroclassifier_select removes the previous highlights and selects one event.
#
proc Neuroclassifier_select {event} {
	upvar #0 Neuroplayer_info info

	if {![winfo exists $info(classifier_window)]} {return ""}
	$info(classifier_text) tag delete hilite
	set index [Neuroclassifier_find $event]
	set text_index [Neuroclassifier_highlight $index $info(classifier_se_color)]
	return $text_index
}

#
# Neuroclassifier_jump operates upon events in the Neuroclassifier event list.
# It hilites the event in the list display, brings its point to the foreground
# in the event map, and instructs the Neuroplayer to jump to the event. The
# event can be specified as an integer index or an event string, as accepted by
# Neuroclassifier_find.
#
proc Neuroclassifier_jump {event {caller ""}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {($info(classifier_state) != "Idle") \
		&& ($caller != $info(classifier_state))} {
		Neuroplayer_print "ERROR: Neuroclassifier cannot jump during\
			$info(classifier_state)."
		return ""
	}
	set index [Neuroclassifier_find $event]
	if {$index < 0} {
		Neuroplayer_print "ERROR: Cannot find event \"[lrange $event 0 $info(sii)]\"."
		return ""
	}
	Neuroclassifier_select $index
	set event [lindex $info(classifier_events) $index]
	set jump $event
	if {$config(isolate_events)} {
		set id [lindex $event 2]
		set clist ""
		foreach offset $config(classifier_escope) {
			lappend clist [expr $id + $offset]
		}
		lset jump 2 $clist
	}
	set result [Neuroplayer_jump $jump 0]
	if {($caller == "") && ![LWDAQ_is_error_result $result]} {
		Neuroplayer_print_event $event
	}
	return ""
}

#
# Neuroclassifier_display_event writes one row of the read-only event list and
# plots the event in the two-dimensional event map. We specify the event by its
# index in classifier_events. Each line begins with three text buttons: J, C and
# either D or E. After that, we print the event, including its type, which will
# be "Unknown" when the event is first added to the list, but we can change the
# type by pressing the C button and the type will cycle through those available
# in the event classification processor that must be defined and enabled in the
# Neuroplayer for the Neuroclassifier to operate. The J button causes the
# Neuroplayer to jump to the event, where it will be processed. The D button
# disables the event. A disabled event remains in the list with a different
# background and an E button to enable it again. We reprocess disabled events
# but omit them from the map, classification, and the saved library.
# We bind the three buttons to the event using the three values that
# define the start of the event interval, although not the end of the event
# interval. These are: archive name, archive time, and telemetry channel number.
# The event will be the same every time provided we do not change the playback
# interval. A one-second interval starting at a particular time will in general
# be different from an eight-second interval starting at the same time. We bind
# the map point to the event as well, so that clicking on the map point performs
# the same jump as the J button.
#
proc Neuroclassifier_display_event {index {toggle_only 0}} {
	upvar #0 Neuroplayer_info info

	# This routine is relevant only when the classifier window is open, because it
	# deals only with graphical display.
	if {![winfo exists $info(classifier_window)]} {return ""}

	# Don't try to display a non-existent event.
	if {($index < 0) || ($index >= [llength $info(classifier_events)])} {
		return ""
	}

	# Get the text widget name, look up the event, and create the line number that
	# corresponds to the event in the text widget.
	set t $info(classifier_text)
	set event [lindex $info(classifier_events) $index]
	set line [expr $index + 1]

	# Stop may have interrupted Refresh, or the window may have reopened
	# during reprocessing. Never append a row beyond a gap in the display.
	if {[$t compare $line.0 > end-1c]} {return ""}
	if {$toggle_only && ([$t tag ranges toggle_$line] == "")} {return ""}

	# Determine if the event is enabled or disabled and set our button text to
	# match.
	set enabled [lindex $info(classifier_enable_list) $index]
	set button [expr {$enabled ? "<D>" : "<E>"}]

	# If the event is already displayed, we delete the characters in its display
	# line without deleting the line itself, and then display the event in the
	# same line. We will leave the row and scroll position intact. If the event
	# is not yet displayed, we do not delete anything, but instead add the event
	# to the end of the list. When deleting a line from the display text window,
	# note that Tk's mandatory final, empty line would remove the preceding
	# newline, so we have to take care to leavfe that empty line in place.
	$t configure -state normal
	try {
		if {$toggle_only} {
			$t replace toggle_$line.first toggle_$line.last $button \
				"toggle_$line togglebutton"
			$t tag remove disabled $line.0 $line.end
		} else {
			set key [lrange $event 0 $info(sii)]
			$t tag bind event_$line <Button> \
				[list LWDAQ_post [list Neuroclassifier_jump $index]]
			$t tag bind type_$line <Button> \
				[list LWDAQ_post [list Neuroclassifier_change $index]]
			$t tag bind toggle_$line <Button-1> \
				[list LWDAQ_post [list Neuroclassifier_toggle $index]]
			if {[$t compare $line.0 < end-1c]} {
				$t delete $line.0 [expr $line + 1].0
			}
			$t insert $line.0 " " {} "<J>" "event_$line jumpbutton" \
				"<C>" "type_$line changebutton" $button "toggle_$line togglebutton" \
				" $event\n" {}
		}
	} finally {
		$t configure -state disabled
	}

	# A disabled event we tag as disabled and we delete its point, if any, in
	# the map.
	if {!$enabled} {
		$t tag add disabled $line.0 $line.end
		$info(classifier_map) delete event_$line
	} elseif {[lindex $event [expr $info(sii)+$info(cto)]] != "Added"} {
		Neuroclassifier_plot event_$line $event
	}
	return ""
}

#
# Neuroclassifier_change cycles through the event types made available by the
# event classification processor, as well as the default event type "Unknown".
#
proc Neuroclassifier_change {event} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot change type during $info(classifier_state)."
		return ""
	}
	set index [Neuroclassifier_find $event]
	if {$index < 0} {
		Neuroplayer_print "ERROR: Cannot find event \"[lrange $event 0 $info(sii)]\"."
		return ""
	}
	set event [lindex $info(classifier_events) $index]
	set type [lindex $event [expr $info(sii)+$info(cto)]]
	set types "$config(classifier_types) Unknown black"
	set type_index [lsearch -exact $types $type]
	if {$type_index > 1} {
		lset event [expr $info(sii)+$info(cto)] [lindex $types $type_index-2]
	} else {
		lset event [expr $info(sii)+$info(cto)] [lindex $types end-1]
	}
	lset info(classifier_events) $index $event
	Neuroclassifier_display_event $index
	Neuroclassifier_select $index
	return ""
}

#
# Neuroclassifier_toggle disables or enables a single reference event. The row
# index distinguishes duplicates. Check the key in case the library has changed
# since we posted the button command. If we disable the event, we delete it from
# the map. If we enable an event, we plot it in the map and display its
# classification in the notification label.
#
proc Neuroclassifier_toggle {event {index ""}} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot toggle enable during $info(classifier_state)."
		return ""
	}
	if {($index == "") || ([lrange [lindex $info(classifier_events) $index] \
			0 $info(sii)] ne [lrange $event 0 $info(sii)])} {
		set index [Neuroclassifier_find $event]
	}
	if {$index < 0} {return ""}
	set enabled [lindex $info(classifier_enable_list) $index]
	lset info(classifier_enable_list) $index [expr {!$enabled}]
	Neuroclassifier_display_event $index 1
	Neuroclassifier_notice
	return ""
}

#
# Neuroclassifier_enabled_events returns an event list consisting of all the
# enabled events in the current event library.
#
proc Neuroclassifier_enabled_events {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	set events [list]
	foreach event $info(classifier_events) enabled $info(classifier_enable_list) {
		if {$enabled} {lappend events $event}
	}
	return $events
}

#
# Neuroclassifier_purge replaces the existing event list with one consisting
# only of the enabled events, and then displays the updated event list.
#
proc Neuroclassifier_purge {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot purge during $info(classifier_state)."
		return ""
	}
	Neuroclassifier_replace [Neuroclassifier_enabled_events]
	return ""
}

#
# Neuroclassifier_add appends an event to the library. If no event is supplied,
# compose one from the displayed play interval and jump to the interval to
# obtain its characteristics. The library now determines the display index. We
# make sure that we don't already have this event in the event library because a
# second copoy of the event would never acquire its metrics. Any lookup by
# archive, time, and channel number would always find the first copy.
#
proc Neuroclassifier_add {{index ""} {event ""}} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot add an event during $info(classifier_state)."
		return ""
	}
	if {$event == ""} {
		if {![winfo exists $info(classifier_window)]} {return ""}
		if {[string trim $config(channel_selector)] == "*"} {
			if {$info(window) == ""} {raise "."} {raise $info(window)}
			Neuroplayer_print "ERROR: All event channel numbers must be\
				specified in channel selector."
			return ""
		} elseif {[llength $config(channel_selector)] \
				!= [llength $config(classifier_escope)]} {
			if {$info(window) == ""} {raise "."} {raise $info(window)}
			Neuroplayer_print "ERROR: Channel selector must show\
				all event channel numbers and none others."
			return ""
		}
		set id [lindex [split [lindex $config(channel_selector) 0] :] 0]
		set event "[file tail $config(play_file)] $info(play_time_copy) $id Added"
		if {[Neuroclassifier_find $event] >= 0} {
			Neuroclassifier_select $event
			Neuroplayer_print "WARNING: Event [lrange $event 0 $info(sii)]\
				already in library."
			return ""
		}
		set jump 1
	} else {
		set jump 0
	}

	set index [llength $info(classifier_events)]
	lappend info(classifier_events) $event
	lappend info(classifier_enable_list) 1
	Neuroclassifier_display_event $index
	if {$jump} {
		LWDAQ_post [list Neuroclassifier_jump [lrange $event 0 $info(sii)] "Add"]
	}
	return ""
}

#
# Neuroclassifier_metric_enabled initializes the enable flag for a new metric
# even when no checkbutton has been created. Preserve any existing selection.
#
proc Neuroclassifier_metric_enabled {metric} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	set mlc [string tolower $metric]
	if {![info exists info(metric_enable_$mlc)]} {
		set info(metric_enable_$mlc) 1
	}
	return $info(metric_enable_$mlc)
}

#
# Neuroclassifier_metric changes the metric associated with one of the two
# map coordinates and re-draws the map.
#
proc Neuroclassifier_metric {axis metric} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot update plot during $info(classifier_state)."
		return ""
	}
	set config(classifier_${axis}_metric) $metric
	Neuroclassifier_refresh
	return ""
}

#
# Neuroclassifier_metric_display sets up the x-y plot menus so they each contain
# all the metrics in the classifier_metrics list. It makes a checkbutton for each
# metric to enable or disable the metric for classification.
#
proc Neuroclassifier_metric_display {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {![winfo exists $info(classifier_window)]} {return ""}

	# Set up the x and y metric selection menues. Make sure the current
	# value of the metric menu is one of those available. If not, set it
	# to the first available metric. If the metric list is empty, set
	# the menu selection to "none".
	foreach a {x y} {
		$info(classifier_$a\_menu) delete 0 end
		foreach b $config(classifier_metrics) {
			$info(classifier_$a\_menu) add command -label $b \
				-command [list LWDAQ_post [list Neuroclassifier_metric $a $b]]
		}
		if {[lsearch $config(classifier_metrics) $config(classifier_$a\_metric)] < 0} {
			set config(classifier_$a\_metric) [lindex $config(classifier_metrics) 0]
		}
		if {$config(classifier_$a\_metric) == ""} {
			set config(classifier_$a\_metric) "none"
		}
	}

	# Make a checkbutton for each available metric that will enable
	# it for classification.
	if {[llength $config(classifier_metrics)] > 0} {
		set f $info(classifier_enable_metric_frame)
		catch {destroy $f}
		frame $f
		pack $f -side top -fill x
		if {[llength $config(classifier_metrics)] > 0} {
			label $f.title -text "Classification Metrics:"
			pack $f.title -side left -expand yes
			foreach m $config(classifier_metrics) {
				set mlc [string tolower $m]
				Neuroclassifier_metric_enabled $m
				checkbutton $f.$mlc \
					-variable Neuroplayer_info(metric_enable_$mlc) \
					-text $m
				pack $f.$mlc -side left -expand yes
			}
		}
	}

	return ""
}

#
# Neuroclassifier_replace takes an event list and installs it as the
# Neuroclassifier event list, with all events enabled, and all events plotted on
# the map and drawn in the list window, with no event hilited. The calling
# routine must establish that the Neuroclassifier is idle before calling this
# routine.
#
proc Neuroclassifier_replace {event_list} {
	upvar #0 Neuroplayer_info info

	set info(classifier_events) $event_list
	set info(classifier_enable_list) [lrepeat [llength $event_list] 1]
	Neuroclassifier_refresh
	return ""
}

#
# Neuroclassifier_restore presses E for each disabled event, leaving the
# other rows, map points, and scroll position undisturbed.
#
proc Neuroclassifier_restore {} {
	upvar #0 Neuroplayer_info info

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot restor an event during $info(classifier_state)."
		return ""
	}
	foreach index [lsearch -all -exact $info(classifier_enable_list) 0] {
		Neuroclassifier_toggle [lindex $info(classifier_events) $index] $index
	}
	return ""
}

#
# Neuroclassifier_refresh sets up the metric menus and map grid, then redraws
# the entire library.
#
proc Neuroclassifier_refresh {} {
	upvar #0 Neuroplayer_info info

	set num_events [llength $info(classifier_events)]
	if {![winfo exists $info(classifier_window)]} {return $num_events}

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot refresh during $info(classifier_state)."
		return ""
	}
	
	set c $info(classifier_map)
	$c delete all
	Neuroclassifier_metric_display

	# Plot grid lines in map.
	set b [expr round([LWDAQ_get_lwdaq_config display_zoom]*$info(classifier_map_size))]
	set s [expr $b * 0.1]
	for {set a [expr $b + 4]} {$a >= 0.0} {set a [expr $a - $s]} {
		$c create line 0.0 $a $b $a -fill $info(classifier_mg_color)
		$c create line $a 0.0 $a $b -fill $info(classifier_mg_color)
	}
	$c create line 0.0 $b $b $b -fill $info(classifier_mg_color)
	$c create line $b 0.0 $b $b -fill $info(classifier_mg_color)

	# Start the list at the top. Disabled events appear in the text only.
	set t $info(classifier_text)
	$t tag delete hilite
	$t configure -state normal
	$t delete 1.0 end
	$t configure -state disabled

	set info(refresh_index) 0
	set info(classifier_state) "Refresh"
	Neuroclassifier_notice
	Neuroclassifier_refresh_step
	return $num_events
}

#
# Draw a few rows per queue event so Stop and other tools get a turn.
# The refresh index is the next library row to draw.
#
proc Neuroclassifier_refresh_step {} {
	upvar #0 Neuroplayer_info info

	if {($info(classifier_state) != "Refresh") \
		|| ![winfo exists $info(classifier_window)]} {
		set info(classifier_state) "Idle"
		Neuroclassifier_notice
		return ""
	}
	set count [llength $info(classifier_events)]
	set limit [expr min($count,$info(refresh_index)+$info(classifier_refresh_len))]
	try {
		while {$info(refresh_index) < $limit} {
			Neuroclassifier_display_event $info(refresh_index)
			incr info(refresh_index)
		}
	} on error {message options} {
		set info(classifier_state) "Idle"
		Neuroclassifier_notice
		return -options $options $message
	}
	if {$info(refresh_index) < $count} {
		LWDAQ_post Neuroclassifier_refresh_step
	} else {
		$info(classifier_text) yview moveto 0
		set info(classifier_state) "Idle"
		Neuroclassifier_notice
	}
	return ""
}

#
# Neuroclassifier_classify returns the closest library event and sets
# classifier_match to its distance from the supplied point. Only enabled
# metrics participate. When we supply a library, the nearest-neighbor engine
# retains the coordinates and we retain the complete events in the same order.
# Omit the library or pass "Reuse" to use this pair again with the same metric
# selection. An empty library clears the retained events. Without a library
# we return an empty string.
#
proc Neuroclassifier_classify {metrics {lib "Reuse"}} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	# Check the length first to avoid converting a long list to a string. A
	# failed load must not leave the previous library available for reuse.
	set reuse [expr {([llength $lib] == 1) && ($lib eq "Reuse")}]
	if {$reuse} {
		set lib $info(classifier_loaded_events)
	} else {
		set info(classifier_loaded_events) [list]
	}
	if {[llength $lib] == 0} {return ""}

	# Make a list of the indices of the enabled metrics within an event line. We
	# start with the power metric index, and we use the metric enable flags to
	# perform a selection.
	set index [expr $info(sii)+$info(cbo)+1]
	set index_list ""
	foreach m $config(classifier_metrics) {
		if {[Neuroclassifier_metric_enabled $m]} {lappend index_list $index}
		incr index
	}

	# We extract the enabled metrics from the event we want to classify.
	set enabled_metrics ""
	foreach i $index_list {
		append enabled_metrics "[lindex $metrics [expr $i-$info(sii)-$info(cbo)-1]] "
	}

	# If we are to set up the nearest neighbor algorithm, we must compose a
	# classification library containing only the metrics we want to use for
	# the nearest neighbor distance calculation. If the nearest neighbor
	# routine has already been set up, we just pass the current event into
	# the routine.
	if {[catch {
		if {$reuse} {
			set index [lwdaq nearest_neighbor $enabled_metrics]
		} else {
			set nnl ""
			foreach c $lib {
				foreach i $index_list {
					append nnl "[lindex $c $i] "
				}
			}
			set index [lwdaq nearest_neighbor $enabled_metrics $nnl]
		}
	} error_result]} {
		Neuroplayer_print "ERROR: $error_result"
		return ""
	}

	if {[LWDAQ_is_error_result $index]} {
		Neuroplayer_print $index
		Neuroplayer_print "ERROR: The classified event is incorrectly formatted."
		return ""
	}
	set closest [lindex $lib [expr $index-1]]

	set distance 0.0
	foreach i $index_list {
		set z1 [lindex $metrics [expr $i-$info(sii)-$info(cbo)-1]]
		if {![string is double -strict $z1]} {
			Neuroplayer_print "ERROR: Invalid metrics provided by processor."
			return ""
		}
		set z2 [lindex $closest $i]
		if {![string is double -strict $z2]} {
			Neuroplayer_print "ERROR: Invalid metrics provided by matching event."
			return ""
		}
		set distance [expr $distance + ($z1-$z2)*($z1-$z2)]
	}
	set info(classifier_match) [format %.3f [expr sqrt($distance)]]
	if {!$reuse} {set info(classifier_loaded_events) $lib}

	return $closest
}

#
# Neuroclassifier_processing separates a line of characteristics into one event
# per channel. We use the absolute value of classifier_tmi to select the
# threshold metric, counting from one. If the index is positive, the metric must
# be greater than or equal to the threshold. If the index is negative, the
# metric must be less than the threshold. If we find the event in the library,
# we hilite it and display its type if it passes the threshold test, or Normal
# otherwise. When re-processing the library, we replace the baseline power and
# metrics with the new values from the processor. For an event outside the
# library, a first metric of zero indicates Loss. Otherwise, we classify the
# event as Normal if it fails the threshold test. If it passes, we assign it the
# type of the closest library event within the match limit, or Unknown if there
# is no such event. We plot each event on the map. The routine composes a list
# of channel numbers with their classifications and returns this list to the
# caller. When running without graphics, the caller can use this list as the
# classification output.
#
proc Neuroclassifier_processing {characteristics} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	# Determine if we are reprocessing and clear our classification list.
	if {$info(classifier_state) == "Reprocess"} {
		set reprocessing 1
	} else {
		set reprocessing 0
	}
	set classifications [list]

	# We check to see if the processor has modified the metric list.
	# if so, we refresh the plot coordinate menus and the metric
	# enable buttons.
	if {$config(classifier_metrics) != $info(classifier_metrics_saved)} {
		Neuroclassifier_metric_display
		set info(classifier_metrics_saved) $config(classifier_metrics)
	}

	# We extract from the characteristics line the file name and play time, then
	# we make a list of separate intervals, one for each channel. To do this, we
	# assume that only the channel numbers will be integers.
	scan $characteristics %s%f fn pt
	set idcs ""
	set idc ""
	foreach a [lrange $characteristics $info(sii) end] {
		if {[string is integer $a]} {
			if {$idc != ""} {lappend idcs $idc}
			set idc $a
		} else {
			lappend idc $a
		}
	}
	lappend idcs $idc

	# Clear the previous interval if the Neuroclassifier is on display.
	if {[winfo exists $info(classifier_window)]} {
		set t $info(classifier_text)
		set c $info(classifier_map)
		$c delete displayed
		$t tag delete hilite
	}

	# Look up each channel's interval in the reference library and process, classify
	# and handle as needed. Load the library on the first nearest-neighbor
	# classification and reuse it for the remaining channels in this interval.
	set library_loaded 0
	foreach idc $idcs {
		set event ""
		set closest ""
		set id [lindex $idc 0]
		set index [Neuroclassifier_find [list $fn $pt $id] [expr {!$reprocessing}]]

		if {$index >= 0} {
			set event [lindex $info(classifier_events) $index]

			# Reprocessing preserves the archive, time, channel, and assigned
			# type. A newly added event becomes Unknown when we obtain its
			# baseline power and metrics. When replacing ane event, we keep each
			# event on one line in the display and saved library.
			set type_index [expr $info(sii)+$info(cto)]
			set added [expr {[lindex $event $type_index] == "Added"}]
			if {$added || $reprocessing} {
				set event [concat [lrange $event 0 $type_index] \
					[lrange $idc $info(cbo) end]]
				if {$added} {lset event $type_index Unknown}
				regsub -all {\r\n?|\n} $event " " event
				lset info(classifier_events) $index $event
				set library_loaded 0
				Neuroclassifier_display_event $index
			}
			Neuroclassifier_highlight $index $info(classifier_se_color)
		}

		# Reprocessing updates the library without classifying the interval
		# or executing the event handler, even for other channels in scope.
		if {$reprocessing} {continue}

		# The sign of the threshold metric index selects an upper or lower bound.
		set tmi $config(classifier_tmi)
		set tmv [lindex $idc [expr $info(cbo)+abs($tmi)]]

		if {$index >= 0} {
			# Because we have already identified the type of this event by eye,
			# and stored it as such in the event list, we can be certain of its
			# type. But even if we know the type, if the threshold metric is
			# below a lower threshold, or above an upper threshold, we will call
			# the interval normal, and we over-write its type in the event
			# string we will display.
			if {(($tmv >= $config(classifier_threshold)) && ($tmi > 0)) \
				|| (($tmv < $config(classifier_threshold)) && ($tmi < 0))} {
				set type [lindex $event [expr $info(sii) + $info(cto)]]
			} else {
				set type "Normal"
				set event [lreplace $event [expr $info(cbo)+1]\
					[expr $info(cbo)+1] "Normal"]
			}

			# And the match distance is of course zero, and the closest
			# event it itself.
			set info(classifier_match) 0.0
			set closest $event

			# Plot the event as a white square.
			Neuroclassifier_plot displayed $event
		} else {
			# We did not find the interval, so we check its threshold metric,
			# which is the one that marks the occurance of an event, to see
			# if the interval is normal, loss, or event. If it's an event, we
			# classify it by finding the closest match in the event list.
			if {(($tmv >= $config(classifier_threshold)) && ($tmi > 0)) \
				|| (($tmv < $config(classifier_threshold)) && ($tmi < 0))} {

				# If the event is a loss, we set the type to loss now, and avoid
				# performing any matching.
				if {[lindex $idc [expr $info(cbo)+1]] == 0.0} {
					set type "Loss"
				} else {
					set metrics [lrange $idc [expr $info(cbo)+1] end]
					if {!$library_loaded} {
						set closest [Neuroclassifier_classify $metrics \
							[Neuroclassifier_enabled_events]]
						if {$closest != ""} {set library_loaded 1}
					} else {
						set closest [Neuroclassifier_classify $metrics]
					}

					# A non-empty string for closest means a nearest match
					# was found. Otherwise the matching failed, perhaps because
					# the library itself is empty. We call the event Unknown if
					# the distance is greater than the match threshold. Otherwise
					# the event takes the same type as the closest match.
					if {$closest != ""} {
						if {$info(classifier_match) <= $config(classifier_match_limit)} {
							set type [lindex $closest [expr $info(sii)+$info(cto)]]
						} else {
							set type "Unknown"
						}
						if {[winfo exists $info(classifier_window)]} {
							Neuroclassifier_highlight [Neuroclassifier_find $closest 1] \
								$info(classifier_ne_color)
						}
					} else {
						set type "Unknown"
					}
				}
			} else {
				# An event with threshold metric that does not pass the
				# threshold test is Normal only if there is sufficient signal
				# reception to be sure that it has lower power. Otherwise it's a
				# Loss.
				set closest ""
				if {[lindex $idc [expr $info(cbo)+1]] > 0.0} {
					set type "Normal"
				} else {
					set type "Loss"
				}
			}

			# We plot the interval on the screen as a displayed point.
			if {[winfo exists $info(classifier_window)]} {
				Neuroclassifier_plot displayed \
					"$fn $pt $id $type [lrange $idc $info(cbo) end]"
			}
		}

		# Add the classification of this interval to our list of interval
		# classifications.
		lappend classifications [list $id $type]

		# If we have defined an event handler script, we execute it now
		# at the local scope, so that the script has access to the variables
		# type, id, fn, pt, closest, event, and of course the info and config
		# arrays of the Neuroplayer. We also provide support for a TC/PIP
		# socket whose name will be stored in sock. In the event of an error
		# we close this socket, so that the handler script does not have to
		# worry about sockets being left open. If the handler modifies the event
		# library, changes the selection of classification metrics, or loads
		# another library into the nearest-neighbor engine, it must set
		# library_loaded to zero.
		if {$info(enable_handler) && ($info(handler_script) != "")} {
			set sock "sock0"
			set action "Handle"
			if {[catch {eval $info(handler_script)} error_result]} {
				Neuroplayer_print "ERROR: $error_result"
				LWDAQ_socket_close $sock
			}
		}

		# If we are continuing, we stop only when we come to an unknown event.
		if {$info(classifier_continue) && ($type == "Unknown")} {
			Neuroplayer_command "Stop"
			set info(classifier_continue) 0
		}
	}

	# Return the classifications.
	return $classifications
}

#
# Neuroclassifier_reprocess goes through the events in the library in the order
# in which they appear. We use the Neuroplayer's current processor script to
# replace the old characteristics of every event, including disabled events.
# Neither the order of the event in the list nor the enable flags of the
# individual events changes as a result of reprocessing.
#
proc Neuroclassifier_reprocess {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot reprocess during $info(classifier_state)."
		return ""
	}
	if {!$config(enable_processing)} {
		Neuroplayer_print "ERROR: Cannot reprocess events with processing disabled."
		return ""
	}
	set info(reprocessing_index) 0
	set info(classifier_state) "Reprocess"
	Neuroclassifier_notice
	Neuroclassifier_reprocess_step
	return ""
}

#
# The jump posts a Neuroplayer Step. Post our next jump behind that Step
# so the processor can replace the metrics in the current library row.
#
proc Neuroclassifier_reprocess_step {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {$info(classifier_state) != "Reprocess"} {
		set info(classifier_state) "Idle"
		Neuroclassifier_notice
		return ""
	}

	if {!$config(enable_processing)} {
		Neuroclassifier_stop
		Neuroplayer_print "ERROR: Cannot reprocess events with processing disabled."
		set info(classifier_state) "Idle"
		Neuroclassifier_notice
		return ""
	}
	if {$info(reprocessing_index) >= [llength $info(classifier_events)]} {
		set info(classifier_state) "Idle"
		Neuroclassifier_notice
		Neuroclassifier_refresh
		return ""
	}
	try {
		Neuroclassifier_jump $info(reprocessing_index) "Reprocess"
	} on error {message options} {
		set info(classifier_state) "Idle"
		Neuroclassifier_notice
		return -options $options $message
	}
	if {$info(classifier_state) == "Reprocess"} {
		incr info(reprocessing_index)
		LWDAQ_post Neuroclassifier_reprocess_step
	}
	return ""
}

#
# Neuroclassifier_compare compares pairs of library events that pass the same
# threshold test we use in Neuroclassifier_processing. If two events have the
# same archive name, time, and channel number, we report a duplicate if their
# types agree and a contradiction if they differ. For other pairs of differing
# types, we report a mismatch if the numbers of metrics differ. Otherwise, we
# calculate the distance between the events using the enabled metrics and report
# an overlap if the distance is less than the match limit.
#
proc Neuroclassifier_compare {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	# Don't start comparing unless the Neuroclassifier is idle.
	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot compare events during $info(classifier_state)."
		return ""
	}
	
	# Make a list of the indices of the enabled metrics within a string containing
	# all the metrics, in the order they are listed in the classifier metrics names
	# string.
	set index 0
	set index_list [list]
	set metric_list [list]
	foreach m $config(classifier_metrics) {
		if {[Neuroclassifier_metric_enabled $m]} {
			lappend index_list $index
			lappend metric_list $m
		}
		incr index
	}

	# Notify the user that comparison has begun. We will be honoring the
	# threshold metric index and the threshold declared in the classifier
	# configuration.
	set tmi $config(classifier_tmi)
	set threshold $config(classifier_threshold)
	Neuroplayer_print "\nComparison of Library Events" $info(title_color)
	Neuroplayer_print "Threshold: $threshold, index: $tmi,\
		limit: $config(classifier_match_limit),\
		metrics: $metric_list\." $info(title_color)

	# Check that at least one metric is enabled.
	if {[llength $index_list] == 0} {
		Neuroplayer_print "ERROR: No events metrics enabled for comparison.\n"
		return ""
	}

	# Compare only enabled reference events.
	set events [Neuroclassifier_enabled_events]
	if {[llength $events] == 0} {
		Neuroplayer_print "ERROR: No enabled events in library to compare.\n"
		return ""
	}

	# The metric we will be using with the threshold is pointed to by the
	# threshold metric index, but |index| = 1 should point to the first metric,
	# and the first metric is element zero in our event, so we subtract one from
	# the absolute value of tmi to get the threshold metric index in events e1
	# and e2. Note that the sign of tmi is used to indicate whether or not the
	# threshold should be an upper or lower limit.
	set etmi [expr abs($tmi) - 1]

	# We are about to start a comparison, which will take a little while,
	# so notify the user and take ownership of the event library.
	set info(classifier_state) "Compare"
	Neuroclassifier_notice
	
	# Compare each pair of events that pass the threshold test.
	set count 0
	while {[llength $events] > 1} {
		set event1 [lindex $events 0]
		set e1 $event1
		foreach v {fn pt id et bp} {
			set $v\_1 [lindex $e1 0]
			set e1 [lrange $e1 1 end]
		}
		set events [lrange $events 1 end]
		set tmv [lindex $e1 $etmi]
		if {($tmv == "") || (($tmi > 0) && ($tmv < $threshold)) \
			|| (($tmi < 0) && ($tmv >= $threshold))} {continue}
		foreach event2 $events {
			set e2 $event2
			foreach v {fn pt id et bp} {
				set $v\_2 [lindex $e2 0]
				set e2 [lrange $e2 1 end]
			}
			set tmv [lindex $e2 $etmi]
			if {($tmv == "") || (($tmi > 0) && ($tmv < $threshold)) \
				|| (($tmi < 0) && ($tmv >= $threshold))} {continue}
			if {($fn_1 == $fn_2) && ($pt_1 == $pt_2) && ($id_1 == $id_2)} {
				if {$et_1 == $et_2} {
					Neuroplayer_print "Duplicates:"
					Neuroplayer_print_event $event1
					Neuroplayer_print_event $event2
				} else {
					Neuroplayer_print "Contradiction:"
					Neuroplayer_print_event $event1
					Neuroplayer_print_event $event2
				}
			} else {
				if {$et_1 != $et_2} {
					if {[llength $e1]*[llength $e2] > 0} {
						if {[llength $e1] == [llength $e2]} {
							set separation 0
							foreach i $index_list {
								set separation [expr $separation + \
									pow([lindex $e1 $i]-[lindex $e2 $i],2)]
							}
							set separation [expr sqrt(1.0*$separation)]
							if {$separation < $config(classifier_match_limit)} {
								incr count
								Neuroplayer_print \
									"Overlap (Separation = [format %.3f $separation]):"
								Neuroplayer_print_event $event1
								Neuroplayer_print_event $event2
							}
						} else {
							Neuroplayer_print "Mismatch:"
							Neuroplayer_print_event $event1
							Neuroplayer_print_event $event2
						}
					}
				}
			}
			LWDAQ_support
			if {$info(classifier_state) != "Compare"} {
				set info(classifier_state) "Idle"
				Neuroclassifier_notice
				return ""			
			}
		}
	}
	set info(classifier_state) "Idle"
	Neuroclassifier_notice
	Neuroplayer_print "Done with $count Overlaps." $info(title_color)
	return ""
}

#
# Neuroclassifier_stop stops all classifier processes and updates
# the notification label.
#
proc Neuroclassifier_stop {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	LWDAQ_queue_clear "Neuroclassifier_reprocess"
	LWDAQ_queue_clear "Neuroclassifier_refresh"
	LWDAQ_queue_clear "Neuroclassifier_compare"
	LWDAQ_queue_clear "Neuroclassifier_batch Classify"
	if {$info(classifier_state) != "Idle"} {
		set info(classifier_state) "Stop"
		Neuroclassifier_notice
	}
	return ""
}

#
# Neuroclassifier_step takes one step forwards in the playback archive and
# classifies it.
#
proc Neuroclassifier_step {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot step forward during $info(classifier_state)."
		return ""
	}
	if {!$config(enable_processing)} {
		Neuroplayer_print "ERROR: Interval processing must be enabled for classification."
		return ""
	}
	set info(classifier_continue) 0
	Neuroplayer_command "Step"
	return ""
}

#
# Neuroclassifier_back takes one step backwards in playback archive and
# classifies it.
#
proc Neuroclassifier_back {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot step back during $info(classifier_state)."
		return ""
	}
	if {!$config(enable_processing)} {
		Neuroplayer_print "ERROR: Interval processing must be enabled for classification."
		return ""
	}
	set info(classifier_continue) 0
	Neuroplayer_command "Back"
	return ""
}

#
# Neuroclassifier_continue starts playing the playback archive and classifying
# every interval, but sets a flag that will stop playback when we reach an
# unknown event.
#
proc Neuroclassifier_continue {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot continue during $info(classifier_state)."
		return ""
	}
	if {!$config(enable_processing)} {
		Neuroplayer_print "ERROR: Interval processing must be enabled for classification."
		return ""
	}
	set info(classifier_continue) 1
	Neuroplayer_command "Play"
	return ""
}

#
# Neuroclassifier_batch opens the Batch Classification panel. We select one or
# more characteristics files and specify the channels to process in the Channel
# Numbers entry. We compare intervals that pass the threshold test with events
# in the library. We write events of the selected types to one or more output
# files and print the event counts in the text window.
#
proc Neuroclassifier_batch {{state "Create"}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {$info(classifier_state) != "Idle"} {return ""}
	set w $info(window)\.nbc

	if {$state == "Create"} {
		if {[winfo exists $w]} {
			raise $w
			return ""
		}
		
		# Reset only the Batch Classifier entries, including the old event types.
		array unset info npc_*
		set info(npc_dmp) "*.txt"
		set info(npc_exclusive) 0
		set info(npc_all_types) "$config(classifier_types) Unknown black"
		foreach {type color} $info(npc_all_types) {
			set info(npc_$type) 0
		}
		set info(npc_processing_channels) "1 2 3 4"
		set info(npc_show_loss) 0

		if {!$info(gui)} {
			set info(npc_t) $info(text)
			return ""
		}
		
		toplevel $w
		wm title $w "Batch Classification for Neuroplayer $info(version)"

		set f [frame $w.f1]
		pack $f -side top -fill x

		label $f.fl -text "Input:" -fg $info(label_color)
		button $f.scf -text "Pick Files" -command {
			set fn [LWDAQ_get_file_name 1]
			if {$fn != ""} {
				set Neuroplayer_info(npc_fnl) $fn
				LWDAQ_print $Neuroplayer_info(npc_t) \
					"Picked [llength $Neuroplayer_info(npc_fnl)] input files."
			}
		}
		button $f.scd -text "Apply Pattern to Directory" -command {
			set dn [LWDAQ_get_dir_name]
			if {$dn != ""} {
				set Neuroplayer_info(npc_fnl) \
					[LWDAQ_find_files $dn $Neuroplayer_info(npc_dmp)]
				LWDAQ_print $Neuroplayer_info(npc_t) \
					"Found [llength $Neuroplayer_info(npc_fnl)] input files\
					matching \"$Neuroplayer_info(npc_dmp)\" in \"[file tail $dn]\"."
			}
		}
		label $f.lmatch -text "Pattern:"
		entry $f.ematch -textvariable Neuroplayer_info(npc_dmp)
		pack $f.fl $f.scf $f.scd $f.lmatch $f.ematch -side left -expand yes

		label $f.ofl -text "Output:" -fg $info(label_color)
		set info(npc_ofn) [file join $config(play_dir) "Events.txt"]
		button $f.sof -text "Specify File" -command {
			set fn [LWDAQ_put_file_name [file tail $Neuroplayer_info(npc_ofn)]]
			if {$fn != ""} {set Neuroplayer_info(npc_ofn) $fn}
		}
		pack $f.ofl $f.sof -side left -expand yes
		label $f.tl -text "Threshold:" -fg $info(label_color)
		entry $f.te -textvariable Neuroplayer_config(classifier_threshold) -width 6
		pack $f.tl $f.te -side left
		label $f.tmil -text "Index:" -fg $info(label_color)
		entry $f.tmie -textvariable Neuroplayer_config(classifier_tmi) -width 3
		pack $f.tmil $f.tmie -side left

		set f [frame $w.f2]
		pack $f -side top -fill x
		label $f.cl -text "Controls:" -fg $info(label_color)
		button $f.go -text "Classify" -command {
			if {$Neuroplayer_info(classifier_state) == "Idle"} {
				LWDAQ_post [list Neuroclassifier_batch "Classify"]
			}
		}
		button $f.stop -text "Stop" -command {Neuroplayer_command "Stop"}
		button $f.allt -text "All Types" -command {
			foreach {type color} $Neuroplayer_info(npc_all_types) {
				set Neuroplayer_info(npc_$type) 1
			}
		}
		button $f.not -text "No Types" -command {
			foreach {type color} $Neuroplayer_info(npc_all_types) {
				set Neuroplayer_info(npc_$type) 0
			}
		}
		pack $f.cl $f.go $f.stop $f.allt $f.not -side left -expand yes
		label $f.ssl -text "Channel Numbers:"
		entry $f.sse -textvariable Neuroplayer_info(npc_processing_channels) \
			-width 35
		pack $f.ssl $f.sse -side left
		label $f.ll -text "Limit:" -fg $info(label_color)
		entry $f.le -textvariable Neuroplayer_config(classifier_match_limit) \
			-width 6
		pack $f.le $f.ll -side right

		set f [frame $w.types]
		pack $f -side top -fill x
		label $f.tl -text "Types:" -fg $info(label_color)
		pack $f.tl -side left
		foreach {type color} $info(npc_all_types) {
			set b [string tolower $type]
			checkbutton $f.$b -variable Neuroplayer_info(npc_$type) -text $type
			pack $f.$b -side left
		}
		checkbutton $f.exclusive -variable Neuroplayer_info(npc_exclusive) \
			-text "Exclusive" -fg $info(label_color)
		pack $f.exclusive -side right
		checkbutton $f.sl -variable Neuroplayer_info(npc_show_loss) \
			-text "Loss" -fg $info(label_color)
		pack $f.sl -side right

		set info(npc_t) [LWDAQ_text_widget $w 110 20 1 1]
		LWDAQ_enable_text_undo $info(npc_t)

		set f [frame $w.metrics]
		pack $f -side top -fill x
		label $f.tl -text "Metrics:" -fg $info(label_color)
		pack $f.tl -side left
		foreach m $config(classifier_metrics) {
			set mlc [string tolower $m]
			Neuroclassifier_metric_enabled $m
			checkbutton $f.$mlc \
				-variable Neuroplayer_info(metric_enable_$mlc) \
				-text $m
			pack $f.$mlc -side left -expand yes
		}
	}

	if {$state == "Classify"} {		
		if {(![info exists info(npc_fnl)]) || ([llength $info(npc_fnl)] == 0)} {
			LWDAQ_print $info(npc_t) "ERROR: Select input files."
			return ""
		}
		if {![info exists info(npc_ofn)]} {
			LWDAQ_print $info(npc_t) "ERROR: Specify output files."
			return ""
		}
		set entire_lib [Neuroclassifier_enabled_events]
		set lib [list]
		set selected_types ""
		if {$info(npc_exclusive)} {
			foreach {type color} $info(npc_all_types) {
				if {$info(npc_$type)} {
					append selected_types "$type "
				}
			}
		}
		foreach c $entire_lib {
			set selected 0
			if {$selected_types == ""} {
				set selected 1
			} else {
				foreach et $selected_types {
					if {[lsearch $c $et] >= 0} {set selected 1}
				}
			}
			if {$selected} {
				lappend lib $c
			}
		}
		if {[llength $lib] < 1} {
			LWDAQ_print $info(npc_t) "ERROR: No library events exist or are selected."
			return ""
		}

		# Check the threshold metric index before we open the output file.
		set tmi $config(classifier_tmi)
		set threshold $config(classifier_threshold)
		if {![string is integer -strict $tmi] || ($tmi == 0) \
			|| (abs($tmi) > [llength $config(classifier_metrics)])} {
			LWDAQ_print $info(npc_t) "ERROR: Invalid threshold metric index \"$tmi\"."
			return ""
		}
		set etmi [expr $info(cbo)+abs($tmi)]

		set metrics_start [expr $info(cbo)+1]
		set metrics_end [expr $info(cbo)+[llength $config(classifier_metrics)]]
		set match_count 0
		set event_count 0
		set total_interval_count 0
		set total_loss_count 0

		try {
			set of [open $info(npc_ofn) w]
		} on error {error_message} {
			LWDAQ_print $info(npc_t) \
				"ERROR: Cannot write \"$info(npc_ofn)\", $error_message."
			return ""
		}
		LWDAQ_print $info(npc_t) "Opened \"$info(npc_ofn)\" for output."

		# We have all elements in place, including the output file ready
		# to write, so set the classifier state.
		LWDAQ_print $info(npc_t) "Start Classification" $info(title_color)
		set info(classifier_state) "Batch"
		Neuroclassifier_notice
		
		# Here is the error-catching clause for the loop through the input
		# files. Any error that occurs within this clause will be handled
		# by its error clause.
		try {
			
			# Go through the characteristics files, performing classification on
			# all selected channels that are present.
			foreach fn [lsort -dictionary $info(npc_fnl)] {

				# Print the file name and open the file. If we encounter an error
				# opening the file, we exit.	
				LWDAQ_print -nonewline $info(npc_t) "[file tail $fn] "
				set f [open $fn r]
				try {
					set characteristics [string trim [read $f]]
				} finally {
					close $f
				}
						
				# Check to see if the output file has the correct form for
				# automatic output file naming. This form is M, a ten-digit
				# unsigned integer, an underscore, a string, and finally the
				# extension .txt. If the event file has this format, we check
				# if the characteristics file also has this format. If so, we
				# construct the new event file name by replacing the old event
				# file's timestamp with the new characteristics file timestamp.
				# We close the old event file and open a new one.
				if {[regexp {M[0-9]{10}_(.*?)\.txt} $info(npc_ofn) match efs]} {
					if {[regexp {M([0-9]{10})_.*?\.txt} $fn match ts]} {
						set info(npc_ofn) [file join [file dirname $info(npc_ofn)] \
							M$ts\_$efs\.txt]
						close $of
						set of [open $info(npc_ofn) w]
					}
				}
	
				# We are going to count events of each selected type for each selected
				# signal in this file, so we define variables for these counts. We
				# will count intervals and loss intervals individually also.
				for {set id $info(min_id)} {$id <= $info(max_id)} {incr id} {
					if {[lsearch $info(npc_processing_channels) $id] >= 0} {
						set info(npc_en_$id) 1
						set loss_count_$id 0
						set count_$id 0
						foreach {type color} $info(npc_all_types) {
							if {[info exists info(npc_$type)] && $info(npc_$type)} {
								set match_count_$id\_$type 0
							}
						}
					} else {
						set info(npc_en_$id) 0
					}
				}
	
				# We will count the number of intervals in the file as well.
				set file_interval_count 0
	
				# For each characteristics line, we check to see if the interval
				# is an event, and if so, what kind of event. We check for loss
				# and new events.
				foreach c [split $characteristics \n] {
					incr file_interval_count
					set archive [lindex $c 0]
					set play_time [lindex $c 1]
					set c [lrange $c 2 end]
					while {[llength $c] > 0} {
						set id [lindex $c 0]
						if {![string is integer -strict $id]} {
							error "Invalid characteristics in \"[file tail $fn]\"."
						}
						incr count_$id
						if {$info(npc_en_$id)} {
							incr total_interval_count
							set tmv [lindex $c $etmi]
							if {[lindex $c $metrics_start] == 0.0} {
								incr loss_count_$id
								incr total_loss_count
							} elseif {(($tmv >= $threshold) && ($tmi > 0)) \
								|| (($tmv < $threshold) && ($tmi < 0))} {
								incr event_count
								set baseline_pwr [lindex $c $info(cbo)]
								set metrics [lrange $c $metrics_start $metrics_end]
								if {$event_count == 1} {
									set closest [Neuroclassifier_classify $metrics $lib]
								} else {
									set closest [Neuroclassifier_classify $metrics]
								}
								if {$closest == ""} {
									error "Cannot classify channel $id at\
										$play_time s in $archive."
								}
								if {$info(classifier_match) <= \
										$config(classifier_match_limit)} {
									set type [lindex $closest \
										[expr $info(sii)+$info(cto)]]
								} else {
									set type "Unknown"
								}
								set event "$archive $play_time $id $type\
									$baseline_pwr $metrics"
								if {[info exists info(npc_$type)] && $info(npc_$type)} {
									puts $of $event
									incr match_count
									incr match_count_$id\_$type
								}
							}
						}
						set c [lrange $c [expr $metrics_end+1] end]
					}
					LWDAQ_support
					if {$info(classifier_state) != "Batch"} {
						close $of
						set info(classifier_state) "Idle"
						Neuroclassifier_notice
						LWDAQ_print $info(npc_t) ""
						LWDAQ_print $info(npc_t) "Classification aborted by stop command."
						return ""
					}
				}
				
				# We complete the single line we began with the file name above,
				# and record the event counts for each selected channel and
				# selected event type.
				for {set id $info(min_id)} {$id <= $info(max_id)} {incr id} {
					if {$info(npc_en_$id)} {
						LWDAQ_print -nonewline $info(npc_t) "$id " $info(title_color)
						foreach {type color} $info(npc_all_types) {
							if {[info exists info(npc_$type)] && $info(npc_$type)} {
								LWDAQ_print -nonewline $info(npc_t) \
									"[set match_count_$id\_$type] "
							}
						}
						if {$info(npc_show_loss)} {
							LWDAQ_print -nonewline $info(npc_t) \
								"[set loss_count_$id] [set count_$id] " $info(label_color)
						}
					}
				}
				
				# End the output line for this input file.
				LWDAQ_print $info(npc_t) ""
			}
		} on error {error_message} {
			LWDAQ_print $info(npc_t) ""
			LWDAQ_print $info(npc_t) "ERROR: $error_message"
			catch {close $of}
			set info(classifier_state) "Idle"
			Neuroclassifier_notice
			return ""
		}
		
		# We are done with all the input files, so close the output file,
		# report, and return the Neuroclassifier to Idle.
		catch {close $of}
		LWDAQ_print $info(npc_t) "Total of $total_interval_count intervals,\
			$total_loss_count with signal loss,\
			$event_count passed the threshold test,\
			$match_count matched types."
		LWDAQ_print $info(npc_t) "Done." $info(title_color)
		set info(classifier_state) "Idle"
		Neuroclassifier_notice
	}
	return ""
}

#
# Neuroclassifier_save writes only the enabled events in the library to
# a file, one event per line. If we do not specify a file name, the routine
# opens a file browser and suggests the name Event_Library.txt.
#
proc Neuroclassifier_save {{name ""}} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {$info(classifier_state) != "Idle"} {return ""}
	if {$name == ""} {set name [LWDAQ_put_file_name "Event_Library.txt"]}
	if {$name == ""} {return ""}

	set event_list [Neuroclassifier_enabled_events]
	set f [open $name w]
	foreach event $event_list {puts $f "$event"}
	close $f
	set omitted [expr {[llength $info(classifier_events)] - [llength $event_list]}]
	if {$omitted > 0} {
		Neuroplayer_print "WARNING: Omitted $omitted disabled event(s) from\
			[file tail $name]. Use <E> to enable them and save again."
	}
	return ""
}

#
# Neuroclassifier_load reads a library from a text file. Check all the lines
# before replacing the working library. The number of metrics may differ from
# that of the current processor, particularly when preparing to reprocess.
#
proc Neuroclassifier_load {{name ""}} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info
	global LWDAQ_Info

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot load during $info(classifier_state)."
		return ""
	}
	if {($config(classifier_library_file) != "") \
		&& [file exists [file dirname $config(classifier_library_file)]]} {
		set LWDAQ_Info(working_dir) [file dirname $config(classifier_library_file)]
	}
	if {$name == ""} {set name [LWDAQ_get_file_name]}
	if {$name == ""} {return ""}
	if {![file exists $name]} {
		Neuroplayer_print "ERROR: Cannot find \"[file tail $name]\"."
		return ""
	}

	set event_list [list]
	set line 0
	set f [open $name r]
	try {
		while {[gets $f event] >= 0} {
			incr line
			set event [string trim $event]
			if {$event == ""} {continue}
			if {[catch {llength $event} n] || ($n < $info(sii)+$info(cto)+1) \
					|| ![string match -nocase "*.ndf" [lindex $event 0]] \
					|| ![string is double -strict [lindex $event 1]] \
					|| ![string is integer -strict [lindex $event $info(sii)]]} {
				Neuroplayer_print "ERROR: Bad event on line $line of [file tail $name]."
				return ""
			}
			foreach value [lrange $event [expr $info(sii)+$info(cbo)] end] {
				if {![string is double -strict $value]} {
					Neuroplayer_print "ERROR: Bad value on line $line of [file tail $name]."
					return ""
				}
			}
			lappend event_list $event
		}
	} finally {
		close $f
	}

	set config(classifier_library_file) $name
	Neuroclassifier_replace $event_list
	return ""
}

#
# Neuroclassifier_reload reads the last selected library without opening
# the file browser. A successful reload discards unsaved changes.
#
proc Neuroclassifier_reload {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {$info(classifier_state) != "Idle"} {
		Neuroplayer_print "ERROR: Cannot reload during $info(classifier_state)."
		return ""
	}
	if {$config(classifier_library_file) == ""} {
		Neuroplayer_print "ERROR: No event library specified. Use Load to select one."
		return ""
	}
	Neuroclassifier_load $config(classifier_library_file)
	return ""
}

#
# Neuroclassifier_handler manages classification-triggered response to playback
# intervals. Depending upon the action we pass it, it will create an Event
# Handler window, pick a handler file, edit a handler file, or delete a handler.
# When the handler script is executed, it checks the "action" variable to see
# if it is "Load", "Draw", "Handle", or "Unload" and acts accordingly.
#
proc Neuroclassifier_handler {{action "Create"}} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	set hw $info(handler_window)
	set hc $info(handler_container)
	set hf $info(handler_frame)
	
	if {$action == "Create"} {
		# Without graphics, we do nothing. By default, the handler's text
		# output will be directed to stdout.
		if {!$info(gui)} {return ""}
	
		# Open the event handler window.
		if {[winfo exists $hw]} {
			raise $hw
			return $hw
		}
		toplevel $hw
		wm title $hw "Event Handler for Neuroplayer $info(version)"
		
		# Draw control frame.
		frame $hw.controls
		pack $hw.controls -side top -fill x
		set f $hw.controls
		
		# Draw file and delete buttons.
		foreach a {Pick Edit Load Unload} {
			set b [string tolower $a]
			button $f.$b -text "$a" \
				-command [list LWDAQ_post [list Neuroclassifier_handler $a]]
			pack $f.$b -side left -expand 1
		}
	
		# Draw enable checkbutton.
		checkbutton $f.enable -text "Enable" \
			-variable Neuroplayer_info(enable_handler)
		pack $f.enable -side left -expand 1
		
		# Draw file name entry box.
		frame $hw.fn
		pack $hw.fn -side top -fill x
		set f $hw.fn
		label $f.hfl -text "Handler File:" -fg $info(label_color)
		entry $f.hfe -textvariable Neuroplayer_config(handler_file) -width 60
		pack $f.hfl $f.hfe -side left -expand 1
		
		# The Neuroclassifier supplies the container. The handler creates its
		# own frame within the container when we ask it to draw.
		frame $hc -highlightthickness 3 -highlightbackground gray25 \
			-padx 4 -pady 4
		pack $hc -side top -fill x
		
		# Create a text widget and assign it to the handler text output.
		set info(handler_text) [LWDAQ_text_widget $hw 70 10 1 0]
		bind $info(handler_text) <Destroy> {
			set Neuroplayer_info(handler_text) $Neuroplayer_info(text)
		}
		
		# Restore the controls of a loaded handler without resetting its state.
		Neuroclassifier_handler "Draw"
		return $hw
	}

	if {$action == "Draw"} {
		if {!$info(gui) || ($info(handler_script) == "")} {return ""}
		if {![winfo exists $hc] || [winfo exists $hf]} {return ""}
		try {
			eval $info(handler_script)
		} on error {error_message} {
			LWDAQ_print $info(handler_text) "ERROR: $error_message"
		}
		return ""
	}
	
	if {$action == "Pick"} {
		set fn [LWDAQ_get_file_name]
		if {$fn != ""} {
			set config(handler_file) $fn
			LWDAQ_print $info(handler_text) "Picked \"$config(handler_file)\"."
			return $fn
		} else {
			return ""
		}
	}

	if {$action == "Edit"} {
		LWDAQ_edit_script Open $config(handler_file)
		LWDAQ_print $info(handler_text) "Opened editor for \"$config(handler_file)\"."
		return ""
	}
	
	if {$action == "Unload"} {
		try {
			# Remove the widgets before the handler unsets their variables.
			if {$info(gui) && [winfo exists $hf]} {
				destroy $hf
				$hc configure -width 1 -height 1
			}
			eval $info(handler_script)
		} on error {error_message} {
			LWDAQ_print $info(handler_text) "ERROR: $error_message"
		} finally {
			set info(handler_script) ""
			set info(enable_handler) 0
		}
		return ""
	}
	
	if {$action == "Load"} {
		try {
			set f [open $config(handler_file) r]
			try {
				set script [read $f]
			} finally {
				close $f
			}
			Neuroclassifier_handler "Unload"
			eval $script
			set info(handler_script) $script
			LWDAQ_print $info(handler_text) "Loaded \"$config(handler_file)\"."
			Neuroclassifier_handler "Draw"
		} on error {error_message} {
			LWDAQ_print $info(handler_text) "ERROR: $error_message"
		}
		return ""
	}
	
	return ""
}

#
# 
#

#
# Neurotracker_extract use ALT or TCB power measurements to estimate the
# movement of a transmitter during the current playback interval. The routine
# divides he interval into tracker_sample_rate * play_interval "slices". For
# each slice, the routine calculates a position. The slices combined represent
# the movement. Not only does the routine calculate a raw position, but it also
# low-pass filters the position as directed by the filter_divisor parameter and
# so obtains a smoothed position. The routine calculates activity as the
# distance moved by the smoothed position during the interval. For each slice
# the routine produces seven numbers: x, y, and z unfiltered, x, y, and z
# filtered, and activity. In the case of an ALT, the routine calculates the
# position of the power centroid of the transmitter. In the case of a TCB, it
# returns the coordinates of the TCB's top antenna, which is the antenna that
# recorded the greatest power from the transmitter. Having calculated these
# seven numbers for a slice, the routine adds to the list all the ALT detector
# coil powers, or the TCB top antenna power followed by the top antenna index.
# The routine relies upon a prior call to lwdaq_receiver filling a list that
# exists in the lwdaq library's private variable space. This list contains
# pointers to the current channel's messages in the current data image. The
# extraction routine calls either lwdaq_alt or lwdaq_tcb to obtain the slice
# data, and it is these routines that make use of the list the lwdaq_receiver
# fills out. The list allows the routines to find the message payloads that they
# need to calculate position and return median power values. The filtering
# performed by this routine is first-order. To start the filter, we use the
# filtered position from the final slice of the previous interval. Each
# telemetry channel has its own tracker history variable of the form
# info(track_id) where "id" is the channel number. The extract routine sets the
# tracker history equal to the final slice of the previous interval followed by
# all the slices of this interval. In the routine, the current channel number's
# history is referred to simply as "track".
#
proc Neurotracker_extract {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info(track_$info(channel_num)) track

	# We multiply the tracker sample rate by the playback interval to obtain the
	# number of slices we use for location tracking. We round the result to the
	# nearest integer and use at least one slice.
	set num_slices [expr $config(tracker_sample_rate) * $config(play_interval)]
	if {$num_slices < 1.0} {
		set num_slices 1
	} else {
		set num_slices [expr round($num_slices)]
	}

	# Determine the number of detectors.
	set num_detectors [expr [llength $config(tracker_coordinates)]/3]

	# If the playload length is zero, we have no tracking information. We fill
	# the tracker history with zeros for raw x, y, and z, filtered x, y, and z,
	# and activity, but no entries for coil powers. The fake history contains
	# num_slices + 1 entries, because the history usually contains the final
	# slice from the previous interval as the first entry.
	if {$info(player_payload) < 1} {
		set track [list]
		for {set slice_num 0} {$slice_num <= $num_slices} {incr slice_num} {
			lappend track "0.0 0.0 0.0 0.0 0.0 0.0 0.0"
		}
		return ""
	}

	# Determine if this is a lossy interval.
	if {$info(loss)/100.0 < (1-$config(tracker_min_reception))} {
		set lossy 0
	} else {
		set lossy 1
	}

	# Set error flag.
	set error_flag 0

	# If we have a signal for the current channel, obtain a tracker measurement,
	# which will be one line per slice.
	if {($info(signal) != "0 0") && !$lossy} {
		if {[catch {
			if {$info(player_payload) == $info(tracker_tcb_payload)} {
				set alt_result [lwdaq_tcb $info(data_image) \
					$config(tracker_coordinates) \
					-slices $num_slices]
			} else {
				set alt_result [lwdaq_alt $info(data_image) \
					$config(tracker_coordinates) \
					-payload $info(player_payload) \
					-scale $config(tracker_decade_scale) \
					-extent $config(tracker_extent_radius) \
					-slices $num_slices \
					-background $config(tracker_background)]
			}
		} error_result]} {
			Neuroplayer_print $error_result
			set error_flag 1
		}
	}

	# Check that the final slice of an existing track contains seven numerical
	# values. If it does not, discard the track.
	if {[info exists track]} {
		if {[catch {
			scan [lindex $track end] %f%f%f%f%f%f%f \
				x1 y1 z1 xx1 yy1 zz1 activity
		} n] || ($n != 7)} {
			unset track
		}
	}

	# If we have no signal, reception is poor, or we encountered an error, we
	# use the previous track for the current interval. If we have no track or it
	# contains the wrong number of slices, we make one with zeros for the raw
	# and filtered coordinates and activity.
	if {($info(signal) == "0 0") || $lossy || $error_flag} {
		if {![info exists track] || ([llength $track] != $num_slices+1)} {
			set track [list]
			for {set slice_num 0} {$slice_num <= $num_slices} {incr slice_num} {
				lappend track "0.0 0.0 0.0 0.0 0.0 0.0 0.0"
			}
		}
		return ""
	}

	# Split up the tracker result into a list delimited by line breaks.
	set alt_result [split [string trim $alt_result] \n]

	# To start our filter, we use the filtered position from the last slice of
	# the previous interval. We retain only this slice of the previous track. If
	# we have no history for this channel, we use the raw position from the
	# first slice of the current interval and zero for activity. We omit the
	# coil powers because we never refer to them in the initial slice.
	if {[info exists track]} {
		set track [list [lindex $track end]]
	} else {
		set first_position [lrange [lindex $alt_result 0] 0 2]
		lassign $first_position xx1 yy1 zz1
		set track [list "$first_position $first_position 0.000"]
	}

	# We generate the filtered centroid position with a single-pole recursive
	# low-pass filter governed by a single constant a0, from which we derive a
	# second constant b1 = 1 - a0. We obtain a0 from a look-up table using the
	# ratio of the sample rate to the cut-off frequency, which we present to the
	# user as filter_divisor.
	set index [lsearch -index 0 $info(tracker_filter_database) \
		$config(tracker_filter_divisor)]
	set a0 [lindex $info(tracker_filter_database) $index 1]
	set b1 [expr 1.0 - $a0]

	# We create the history for this interval by filtering the raw centroid
	# position and calculating acitivty. For each slice, we create a string with
	# the raw position, filtered position, activity, and coil powers. The units
	# of position are the same as those in the coil coordinate array. The units
	# of activity are these same units divided by seconds. Activity for each
	# slice is the absolute distance moved by the filtered position from the
	# previous slice to the current slice, multiplied by the sample rate to
	# produce a value for speed, which is our measurement of activity.
	foreach slice $alt_result {
		scan $slice %f%f%f x0 y0 z0
		set xx0 [format %.6f [expr ($xx1 * $b1) + ($a0 * $x0)]]
		set yy0 [format %.6f [expr ($yy1 * $b1) + ($a0 * $y0)]]
		set zz0 [format %.6f [expr ($zz1 * $b1) + ($a0 * $z0)]]
		set activity [format %.2f [expr $config(tracker_sample_rate) * \
			sqrt(($xx1-$xx0)*($xx1-$xx0) \
			+ ($yy1-$yy0)*($yy1-$yy0) \
			+ ($zz1-$zz0)*($zz1-$zz0))]]
		lappend track "$x0 $y0 $z0\
			$xx0 $yy0 $zz0\
			$activity\
			[lrange $slice 3 end]"
		set xx1 $xx0
		set yy1 $yy0
		set zz1 $zz0
	}

	# In verbose mode, we print the unfiltered position and powers from the
	# final tracker slice.
	set final_slice [lindex $track end]
	Neuroplayer_print "Tracker: [lrange $final_slice 0 2]\
		[lrange $final_slice 7 end]" verbose

	# Return an empty string.
	return ""
}

#
# Neurotracker_open opens the tracker window and creates the graphical images and
# photos required to plot the tracks.
#
proc Neurotracker_open {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	global LWDAQ_Info

	# Abort if we don't have graphics.
	if {!$info(gui)} {return ""}

	# Open the tracker window, unless it exists already.
	set w $info(tracker_window)
	if {[winfo exists $w]} {
		raise $w
		return $w
	}
	toplevel $w
	wm title $w "Neurotracker for Neuroplayer $info(version)"

	# Create configuration fields.
	set f [frame $w.config]
	pack $f -side top -fill x
	foreach a {decade_scale extent_radius} {
		label $f.l$a -text $a
		entry $f.e$a -textvariable Neuroplayer_config(tracker_$a) -width 4
		pack $f.l$a $f.e$a -side left -expand yes
	}

	label $f.lsps -text "sample_rate"
	menubutton $f.msps -menu $f.msps.m \
		-textvariable Neuroplayer_config(tracker_sample_rate) \
		-relief raised -indicatoron 1
	menu $f.msps.m
	foreach x {1 2 4 8 16 32 64} {
		$f.msps.m add command -label "$x" -command \
			[list set Neuroplayer_config(tracker_sample_rate) $x]
	}
	$f.msps configure -width 3
	pack $f.lsps $f.msps -side left -expand yes

	label $f.ldiv -text "filter_divisor"
	menubutton $f.mdiv -menu $f.mdiv.m \
		-textvariable Neuroplayer_config(tracker_filter_divisor) \
		-relief raised -indicatoron 1
	menu $f.mdiv.m
	foreach x {1 8 16 32 64 128 256 512} {
		$f.mdiv.m add command -label "$x" -command \
			[list set Neuroplayer_config(tracker_filter_divisor) $x]
	}
	$f.mdiv configure -width 3
	pack $f.ldiv $f.mdiv -side left -expand yes

	label $f.lp -text "persistence"
	menubutton $f.mp -menu $f.mp.m \
		-textvariable Neuroplayer_config(tracker_persistence) \
		-relief raised -indicatoron 1
	menu $f.mp.m
	foreach x {"None" "Path" "Mark"} {
		$f.mp.m add command -label "$x" -command \
			[list set Neuroplayer_config(tracker_persistence) $x]
	}
	pack $f.lp $f.mp -side left -expand yes

	checkbutton $f.tsc -text "Coils" \
		-variable Neuroplayer_config(tracker_show_coils)
	pack $f.tsc -side left -expand yes

	# Create control buttons.
	set f [frame $w.control]
	pack $f -side top -fill x
	foreach a {Play Step Stop Repeat Back} {
		set b [string tolower $a]
		button $f.$b -text $a -command "Neuroplayer_command $a"
		pack $f.$b -side left -expand yes
	}
	button $f.clear -text Clear -command Neurotracker_clear
	pack $f.clear -side left -expand yes
	label $f.li -text "Time (s):"
	entry $f.ei -textvariable Neuroplayer_config(play_time) -width 8
	pack $f.li $f.ei -side left -expand yes

	# Create the map photo and canvas widget.
	set bd $info(tracker_border)
	set zoom [LWDAQ_get_lwdaq_config display_zoom]
   	set info(tracker_photo) [image create photo "_neurotracker_photo_"]
	set f [frame $w.graph -relief groove -border 4]
	pack $f -side top -fill x
	set info(tracker_plot) [canvas $f.track \
		-height [expr round($zoom*$info(tracker_height)+2*$bd)] \
		-width [expr round($zoom*$info(tracker_width)+2*$bd)]]
	pack $info(tracker_plot) -side top
	$info(tracker_plot) create image $bd $bd -anchor nw -image $info(tracker_photo)

	# Create the map image.
	set info(tracker_image) "_neurotracker_image_"
	lwdaq_image_destroy $info(tracker_image)
	lwdaq_image_create -width $info(tracker_width) \
		-height $info(tracker_height) \
		-name $info(tracker_image)

	# Draw empty graph with grid.
	Neurotracker_clear

	return $w
}

#
# Neurotracker_fresh_graphs prepares for tracking of available channels. When
# graphics are available, the routine also clears the overlay of the
# tracker plot and draws the grid.
#
proc Neurotracker_fresh_graphs {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	global LWDAQ_Info

	# Find the detector coil range.
	set x_min [lindex $config(tracker_coordinates) 0]
	set x_max $x_min
	set y_min [lindex $config(tracker_coordinates) 1]
	set y_max $y_min
	foreach {x y z} $config(tracker_coordinates) {
		if {$x >= 0} {
			if {$x > $x_max} {set x_max $x}
			if {$x < $x_min} {set x_min $x}
			if {$y > $y_max} {set y_max $y}
			if {$y < $y_min} {set y_min $y}
		}
	}
	set bd $info(tracker_range_border)
	set x_min [expr $x_min - $bd]
	set y_min [expr $y_min - $bd]
	set x_max [expr $x_max + $bd]
	set y_max [expr $y_max + $bd]
	set info(tracker_range) "$x_min $x_max $y_min $y_max"

	# Return now if the tracker window is unavailable.
	if {![winfo exists $info(tracker_window)]} {return ""}

	# Clear canvas widget.
	$info(tracker_plot) delete location
	$info(tracker_plot) delete power

	# Clear the overlay unless we are keeping a history.
	if {$config(tracker_persistence) == "None"} {
		lwdaq_graph "0 0" $info(tracker_image) -fill 1
	}

	# Mark the coil locations.
	foreach {x y z} $config(tracker_coordinates) {
		if {($x < 0) || ($y < 0)} {continue}
		lwdaq_graph "$x $y_min $x $y_max" $info(tracker_image) \
			-x_min $x_min -x_max $x_max -x_div 0 \
			-y_min $y_min -y_max $y_max -y_div 0 \
			-color 11
		lwdaq_graph "$x_min $y $x_max $y" $info(tracker_image) \
			-x_min $x_min -x_max $x_max -x_div 0 \
			-y_min $y_min -y_max $y_max -y_div 0 \
			-color 11
	}

	return ""
}

#
# Neurotracker_plot plots the locus of the current transmitter channel centroid
# in the tracker window.
#
proc Neurotracker_plot {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info(track_$info(channel_num)) track
	global LWDAQ_Info

	# Abort if running in no-gui mode or window does not exist.
	if {!$info(gui)} {return ""}
	if {![winfo exists $info(tracker_window)]} {return ""}

	# Obtain the plot color for the current channel.
	set color [Neuroplayer_color $info(channel_num)]

	# If we have no track for the current channel, we have nothing to plot.
	if {![info exists track]} {return ""}

	# Find the range of x and y values we must cover.
	scan $info(tracker_range) %f%f%f%f x_min x_max y_min y_max

	# Plot the path if requested.
	if {$config(tracker_persistence) == "Path"} {
		set xy ""
		foreach p $track {append xy "[lindex $p 3] [lindex $p 4] "}
		lwdaq_graph $xy $info(tracker_image) \
			-y_min $y_min -y_max $y_max -x_min $x_min -x_max $x_max -color $color
	}

	# Make marks if requested.
	if {$config(tracker_persistence) == "Mark"} {
		foreach p $track {
			set x [lindex $p 3]
			set y [lindex $p 4]
			set w $config(tracker_mark_cm)
			lwdaq_graph "[expr $x-$w] [expr $y-$w] [expr $x-$w] [expr $y+$w] \
				[expr $x+$w] [expr $y+$w] [expr $x+$w]\
				[expr $y-$w] [expr $x-$w] [expr $y-$w]" \
				$info(tracker_image) \
				-y_min $y_min -y_max $y_max \
				-x_min $x_min -x_max $x_max \
				-color $color
		}
	}

	# Determine border, color and zoom.
	set bd $info(tracker_border)
	set zoom [LWDAQ_get_lwdaq_config display_zoom]
	set tkc [lwdaq tkcolor $color]

	# Mark the coil powers.
	if {$config(tracker_show_coils)} {
		set num_detectors [expr [llength $config(tracker_coordinates)]/3]
		set tracker_powers [lrange [lindex $track end] 7 end]
		set min_p 255
		set max_p 0
		foreach p $tracker_powers {
			if {$p > $max_p} {set max_p $p}
			if {$p < $min_p} {set min_p $p}
		}
		for {set i 0} {$i < $num_detectors} {incr i} {
			set coil_x [lindex $config(tracker_coordinates) [expr 3*$i]]
			set coil_y [lindex $config(tracker_coordinates) [expr 3*$i+1]]
			if {($coil_x < 0) || ($coil_y < 0)} {continue}
			set coil_p [lindex $tracker_powers $i]
			set x [expr round( \
				1.0*$info(tracker_width)*($coil_x-$x_min)/($x_max-$x_min))]
			set y [expr round($info(tracker_height) \
				-1.0*$info(tracker_height)*($coil_y-$y_min)/($y_max-$y_min))]
			if {$min_p < $max_p} {
				set a [expr round(255.0*($coil_p-$min_p)/($max_p-$min_p))]
			} else {
				set a 0
			}
			if {$a>255} {set a 255}
			set a [format %02x $a]
			set pw [expr round($zoom*10)]
			set x [expr round($zoom*$x+$bd)]
			set y [expr round($zoom*$y+$bd)]
			$info(tracker_plot) create oval \
				[expr $x-$pw] [expr $y-$pw] \
				[expr $x+$pw] [expr $y+$pw] \
				-outline $tkc -fill "#$a$a$a" -tag power
		}
	}

	# Place a circle on the most recent position.
	if {[llength $track] >= 1} {
		set tracker_x [lindex $track end 3]
		set tracker_y [lindex $track end 4]
		set x [expr round( \
			1.0*$info(tracker_width)*($tracker_x-$x_min)/($x_max-$x_min))]
		set y [expr round($info(tracker_height) \
			-1.0*$info(tracker_height)*($tracker_y-$y_min)/($y_max-$y_min))]
		set pw [expr round($zoom*4)]
		set x [expr round($zoom*$x+$bd)]
		set y [expr round($zoom*$y+$bd)]
		$info(tracker_plot) create oval \
			[expr $x-$pw] [expr $y-$pw] \
			[expr $x+$pw] [expr $y+$pw] \
			-outline $tkc -fill $tkc -tag location
	}

	# Detect errors.
	if {[lwdaq_error_string] != ""} {Neuroplayer_print [lwdaq_error_string]}
	LWDAQ_support
	return ""
}

#
# Neurotracker_draw_graphs draws the traker graphs in the tracker window.
#
proc Neurotracker_draw_graphs {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	# Abort if running in no-gui mode.
	if {!$info(gui)} {return ""}
	if {![winfo exists $info(tracker_window)]} {return ""}

	# Draw the tracker picture.
	lwdaq_draw $info(tracker_image) $info(tracker_photo)

	# Return.
	return ""
}

#
# Neurotracker_clear clears the display and the history.
#
proc Neurotracker_clear {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	set names [array names info]
	foreach a $names {
		if {[regexp {^track_[0-9]+$} $a]} {
			unset info($a)
		}
	}
	set saved $config(tracker_persistence)
	set config(tracker_persistence) "None"
	Neurotracker_fresh_graphs
	set config(tracker_persistence) $saved
	Neurotracker_draw_graphs
	return ""
}

#
# Neuroplayer_clock_update updates the playback datetime, and if necessary
# updates the archive start datetime as well. In order to determine the starte
# dateeimt, the routine looks for a UNIX timestamp just before the NDF file
# extension, and uses this time stamp as the archive start time.
#
proc Neuroplayer_clock_update {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	set pfn [file tail $config(play_file)]
	if {$pfn != $info(clock_archive_name)} {
		set info(clock_archive_name) $pfn
		if {![regexp {([0-9]{10})\.ndf} $pfn match atime]} {
			set atime 0
		}
		set info(start_datetime) [Neuroplayer_clock_convert $atime]
	}
	set info(play_datetime) [Neuroplayer_clock_convert \
		[expr [Neuroplayer_clock_convert $info(start_datetime)] \
			+ round($config(play_time)) ] ]
	return ""
}

#
# Neuroplayer_clock opens the Clock Panel, or raises it to the top for viewing
# if it already exists.
#
proc Neuroplayer_clock {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	# Open the clock window.
	set w $info(clock_panel)
	if {[winfo exists $w]} {
		raise $w
		return ""
	}
	toplevel $w
	wm title $w "Clock Panel, Neuroplayer $info(version)"

	label $w.pl -text "Archive Play Time" -fg $info(label_color) -width 20
	label $w.plc -textvariable Neuroplayer_info(play_datetime)
	button $w.pli -text "Insert" -command {
		set Neuroplayer_config(jump_to_datetime) \
			$Neuroplayer_info(play_datetime)
	}
	label $w.al -text "Archive Start Time" -fg $info(label_color)
	label $w.alc -textvariable Neuroplayer_info(start_datetime)
	button $w.ali -text "Insert" -command {
		set Neuroplayer_config(jump_to_datetime) \
			$Neuroplayer_info(start_datetime)
	}
	button $w.jl -text "Jump to Time" -command [list LWDAQ_post \
		[list Neuroplayer_clock_jump]]
	entry $w.jlc -textvariable Neuroplayer_config(jump_to_datetime) -width 20
	button $w.jli -text "Now" -command {
		set Neuroplayer_config(jump_to_datetime) \
			[Neuroplayer_clock_convert [clock seconds]]
	}

	grid $w.pl $w.plc $w.pli -sticky news
	grid $w.al $w.alc $w.ali -sticky news
	grid $w.jl $w.jlc $w.jli -sticky news

	Neuroplayer_clock_update
	return ""
}

#
# Neuroexporter_open initializes the Neuroexporter. If we are running with
# graphics, we raise the Neuroexporter Panel if it exists, or create it if it
# does not exist. Once an export has started, we can close the export window, so
# this routine might be re-opening the panel while the Neuroexporter is running.
# If the Neuroexporter is not Idle, this routine will re-create the window but
# perform no other initialization. If the Neuroexporter is Idle, the routine
# will intialize the export start time to the start of the current playback
# interval.
#
proc Neuroexporter_open {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	global LWDAQ_Info

	# If we are running with graphics and the Neuroexporter panel exists
	# already, the user just wants it raised up, so raise it, but don't do
	# anything else.
	set w $info(export_panel)
	if {$info(gui) && [winfo exists $w]} {
		raise $w
		return ""
	}

	# We are either creating the panel now, or we are not running in graphics.
	# If the Neuroexporter is Idle, inititialize by setting the export start
	# time equal to the start time of the currently-displayed interval.
	if {$info(export_state) == "Idle"} {
		Neuroexporter_set_start Interval 0
	}

	# If we are not running in graphics, we are done.
	if {!$info(gui)} {
		return ""
	}

	# We are running with graphics and the Neuroexporter panel does not exist,
	# so create it.
	toplevel $w
	wm title $w "Neuroexporter for Neuroplayer $info(version)"

	# The controls frame.
	set f [frame $w.control]
	pack $f -side top -fill x
	label $f.notice -textvariable Neuroplayer_info(export_state) \
		-fg $info(notice_color) -width 10
	button $f.export -text "Start" -command {LWDAQ_post "Neuroexporter_export Start"}
	button $f.stop -text "Abort" -command "Neuroexporter_export Abort"
	pack $f.notice $f.export $f.stop -side left -expand yes
	label $f.lformat -text "File:" -anchor w -fg $info(label_color)
	pack $f.lformat -side left -expand yes
	foreach a "TXT BIN EDF NDF" {
		set b [string tolower $a]
		radiobutton $f.$b -variable Neuroplayer_config(export_format) \
			-text $a -value $a
		pack $f.$b -side left -expand yes
	}
	checkbutton $f.sf -variable Neuroplayer_config(export_combine) \
		-text "Combine"
	pack $f.sf -side left -expand yes
	button $f.dir -text "PickDir" -command {
		set ndir [LWDAQ_get_dir_name]
		if {($ndir != "") && ([file exists $ndir])} {
			set Neuroplayer_config(export_dir) $ndir
			LWDAQ_print $Neuroplayer_info(export_text) \
				"Set export directory to $Neuroplayer_config(export_dir)."
		}
	}
	pack $f.dir -side left -expand yes
	button $f.help -text "Help" -command "LWDAQ_url_open $info(export_help_url)"
	pack $f.help -side left -expand yes

	# The time and repetition limit frame.
	set f [frame $w.limits]
	pack $f -side top -fill x
	label $f.sl -text "Start:" -anchor w -fg $info(label_color)
	entry $f.slv -textvariable Neuroplayer_config(export_start_datetime) -width 20
	pack $f.sl $f.slv -side left -expand yes
	label $f.dl -text "Duration (s):" -anchor w -fg $info(label_color)
	entry $f.dlv -textvariable Neuroplayer_config(export_duration) -width 14
	pack $f.dl $f.dlv -side left -expand yes
	label $f.ql -text "Repetitions:" -anchor w -fg $info(label_color)
	entry $f.qlv -textvariable Neuroplayer_config(export_reps) -width 3
	pack $f.ql $f.qlv -side left -expand yes
	button $f.ssi -text "Interval Beginning" -command {
		Neuroexporter_set_start "Interval"
	}
	button $f.ssa -text "Archive Beginning" -command {
		Neuroexporter_set_start "Archive"
	}
	pack $f.ssi $f.ssa -side left -expand yes
	button $f.clock -text "Clock" -command "LWDAQ_post Neuroplayer_clock"
	pack $f.clock -side left -expand yes

	# The channel selection frame with autofill button.
	set f [frame $w.select]
	pack $f -side top -fill x
	label $f.lchannels -text "Select (ID:SPS):" -anchor w -fg $info(label_color)
	entry $f.echannels -textvariable Neuroplayer_config(channel_selector) -width 70
	button $f.auto -text "Autofill" -command {
		set Neuroplayer_config(channel_selector) "*"
		for {set id $Neuroplayer_info(min_id)} \
			{$id <= $Neuroplayer_info(max_id)} \
			{incr id} {set Neuroplayer_info(status_$id) "None"}
		LWDAQ_post [list Neuroplayer_play "Repeat"]
		LWDAQ_post Neuroplayer_autofill
	}
	pack $f.lchannels $f.echannels $f.auto -side left -expand yes

	# The export data selection frame.
	set f [frame $w.data]
	pack $f -side top -fill x
	label $f.ldata -text "Data to Export:" -anchor w -fg $info(label_color)
	pack $f.ldata -side left -expand yes
	checkbutton $f.se -variable Neuroplayer_config(export_signal) \
		-text "Signal"
	pack $f.se -side left -expand yes
	checkbutton $f.ae -variable Neuroplayer_config(export_activity) \
		-text "Activity"
	pack $f.ae -side left -expand yes
	checkbutton $f.ve -variable Neuroplayer_config(export_video) \
		-text "Video"
	pack $f.ve -side left -expand yes
	checkbutton $f.ce -variable Neuroplayer_config(export_centroid) \
		-text "Centroid"
	pack $f.ce -side left -expand yes
	checkbutton $f.pe -variable Neuroplayer_config(export_powers) \
		-text "Powers"
	pack $f.pe -side left -expand yes
	label $f.lsetup -text "Setup:" -anchor w -fg $info(label_color)
	pack $f.lsetup -side left -expand yes
	button $f.ts -text "Tracker" -command "LWDAQ_post Neurotracker_open"
	pack $f.ts -side left -expand yes
	button $f.edfs -text "EDF" -command "LWDAQ_post Neuroexporter_edf_setup"
	pack $f.edfs -side left -expand yes
	button $f.texts -text "TXT" -command "LWDAQ_post Neuroexporter_txt_setup"
	pack $f.texts -side left -expand yes

	# Create the text ouput frame.
	set info(export_text) [LWDAQ_text_widget $w 60 25 1 1]

	# All well, return empty string.
	return ""
}

#
# Neuroexporter_set_start sets the start time of the export to the beginning
# of the current interval or the beginning of the current archive, depending
# upon whether we pass the keyword "Interval", "Archive", or "Step".
#
proc Neuroexporter_set_start {where {report 1}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	# Decide where to write messages. If the Neuroexporter panel is not open, we
	# write messages to the Neuroplayer text window.
	if {[winfo exists $info(export_text)]} {
		set t $info(export_text)
	} else {
		set t $info(text)
	}

	# Determine the time with respect to the beginning of the archive at which
	# we want to begin our export. We round to the nearest second. The Interval
	# command has us begin at the start of the current interval. This time is
	# saved in play_time_copy, while the play_time value will point to the end
	# of the displayed interval when we have just played or stepped through an
	# interval. The Step command takes us to the end of the current interval
	# using the play interval length, which is stored in play_interval_copy. The
	# Archive command, or any other command, takes us back to the start of the
	# archive.
	switch $where {
		"Interval" {
			set st [expr round($info(play_time_copy))]
		}
		"Step" {
			set st [expr round($info(play_time_copy) + $info(play_interval_copy))]
		}
		default {
			set st "0"
		}
	}

	# Set the export start time in seconds absolute and as a datetime.
	Neuroplayer_clock_update
	set info(export_start_s) \
		[expr [Neuroplayer_clock_convert $info(start_datetime)] + $st]
	set config(export_start_datetime) \
		[Neuroplayer_clock_convert $info(export_start_s)]

	# Report the start datetime and the time in the archive.
	if {$report} {
		LWDAQ_print $t "Export start set to $info(export_start_s) s,\
			$config(export_start_datetime),\
			time $st s in [file tail $config(play_file)]."
	}

	# Return the export start time.
	return $config(export_start_datetime)
}

#
# Neuroplayer_autofill fills the channel select field with the channel number
# and nominal sample rate of each channel whose status is "Okay". If there are
# no such channels, we set the field to "*" and print a warning in the
# Neuroplayer text window and in the Neuroexporter Panel if it is open.
#
proc Neuroplayer_autofill {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	set autofill ""
	for {set id $info(min_id)} {$id <= $info(max_id)} {incr id} {
		if {$info(status_$id) == "Okay"} {
			append autofill "$id\:[set info(sps_$id)] "
		}
	}
	if {$autofill == ""} {
		set report "WARNING: No channels with status \"Okay\" to select,\
			play on and try again."
		if {[winfo exists $info(export_text)]} {LWDAQ_print $info(export_text) $report}
		Neuroplayer_print $report
		set config(channel_selector) "*"
	} else {
		set config(channel_selector) [string trim $autofill]
	}
	return "$config(channel_selector)"
}

#
# Neuroexporter_edf_read reads the header of an EDF file into the EDF array.
# We compose a channel selector string from the signals with integer names and
# their sample rates. If we omit the file name, we must be running with graphics
# so that we can select a file. We do not read any signal samples.
#
proc Neuroexporter_edf_read {{fn ""}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {$fn == ""} {
		if {!$info(gui)} {
			Neuroplayer_print "ERROR: Specify an EDF file name."
			return ""
		}
		set fn [LWDAQ_get_file_name]
		if {$fn == ""} {return ""}
	}
	package require EDF 1.2
	set signals [EDF_header_read $fn]
	set s [list]
	foreach {id fq} $signals {
		if {[string is integer $id]} {
			lappend s "$id\:$fq"
		}
	}
	set config(channel_selector) $s
	Neuroexporter_edf_setup
	return $fn
}

#
# Neuroexporter_edf_setup prepares the EDF header fields for the signals and
# activities we have selected for export. If we are running with graphics, we
# open the EDF Setup Panel so we can examine and edit these fields. When running
# without graphics, we can set the signal header fields ourselves by assigning
# values to elements of the global EDF array. We might, for example, set
# EDF(unit_7) to "mV". We should call this routine before making such
# assignments because the EDF package clears the EDF array when it is first
# loaded.
#
proc Neuroexporter_edf_setup {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	global EDF

	# Check the channel selector and make a list of the signals we will export.
	package require EDF 1.2
	set fields {Transducer 30 Unit 4 Min 6 Max 6 Lo 6 Hi 6 Filter 16}
	set signals [list]
	set bad_selector 0
	foreach code $config(channel_selector) {
		set code [split $code :]
		set id [lindex $code 0]
		if {![string is integer -strict $id]} {
			set message "ERROR: Bad channel number \"$code\" in EDF setup,\
				try Autofill."
			if {$info(gui) && [winfo exists $info(export_text)]} {
				LWDAQ_print $info(export_text) $message
			} else {
				Neuroplayer_print $message
			}
			set bad_selector 1
			break
		}
		set sps [lindex $code 1]
		if {![string is integer -strict $sps]} {
			Neuroplayer_print "ERROR: Bad sample rate \"$sps\" for channel $id\
				in EDF setup, try Autofill."
			set bad_selector 1
			break
		}

		# Supply defaults for any signal fields we have yet to specify.
		if {$config(export_signal)} {
			lappend signals $id $sps
			set EDF(name_$id) "$id"
			foreach {a len} $fields {
				set b [string tolower $a]
				if {![info exists EDF($b\_$id)]} {
					set EDF($b\_$id) [set info(export_edf_$b)]
				}
			}
		}

		# The Neurotracker settings determine the range and filter of each
		# activity signal. We can specify the transducer ourselves.
		if {$config(export_activity)} {
			set id_a "[set id]a"
			lappend signals $id_a $config(tracker_sample_rate)
			set EDF(name_$id_a) "$id_a"
			if {![info exists EDF(transducer_$id_a)] \
					|| ($EDF(transducer_$id_a) == "")} {
				set EDF(transducer_$id_a) "Tracker"
			}
			set EDF(unit_$id_a) "mm/s"
			set EDF(min_$id_a) "0"
			set EDF(max_$id_a) $config(export_activity_max)
			set EDF(lo_$id_a) $EDF(lo)
			set EDF(hi_$id_a) $EDF(hi)
			if {$config(tracker_filter_divisor) == 1} {
				set EDF(filter_$id_a) "None"
			} else {
				set EDF(filter_$id_a) "0.0-[format %.3f \
					[expr 1.0 * $config(tracker_sample_rate) \
					/ $config(tracker_filter_divisor)]] Hz"
			}
		}
	}

	# Without graphics we are done.
	if {!$info(gui)} {return ""}

	# Open the EDF setup panel.
	set w $info(edf_panel)
	if {[winfo exists $w]} {destroy $w}
	toplevel $w
	scan [wm maxsize .] %d%d x y
	wm maxsize $w [expr $x*2] [expr $y*2]
	wm title $w "European Data Format Setup, Neuroplayer $info(version)"

	set f [frame $w.controls]
	pack $f -side top -fill x

	label $f.lchannels -text "Select (ID:SPS):" -anchor w -fg $info(label_color)
	entry $f.echannels -textvariable Neuroplayer_config(channel_selector) -width 80
	button $f.auto -text "Autofill" -command {
		set Neuroplayer_config(channel_selector) "*"
		for {set id $Neuroplayer_info(min_id)} \
			{$id <= $Neuroplayer_info(max_id)} \
			{incr id} {set Neuroplayer_info(status_$id) "None"}
		LWDAQ_post [list Neuroplayer_play "Repeat"]
		LWDAQ_post Neuroplayer_autofill
	}
	pack $f.lchannels $f.echannels $f.auto -side left -expand yes

	button $f.read -text "Read" -command "LWDAQ_post Neuroexporter_edf_read"
	pack $f.read -side left -expand yes

	button $f.refresh -text "Refresh" -command Neuroexporter_edf_setup
	pack $f.refresh -side left -expand yes

	set f [frame $w.header]
	pack $f -side top -fill x

	foreach a {Patient Recording} {
		set b [string tolower $a]
		label $f.l$b -text "$a\:" -fg $info(label_color)
		entry $f.e$b -textvariable EDF($b) -width 50
		pack $f.l$b $f.e$b -side left -expand yes
	}

	# Display the header fields for each signal. For activity signals, only
	# the transducer field is editable.
	foreach {id sps} $signals {
		set f [frame $w.details_$id]
		pack $f -side top -fill x
		label $f.lid -text "Name:" -fg $info(label_color)
		label $f.vid -text "$id"
		label $f.lsps -text "SPS:" -fg $info(label_color)
		label $f.vsps -text "$sps"
		pack $f.lid $f.vid $f.lsps $f.vsps -side left -expand yes
		foreach {a len} $fields {
			set b [string tolower $a]
			label $f.l$b -text "$a\:" -fg $info(label_color)
			if {[string is integer -strict $id] || ($a == "Transducer")} {
				entry $f.e$b -textvariable EDF($b\_$id) -width $len
			} else {
				label $f.e$b -textvariable EDF($b\_$id) -width $len
			}
			pack $f.l$b $f.e$b -side left -expand yes
		}
	}
	if {$bad_selector} {raise $info(export_panel)}
	return ""
}

#
# Neuroexporter_txt_setup opens the TXT Setup Panel so we can edit the header
# of our TXT export files. Without graphics, this routine does nothing. We can
# set Neuroplayer_config(export_txt_header) ourselves.
#
proc Neuroexporter_txt_setup {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {!$info(gui)} {return ""}

	# Raise the setup panel if it already exists.
	set w $info(text_panel)
	if {[winfo exists $w]} {
		raise $w
		return ""
	}

	# Create the text setup panel.
	toplevel $w
	wm title $w "TXT Setup Panel, Neuroplayer $info(version)"
	LWDAQ_text_widget $w 40 10
	LWDAQ_enable_text_undo $w.text
	LWDAQ_bind_command_key $w s [list Neuroexporter_txt_save $w]

	# Create the Save button.
	frame $w.f
	pack $w.f -side top
	button $w.f.save -text "Save" -command [list Neuroexporter_txt_save $w]
	pack $w.f.save -side left

	# Print the existing TXT header to the text window.
	if {$config(export_txt_header) != ""} {
		LWDAQ_print $w.text $config(export_txt_header)
	}

	# Return successful.
	return ""
}


#
# Neuroexporter_txt_save takes the header from the TXT Setup Panel or, without
# graphics, from Neuroplayer_config(export_txt_header). We remove leading and
# trailing white space and store the result in the same configuration variable.
# If the header is not empty, the Neuroexporter writes it followed by a newline
# at the start of each TXT export file.
#
proc Neuroexporter_txt_save {{w ""}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {$info(gui)} {
		if {$w == ""} {set w $info(text_panel)}
		set header [$w.text get 1.0 end]
	} else {
		set header $config(export_txt_header)
	}
	set config(export_txt_header) [string trim $header]
	return ""
}

#
# Neuroexporter_ndf_create makes a new export NDF file. It reads the comments from
# the current play file and includes them in the new file's metadata. It adds a
# record of the export to the metadata.
#
proc Neuroexporter_ndf_create {sfn} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	global LWDAQ_Info

	LWDAQ_ndf_create $sfn $config(ndf_metadata_size)
	set metadata [LWDAQ_ndf_string_read $config(play_file)]
	set comments [LWDAQ_xml_get_list $metadata "c"]
	set metadata ""
	foreach c $comments {append metadata "<c>$c</c>\n"}
	append metadata "<c>Exported: [clock format [clock seconds]\
		-format $info(datetime_format)].\
		\nExporter: Neuroplayer $info(version),\
		LWDAQ_$LWDAQ_Info(program_patchlevel).\
		\nPlatform: $LWDAQ_Info(os).</c>\n"
	append metadata "<payload>0</payload>\n"
	append metadata "<glitch>$config(glitch_threshold)</glitch>\n"
	if {$config(enable_processing)} {
		append metadata "<processor>[file tail \
			$config(processor_file)]</processor>"
	} else {
		append metadata "<processor>NONE</processor>"
	}
	LWDAQ_ndf_string_write $sfn $metadata

	return $sfn
}

#
# Neuroexporter_ndf_ids returns the channel identifiers in the order in which
# we will combine the signals for NDF export. We reserve channel zero for clock
# messages and allow only one signal per channel.
#
proc Neuroexporter_ndf_ids {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	set ids [list]
	foreach channel $config(channel_selector) {
		set id [lindex [split $channel :] 0]
		if {$id == "*"} {
			error "Use Autofill or enter the channel select string by hand."
		}
		if {![string is integer -strict $id] \
				|| ($id < $info(min_id)) || ($id > $info(max_id))} {
			error "Invalid NDF signal channel \"$id\"."
		}
		if {[lsearch -exact -integer $ids $id] >= 0} {
			error "Duplicate NDF signal channel $id."
		}
		lappend ids $id
	}
	if {![llength $ids]} {error "No channels selected for NDF export."}
	return $ids
}

#
# Neuroexporter_ndf_combine combines the signals in the export buffer into a
# single block of NDF data. We interleave the signal samples with one another
# and with clock messages, assigning timestamps according to the number of
# samples in each signal and the duration of the playback interval. A processor
# can change the sample rate to any of the rates in default_sps. We reject
# empty signals and signals with unsupported sample rates. We return the binary
# data block, ready for appending to the export archive.
#
proc Neuroexporter_ndf_combine {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	# A debug flag.
	set debug 0

	# Set up some variables, including interval length in clock ticks.
	set interval_length [expr round($info(play_interval_copy) \
		* $info(tick_frequency))]
	set step $info(ticks_per_clock)
	set ids [Neuroexporter_ndf_ids]
	set num_channels [llength $info(export_buffer)]
	if {$num_channels != [llength $ids]} {
		error "Number of buffered signals does not match channel selection."
	}

	# Check the sample rate before we divide to obtain the period. Integer
	# division can give us the same period for two different sample rates.
	for {set i 0} {$i < $num_channels} {incr i} {
		set id [lindex $ids $i]
		set length [llength [lindex $info(export_buffer) $i]]
		if {$length == 0} {error "Empty signal on channel $id."}
		set sps [expr 1.0 * $length / $info(play_interval_copy)]
		if {([lsearch -exact -real $config(default_sps) $sps] < 0) \
				|| ($interval_length % $length != 0)} {
			error "Invalid sample rate $sps SPS on channel $id."
		}
		set period_$i [expr {$interval_length / $length}]
		if {[set period_$i] < $step} {set step [set period_$i]}
		set index_$i 0
		set id_$i $id
	}

	if {$debug} {
		LWDAQ_print -nonewline $info(export_text) \
			"$info(export_timestamp) " $info(debug_color)
	}

	set ts $info(export_timestamp)
	set end_ts [expr {$ts + $interval_length}]

	set data ""
	while {$ts < $end_ts} {
		if {$ts % $info(ticks_per_clock) == "0"} {
			append data [binary format cSc "0" \
				[expr ($ts % 0x01000000) / 0x100] [expr 0xF0] ]
		}
		for {set i 0} {$i < $num_channels} {incr i} {
			if {$ts % [set period_$i] == "0"} {
				append data [binary format cSc [set id_$i] \
					[lindex $info(export_buffer) $i [set index_$i]] \
					[expr ($ts % 0x100)]]
				incr index_$i
			}
		}
		set ts [expr $ts + $step]
	}

	set info(export_timestamp) [expr {$end_ts % 0x01000000}]

	if {$debug} {
		for {set i 0} {$i < 10} {incr i} {
			binary scan [string range $data [expr $i*4] [expr $i*4+3]] cuSucu id value ts
			LWDAQ_print -nonewline $info(export_text) "$id-$value-$ts "
		}
		LWDAQ_print $info(export_text)
	}

	return $data
}

#
# Neuroexporter_export manages the exporting of recorded signals to files,
# tracker signals to files, and the creation of simultaneous video to
# concatinated video files that match the export intervals. It takes one of the
# commands "Start", "Abort", "Play", "Video", and "Repeat". The default is
# "Start".
#
proc Neuroexporter_export {{cmd "Start"}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	# Decide where to write messages. If the Neuroexporter panel is not open, we
	# write messages to the Neuroplayer text window.
	if {[winfo exists $info(export_text)]} {
		set t $info(export_text)
	} else {
		set t $info(text)
	}

	# Establish file extension, which is the file format in lower case, and load
	# any packages particular to the export format.
	set ext [string tolower $config(export_format)]
	if {$config(export_format) == "EDF"} {package require EDF 1.2}

	# Set a flag to indicate that NDF export is requested. We might be exporting
	# only video.
	if {$config(export_signal) || $config(export_centroid) \
		|| $config(export_activity) || $config(export_powers)} {
		set play_ndf 1
	} else {
		set play_ndf 0
	}

	# If the command is abort, abort all export processes.
	if {$cmd == "Abort"} {
		if {$info(export_state) != "Idle"} {
			LWDAQ_print $t "Aborting export at\
				play time $config(play_time) s in archive\
				[file tail $config(play_file)].\n" $info(title_color)
		}
		Neuroplayer_command "Stop"
		LWDAQ_process_stop $info(export_concat_pid)
		set info(export_state) "Idle"
		return ""
	}

	# On "Start", begin the export process. We will check the input parameters
	# and set up the export boundaries. If we are exporting from NDF, we create
	# the output file, ready for us to write to when the exporter is called by
	# the player. If we are exporting video, we make a list of video files that
	# we are going to concatinate, and we pad or trim these files in preparation
	# for a continuous concatination synchronous with the file timestamps. Once
	# all this preparation is complete, we start playback of the archive and set
	# the exporter state to "Play".
	if {$cmd == "Start"} {

		# Refuse to start a second export while the first is in progress.
		if {$info(export_state) != "Idle"} {
			LWDAQ_print $t "ERROR: Neuroexporter is not idle,\
				press Abort before starting again."
			return ""
		}

		# Check options.
		if {($config(export_centroid) || $config(export_powers)) \
			&& (($config(export_format) == "EDF") || ($config(export_format) == "NDF"))} {
			LWDAQ_print $t "ERROR: Cannot store centroid or powers\
				in $config(export_format) format."
			return ""
		}
		if {!$config(export_combine) && ($config(export_format) == "NDF")} {
			LWDAQ_print $t "ERROR: You must combine all selected channels for\
				$config(export_format) format."
			return ""
		}
		if {[catch {expr $config(export_duration)}]} {
			LWDAQ_print $t "ERROR: Invalid duration expression\
				\"$config(export_duration)\"."
			return ""
		}
		set duration_s [expr round($config(export_duration))]
		if {$duration_s % round($config(play_interval)) != 0} {
			LWDAQ_print $t "ERROR: Export duration must be an exact\
				multiple of playback interval."
			return ""
		}

		# Check that we have an export directory.
		if {![file exists $config(export_dir)]} {
			LWDAQ_print $t "ERROR: Export directory\
				\"$config(export_dir)\" does not exist."
			return ""
		}

		# Check the export start datetime string.
		if {[string is integer -strict $config(export_start_datetime)]} {
			set start_s $config(export_start_datetime)
		} else {
			set start_s [Neuroplayer_clock_convert $config(export_start_datetime)]
		}
		if {$start_s == 0} {
			LWDAQ_print $t "ERROR: Invalid time \"$config(export_start_datetime),\
				should be $info(datetime_error)."
			return ""
		}

		# Check the NDF channel identifiers before we delete any existing
		# export files.
		if {($config(export_format) == "NDF") && $config(export_signal)} {
			if {[catch {Neuroexporter_ndf_ids} message]} {
				LWDAQ_print $t "ERROR: $message"
				return ""
			}
		}

		# Clean up after possible prior aborted exports.
		LWDAQ_process_stop $info(export_concat_pid)
		set info(export_concat_pid) "0"
		set info(export_vfl) [list]
		set info(export_backup) "0"

		# Reset the NDF export timestamp.
		set info(export_timestamp) "0"

		# Start the exporter. The export end time is the Unix start time plus
		# the requested duration in seconds. We pad or trim video segments to
		# match their timestamps. When exporting telemetry data, we include each
		# playback interval that begins before the export end time. We stop when
		# the end of an interval reaches or passes the export end time. A gap
		# between archives can leave us with less recording time than requested,
		# in which case we issue a warning.
		set info(export_state) "Start"
		set info(export_run_start) [clock seconds]
		set info(export_size_s) "0"
		set info(export_start_s) $start_s
		set info(export_end_s) [expr $info(export_start_s) + $duration_s]
		set info(export_actual_end_s) $info(export_start_s)
		set start_archive_time [format %.1f [expr \
			$info(export_start_s) \
			- [Neuroplayer_clock_convert $info(start_datetime)]]]
		LWDAQ_print $t "\nStarting export of $duration_s s\
			from $info(export_start_s) s,\
			$config(export_start_datetime)." $info(title_color)
		LWDAQ_print $t "Export directory \"$config(export_dir)\"."

		# If we are playing an NDF, not just exporting video, we set up the playback
		# and export.
		if {$play_ndf} {

			# Report on start time in archive.
			LWDAQ_print $t "Begin at time $start_archive_time s\
				in archive [file tail $config(play_file)],\
				stop at $info(export_end_s) s."

			# Check the entire channel select string before we delete any
			# existing export files.
			set config(channel_selector) [string trim $config(channel_selector)]
			set signals [list]
			foreach channel $config(channel_selector) {
				if {$channel == "*"} {
					LWDAQ_print $t \
						"ERROR: Cannot use wildcard channel select, aborting export.\
							Use Autofill or enter select string by hand."
					LWDAQ_post "Neuroexporter_export Abort"
					return ""
				}
				set id [lindex [split $channel :] 0]
				if {![string is integer -strict $id] \
						|| ($id < $info(clock_id)) \
						|| ($id > $info(max_id))} {
					LWDAQ_print $t \
						"ERROR: Invalid channel id \"$id\", aborting export."
					LWDAQ_post "Neuroexporter_export Abort"
					return ""
				}
				set sps [lindex [split $channel :] 1]
				if {$sps == ""} {
					LWDAQ_print $t \
						"ERROR: No sample rate specified for channel $id,\
							aborting export."
					LWDAQ_post "Neuroexporter_export Abort"
					return ""
				}
				if {[lsearch -exact $config(default_sps) $sps] < 0} {
					LWDAQ_print $t \
						"ERROR: Invalid sample rate \"$sps\", aborting export."
					LWDAQ_post "Neuroexporter_export Abort"
					return ""
				}
				lappend signals $id $sps
			}

			# Prepare the export files for each selected channel.
			foreach {id sps} $signals {
				if {$config(export_signal)} {
					if {$config(export_combine)} {
						set sfn [file join $config(export_dir) \
							"E$info(export_start_s).$ext"]
					} else {
						set sfn [file join $config(export_dir) \
							"E$info(export_start_s)\_$id\.$ext"]
					}
					if {[file exists $sfn]} {
						LWDAQ_print $t \
							"WARNING: Deleting existing [file tail $sfn]."
						file delete $sfn
					}
					LWDAQ_print $t "Exporting signal of channel\
						$id at $sps SPS to [file tail $sfn]."
					if {!$config(export_combine) && ($config(export_format) == "EDF")} {
						LWDAQ_print $t "Creating EDF file [file tail $sfn]."
						EDF_create $sfn $config(play_interval) \
							"$id $sps" $info(export_start_s)
					}
					if {!$config(export_combine) \
						&& ($config(export_format) == "TXT") \
						&& ($config(export_txt_header) != "")} {
						LWDAQ_print $t "Creating TXT file [file tail $sfn]."
						LWDAQ_print $sfn $config(export_txt_header)
					}
				}

				if {$config(export_centroid) || $config(export_powers)} {
					if {$config(export_combine)} {
						set tfn [file join $config(export_dir) \
							"T$info(export_start_s).$ext"]
					} else {
						set tfn [file join $config(export_dir) \
							"T$info(export_start_s)\_$id\.$ext"]
					}
					LWDAQ_print $t "Exporting tracker data of channel\
						$id at $config(tracker_sample_rate) SPS to $tfn."
					if {[file exists $tfn]} {
						LWDAQ_print $t \
							"WARNING: Deleting existing [file tail $tfn]."
						file delete $tfn
					}
					if {!$config(export_combine) \
						&& ($config(export_format) == "TXT") \
						&& ($config(export_txt_header) != "")} {
						LWDAQ_print $t "Creating TXT file [file tail $tfn]."
						LWDAQ_print $tfn $config(export_txt_header)
					}
				}

				if {$config(export_activity)} {
					if {$config(export_combine)} {
						set afn [file join $config(export_dir) \
							"A$info(export_start_s).$ext"]
					} else {
						set afn [file join $config(export_dir) \
							"A$info(export_start_s)\_$id\.$ext"]
					}
					LWDAQ_print $t "Exporting activity of channel\
						$id at $config(tracker_sample_rate) SPS to $afn."
					if {[file exists $afn]} {
						LWDAQ_print $t \
							"WARNING: Deleting existing [file tail $afn]."
						file delete $afn
					}
					if {!$config(export_combine) && ($config(export_format) == "EDF")} {
						LWDAQ_print $t "Creating EDF file [file tail $afn]."
						EDF_create $afn $config(play_interval) \
							"[set id]a $config(tracker_sample_rate)" $info(export_start_s)
					}
					if {!$config(export_combine) \
						&& ($config(export_format) == "TXT") \
						&& ($config(export_txt_header) != "")} {
						LWDAQ_print $t "Creating TXT file [file tail $afn]."
						LWDAQ_print $afn $config(export_txt_header)
					}
				}
			}

			# If we are combining channels in EDF format, create the headers
			# for the signal and activity files now.
			if {$config(export_combine) && ($config(export_format) == "EDF")} {
				if {$config(export_signal)} {
					LWDAQ_print $t "Creating EDF file [file tail $sfn]."
					EDF_create $sfn $config(play_interval) $signals $info(export_start_s)
				}
				if {$config(export_activity)} {
					LWDAQ_print $t "Creating EDF file [file tail $afn]."
					set headings ""
					foreach {id sps} $signals {
						append headings "[set id]a $config(tracker_sample_rate) "
					}
					EDF_create $afn $config(play_interval) $headings $info(export_start_s)
				}
			}

			# If we are combining channels in TXT format, write the optional
			# header to each of the export files now.
			if {$config(export_combine) \
					&& ($config(export_format) == "TXT") \
					&& ($config(export_txt_header) != "")} {
				if {$config(export_signal)} {
					LWDAQ_print $t "Creating TXT file [file tail $sfn]."
					LWDAQ_print $sfn $config(export_txt_header)
				}
				if {$config(export_activity)} {
					LWDAQ_print $t "Creating TXT file [file tail $afn]."
					LWDAQ_print $afn $config(export_txt_header)
				}
				if {$config(export_centroid) || $config(export_powers)} {
					LWDAQ_print $t "Creating TXT file [file tail $tfn]."
					LWDAQ_print $tfn $config(export_txt_header)
				}
			}

			# If we are exporting to one NDF file, create the header now.
			if {$config(export_combine) && ($config(export_format) == "NDF")} {
				if {$config(export_signal)} {
					LWDAQ_print $t "Creating NDF file [file tail $sfn]."
					Neuroexporter_ndf_create $sfn
				}
			}

			# Enable position calculation if required, and close the tracker window
			# if its open.
			if {$config(export_activity) \
					|| $config(export_centroid) \
					|| $config(export_powers)} {
				set config(alt_calculate) "1"
				if {[winfo exists $info(tracker_window)]} {
					LWDAQ_print $t "WARNING: Closing the Neurotracker\
						panel to accelerate export."
					destroy $info(tracker_window)
				}
			}
		}

		# Prepare a list of video segments for concatination. In most cases, we
		# will be adding the name of an existing video file to the list. But at
		# the start and end of our export, we will need partial segments. These
		# we create in our video export scratch directory, and we add their
		# names to the start and end of the list. We pad segments that are too
		# short and trim segments that are too long. The padded and trimmed
		# segments are copies of the originals that we create in the scratch
		# directory. We add their names to the list. Once we have the complete
		# list of videos that are to be concatinated for this export, we are
		# done with the Start command.
		if {$config(export_video)} {

			# First check that we have ffmpeg available.
			if {![file exists $info(ffmpeg)]} {
				if {$t != $info(text)} {
					LWDAQ_print $t "ERROR: Cannot find ffmpeg utility,\
						see Neuroplayer window for suggestion."
				}
				Neuroplayer_video_suggest
				LWDAQ_post "Neuroexporter_export Abort"
				return ""
			}

			# Make sure the exporter scratch directory exists and clear up
			# existing log files and video segments.
			file mkdir $info(video_export_scratch)
			cd $info(video_export_scratch)
			file delete -- {*}[glob -nocomplain *.mp4]
			file delete -- {*}[glob -nocomplain *.txt]
			set bdur $info(video_blank_s)

			# Search the video directory for files that we can use to construct
			# the export video.
			LWDAQ_print $t "Looking for video files in $config(video_dir)."
			set vt $info(export_start_s)
			set tclen 0
			set tframes 0
			while {$vt < $info(export_end_s)} {

				# Break out of the loop if the state is forced to Idle by an
				# abort command.
				if {$info(export_state) == "Idle"} {
					return ""
				}

				# Try to find a file containing time vt.
				set result [Neuroplayer_video_seek $vt]
				scan $result %s%f%f%f%d%d%f vfn tseek vlen clen width height framerate

				# If we cannot find a file containing our video time, abort export.
				if {$vfn == "none"} {
					if {$vt == $info(export_start_s)} {
						LWDAQ_print $t "ERROR: Video recording does not include\
							export start time, aborting export."
					} else {
						LWDAQ_print $t "ERROR: Video recording does not include\
							export end time, aborting export."
					}
					LWDAQ_post "Neuroexporter_export Abort"
					return ""
				}

				# If the file does not contain at least one second of our export
				# interval, abort export.
				if {$clen - $tseek < 1} {
					LWDAQ_print $t "ERROR: Video recording does not include\
						export end time, aborting export."
					LWDAQ_post "Neuroexporter_export Abort"
					return ""
				}

				# Determine how much of the correct length of this file we need for
				# the export.
				if {$info(export_end_s) - $vt > $clen - $tseek} {
					set cdur [expr round($clen - $tseek)]
				} else {
					set cdur [expr round($info(export_end_s) - $vt)]
				}
				if {$cdur <= 0} {
					LWDAQ_print $t "ERROR: Video recording does not include\
						export end time, aborting export."
					LWDAQ_post "Neuroexporter_export Abort"
					return ""
				}
				set tclen [expr $tclen + $cdur]

				set vframes [expr round($vlen * $framerate)]
				set cframes [expr round($clen * $framerate)]

				# If the actual video content of the file is shorter than the
				# correct length of the file, we pad the video to the correct
				# length and save the padded file in our scratch directory.
				if {$vframes < $cframes} {

					# There is a limit to how much padding we are prepared to do.
					set missing [format %.2f [expr $clen - $vlen]]
					set pad_frames [expr round($missing*$framerate)]
					if {$missing > $config(video_pad_max)} {
						LWDAQ_print $t "ERROR: Missing $missing s from video record,\
							exceeds video_pad_max=$config(video_pad_max),\
							aborting export."
						LWDAQ_post "Neuroexporter_export Abort"
						return ""
					}

					LWDAQ_print $t "[file tail $vfn]: Missing frames,\
						adding $pad_frames blank frames to make $cframes."
					LWDAQ_update

					# When we extract our replacement video with ffmpeg, we find
					# by observation that we see ffmpeg_extra_frames in the
					# output. So we reduce the duration we pass to ffmpeg by the
					# time length of this number of frames.
					set dur [format %.3f [expr $clen \
						- 1.0*$info(ffmpeg_extra_frames)/$framerate]]

					# Check to see if the blank file exists. If not, create the blank
					# file and store it in the scratch area.
					if {![file exists Blank.mp4]} {
						LWDAQ_print $t "[file tail $vfn]: Generating blank video\
							$width\x$height, $framerate fps, duration = $bdur s."
						LWDAQ_update
						exec $info(ffmpeg) -loglevel error -f lavfi \
							-i color=size=$width\x$height\:rate=$framerate\:color=black \
							-c:v libx264 -t $bdur Blank.mp4 \
							>> $info(video_export_log)
					}

					# Concatinate the short segment and as many blank segments as we
					# need to make a video longer than needed.
					set clf [open pad_list.txt w]
					puts $clf "file [regsub -all {\\} [file nativename $vfn] {\\\\}]"
					while {$missing > 0} {
						puts $clf "file Blank.mp4"
						set missing [expr $missing - $bdur]
					}
					close $clf
					catch {file delete Padded.mp4}
					exec $info(ffmpeg) \
						-nostdin -f concat -safe 0 -loglevel error \
						-i pad_list.txt -c copy \
						Padded.mp4 >> $info(video_export_log)

					# Extract the correct length from the padded video into a
					# new segment in the scratch area. Use this file instead of
					# the original.
					catch {file delete [file tail $vfn]}
					exec $info(ffmpeg) -nostdin -loglevel error \
						-t $dur -i Padded.mp4 -c:v copy \
						[file tail $vfn] >> $info(video_export_log)
					set vfn [file tail $vfn]
					file delete Padded.mp4

					# Report on the segment we added to the concatination list.
					set vfi [Neuroplayer_video_info $vfn]
					scan $vfi %d%d%f%f width height framerate vlen
					LWDAQ_print $t "[file tail $vfn]: After padding,\
						ffmpeg reports length [format %.2f $vlen] s\
						at $framerate fps."
				}

				# If the actual video content of the file is longer than the
				# correct length of the file, we extract the correct length from
				# the start of the file, write the extracted segment to our
				# scratch directory, and add its name to our concatination list
				# in place of the original segment.
				if {$vframes > $cframes} {
					set extra [format %.2f [expr $vlen - $clen]]
					set extra_frames [expr round($extra*$framerate)]
					LWDAQ_print $t "[file tail $vfn]: Extra frames,\
						deleting $extra_frames frames to make $cframes\."
					LWDAQ_update

					# Calculate duration that corrects for ffmpeg adding two frames
					# to extracted video.
					set dur [format %.3f [expr $clen-2.0/$framerate]]

					# Copy the correct length into a new segment in the scratch
					# area. We will use this file instead of the original.
					catch {file delete Trimmed.mp4}
					exec $info(ffmpeg) -nostdin -loglevel error \
						-t $dur -i [file nativename $vfn] -c:v copy \
						Trimmed.mp4 >> $info(video_export_log)
					catch {file delete [file tail $vfn]}
					file rename Trimmed.mp4 [file tail $vfn]
					set vfn [file tail $vfn]

					# Report on the segment we added to the concatination list.
					set vfi [Neuroplayer_video_info $vfn]
					scan $vfi %d%d%f%f width height framerate vlen
					LWDAQ_print $t "[file tail $vfn]: After trimming,\
						ffmpeg reports length [format %.2f $vlen] s\
						at $framerate fps."
				}

				# Calculate how many frames we are extracting.
				set dframes [expr round($cdur * $framerate)]
				set tframes [expr $dframes + $tframes]

				# If we need only a portion of the file, we extract a boundary
				# segment into the scratch directory. The segment can contain
				# the beginning of our export, the end, or both. We use the
				# seek time returned by Neuroplayer_video_seek and the duration
				# we calculated above.
				if {$cdur < $clen} {

					# Report on extractions.
					LWDAQ_print $t "[file tail $vfn]: Extracting\
						$tseek s to [expr $tseek + $cdur] s,\
						should be $cdur s,\
						tclen = $tclen s."
					LWDAQ_update

					# Extract the boundary segment.
					set nvfn Boundary_V$vt\.mp4
					catch {file delete $nvfn}
					exec $info(ffmpeg) -nostdin -loglevel error \
						-ss $tseek -t $cdur \
						-i [file nativename $vfn] \
						-c:v copy $nvfn >> $info(video_export_log)

					# We rename Boundary_V$vt.mp4 to V$vt.mp4 in the scratch
					# directory. If we have padded or trimmed the video,
					# V$vt.mp4 may be the file from which we have just extracted
					# our boundary segment. We can now delete this file before
					# renaming the boundary segment.
					set vfn V$vt\.mp4
					catch {file delete $vfn}
					file rename $nvfn $vfn

					# Report on the segment we are going to add to the
					# concatination list.
					set vfi [Neuroplayer_video_info $vfn]
					scan $vfi %d%d%f%f width height framerate vlen
					LWDAQ_print $t "[file tail $vfn]: After extraction,\
						ffmpeg reports length [format %.2f $vlen] s\
						at $framerate fps."
					LWDAQ_update

					# Add the extracted segment to concatination list.
					lappend info(export_vfl) $vfn
				} else {
					# Report on the segment we are going to add to the
					# concatination list.
					LWDAQ_print $t "[file tail $vfn]: Using\
						0 s to [expr round($clen)] s,\
						tclen = $tclen s."
					LWDAQ_update

					# Add to the segment to the concatination list.
					lappend info(export_vfl) $vfn
				}

				# Increment the video time by the duration of previous segment.
				set vt [expr $vt + $cdur]
				LWDAQ_update
			}
		}

		# Preparation for export is complete. If we are exporting from NDF, disable
		# video playback and start at playing with the interval that begins at the
		# export start time. If we are not exporting from NDF, we set our state to
		# Wait and we execute the Video command, which starts video concatination
		# and waits for video concatination to complete.
		if {$play_ndf} {
			LWDAQ_print $t "Starting export of $duration_s s from NDF archives."
			if {$config(video_enable)} {
				LWDAQ_print $t "WARNING: Disabling video playback to accelerate export."
				set config(video_enable) 0
			}

			set info(export_state) "Play"
			set config(play_time) $start_archive_time
			Neuroplayer_command "Play"
		} else {
			set info(export_state) "Wait"
			LWDAQ_post "Neuroexporter_export Video"
		}

		return ""
	}

	# The player executes the exporter Play command after processing each
	# selected channel. For TXT, BIN, and EDF export, we write one channel at a
	# time to disk. For NDF export, we save each signal in the export buffer.
	# When we have the last channel of the interval, we interleave the samples
	# of all channels with clock messages and write the entire interval to disk.
	if {$cmd == "Play"} {

		# Check the current state of the exporter is "Play", or else we will ignore
		# this request and return.
		if {$info(export_state) != "Play"} {return ""}

		# Check that the export directory exists.
		if {![file exists $config(export_dir)]} {
			LWDAQ_print $t "ERROR: Directory \"$config(export_dir)\" does not exist."
			LWDAQ_post "Neuroexporter_export Abort"
			return ""
		}

		# Determine the absolute times of the interval start and end.
		set interval_start_s [Neuroplayer_clock_convert $info(play_datetime)]
		set interval_end_s [expr $interval_start_s + round($info(play_interval_copy))]

		# Check to see if the start of this interval occurs before our export
		# end time. If not, we will not export the interval. Somehow, we have
		# jumped past the export end time, which is consistent with jumping from
		# one file to the next, in which the first file did not provide a full
		# interval, and the next file's time stamp is after the export end time.
		if {$interval_start_s < $info(export_end_s)} {

			# We write the signal to disk, or save it in the export buffer for
			# NDF export. If we have enabled export_loss_replace and reception
			# falls below min_reception, we replace every sample of this channel
			# in the current interval with export_null_value. We express loss as
			# a percentage and min_reception as a fraction.
			if {$config(export_signal)} {
				if {$config(export_combine)} {
					set sfn [file join $config(export_dir) \
						"E$info(export_start_s).$ext"]
				} else {
					set sfn [file join $config(export_dir) \
						"E$info(export_start_s)\_$info(channel_num)\.$ext"]
				}
				set first_channel \
					[string match "$info(channel_num):*" \
						[lindex $config(channel_selector) 0]]
				set last_channel \
					[string match "$info(channel_num):*" \
						[lindex $config(channel_selector) end]]

				if {$config(export_loss_replace)} {
					if {$info(loss) > 100.0-100*$config(min_reception)} {
						set replace_values ""
						foreach value $info(values) {
							lappend replace_values $config(export_null_value)
						}
						set info(values) $replace_values
					}
				}

				if {$config(export_format) == "TXT"} {
					set f [open $sfn a]
					foreach value $info(values) {
						puts $f $value
					}
					close $f

				} elseif {$config(export_format) == "BIN"} {
					set export_bytes ""
					foreach value $info(values) {
					  append export_bytes [binary format S [expr round($value)]]
					}
					set f [open $sfn a]
					fconfigure $f -translation binary
					puts -nonewline $f $export_bytes
					close $f

				} elseif {$config(export_format) == "EDF"} {
					if {![file exists $sfn]} {
						LWDAQ_print $t "ERROR: File \"$sfn\" no longer exists."
						return ""
					}
					if {!$config(export_combine) || $first_channel} {
						EDF_num_records_incr $sfn
					}
					EDF_append $sfn $info(values)

				} elseif {$config(export_format) == "NDF"} {
					if {$first_channel} {
						set info(export_buffer) [list]
					}
					lappend info(export_buffer) $info(values)
					if {$last_channel} {
						if {[catch {
							set data [Neuroexporter_ndf_combine]
							LWDAQ_ndf_data_append $sfn $data
						} message]} {
							LWDAQ_print $t "ERROR: $message"
							set info(export_buffer) [list]
							Neuroexporter_export Abort
							return ""
						}
					}
				}
			}

			# Write tracker centroid and powers to disk. Each channel's track
			# is a list of tracker measurements, which we call "slices". The
			# first slice supplies the initial position for the filter, so we
			# omit it from our export. There follow f_s * T_p slices for the
			# current interval, where f_s is the tracker sample rate and T_p is
			# the playback interval length. Each slice is a list of
			# floating-point numbers. They begin with the unfiltered centroid
			# position x, y, z in whatever units are used to provide the tracker
			# coil coordinates. Then we have the filtered x, y, and z position,
			# and the activity obtained from the filtered position, and finally
			# the power measurements from all the detector coils. These coil
			# powers are all in the range 0 to 255 so we round them in binary
			# export and write them as single bytes. In the code below, we are
			# writing the filtered centroid position to disk. If the
			# filter_divisor in the Neurotracker is 1, which is the default,
			# the filtered position will be the same as the original position.
			if {$config(export_centroid) || $config(export_powers)} {
				upvar #0 Neuroplayer_info(track_$info(channel_num)) track
				if {![info exists track]} {
					LWDAQ_print $t "ERROR: No tracker history to export,\
						make sure alt_calculate is set."
					return ""
				}
				if {$config(export_combine)} {
					set tfn [file join $config(export_dir) \
						"T$info(export_start_s).$ext"]
				} else {
					set tfn [file join $config(export_dir) \
						"T$info(export_start_s)\_$info(channel_num)\.$ext"]
				}

				if {$config(export_format) == "TXT"} {
					set export_string ""
					foreach slice [lrange $track 1 end] {
						if {$config(export_centroid)} {
							foreach p [lrange $slice 3 5] {
								append export_string "[format %.1f $p] "
							}
						}
						if {$config(export_powers)} {
							append export_string "[lrange $slice 7 end]"
						}
						set export_string [string trim $export_string]
						append export_string "\n"
					}
					set f [open $tfn a]
					puts $f [string trim $export_string]
					close $f
				} elseif {$config(export_format) == "BIN"} {
					set export_bytes ""
					foreach slice [lrange $track 1 end] {
						if {$config(export_centroid)} {
							foreach v [lrange $slice 3 5] {
								if {![string is double -strict $v]} {set v 0.0}
								append export_bytes \
									[binary format S [expr round($v*10.0)]]
							}
						}
						if {$config(export_powers)} {
							foreach p [lrange $slice 7 end] {
								if {![string is double -strict $p]} {set p 0.0}
								append export_bytes [binary format c [expr round($p)]]
							}
						}
					}
					set f [open $tfn a]
					fconfigure $f -translation binary
					puts -nonewline $f $export_bytes
					close $f
				} elseif {$config(export_format) == "EDF"} {
				# We provide no export for centroid or powers in EDF format. Before
				# we ever get to this point, we should have generated an error.
				}
			}

			# We write the activity to disk, omitting the first slice of the
			# track. The seventh element of each slice is the activity in coil
			# coordinate units per second. We assume the coordinates are in
			# centimeters. For TXT export, we write the activity in cm/s to two
			# decimal places. For BIN export, we convert to mm/s, round to the
			# nearest integer, and write two bytes in big-endian order. For EDF
			# export, we convert to mm/s and scale the range zero to
			# export_activity_max to the range 0..65535. We pass 65535 to
			# EDF_append for any activity at or above the maximum.
			if {$config(export_activity)} {
				upvar #0 Neuroplayer_info(track_$info(channel_num)) track
				if {![info exists track]} {
					LWDAQ_print $t "ERROR: No tracker history to export,\
						make sure alt_calculate is set."
					return ""
				}
				if {$config(export_combine)} {
					set afn [file join $config(export_dir) \
						"A$info(export_start_s).$ext"]
				} else {
					set afn [file join $config(export_dir) \
						"A$info(export_start_s)\_$info(channel_num)\.$ext"]
				}

				if {$config(export_format) == "TXT"} {
					set export_string ""
					foreach slice [lrange $track 1 end] {
						set v [lindex $slice 6]
						if {![string is double -strict $v]} {
							set v 0.0
						}
						append export_string "[format %.2f $v]\n"
					}
					set f [open $afn a]
					puts $f [string trim $export_string]
					close $f
				} elseif {$config(export_format) == "BIN"} {
					set export_bytes ""
					foreach slice [lrange $track 1 end] {
						set v [lindex $slice 6]
						if {![string is double -strict $v]} {
							set v 0.0
						}
						append export_bytes \
							[binary format S [expr round($v*10.0)]]
					}
					set f [open $afn a]
					fconfigure $f -translation binary
					puts -nonewline $f $export_bytes
					close $f
				} elseif {$config(export_format) == "EDF"} {
					if {!$config(export_combine) || \
							[string match "$info(channel_num):*" \
								[lindex $config(channel_selector) 0]]} {
						EDF_num_records_incr $afn
					}
					set values [list]
					set test [list]
					foreach slice [lrange $track 1 end] {
						set v [lindex $slice 6]
						lappend test $v
						if {![string is double -strict $v]} {
							set vv 0
						} else {
							if {$v * 10.0 < $config(export_activity_max)} {
								set vv [expr round( $v * 10.0 * 65535 \
									/ $config(export_activity_max))]
							} else {
								set vv 65535
							}
						}
						lappend values $vv
					}
					EDF_append $afn $values
				}
			}
		}

		# Check if we are exporting the final channel in the select list, in which case
		# we are done exporting this interval.
		if {[string match "$info(channel_num):*" \
				[lindex $config(channel_selector) end]]} {

			# If we recorded this interval, increment the export size and save
			# the end time of the interval.
			if {$interval_start_s < $info(export_end_s)} {
				set info(export_size_s) \
					[expr $info(export_size_s) + $info(play_interval_copy)]
				set info(export_actual_end_s) $interval_end_s
			}

			# If the end of the interval has reached the end time, we stop the
			# player and complete the export. We enter the Wait state and either
			# execute a Video command to concatinate our video file list, or
			# execute a Repeat command to check if we are going to start another
			# export. The Repeat command will start the next export, which will
			# in turn re-start the Player.
			if {$interval_end_s >= $info(export_end_s)} {

				# If we did not record, then the player jumped from one file to
				# another and in doing so skipped over the export end time. If
				# so, we set a flag indicating that any subsequent export should
				# begin at the start of the newly-opened archive.
				if {$interval_start_s >= $info(export_end_s)} {
					set info(export_backup) 1
				} else {
					set info(export_backup) 0
				}

				# Report the duration of the exported recording and the time
				# spanned by its intervals. We issue a warning if we have
				# exported less recording time than requested, or if the
				# recording spans more time than requested.
				set requested [expr $info(export_end_s) - $info(export_start_s)]
				set missing [format %.1f [expr $requested - $info(export_size_s)]]
				set span [format %.1f [expr $info(export_actual_end_s) \
					- $info(export_start_s)]]
				set excess [format %.1f [expr $span - $requested]]
				LWDAQ_print $t "Exported $info(export_size_s) s\
					of requested $requested s,\
					spanning $span s from $info(export_start_s) s\
					to $info(export_actual_end_s) s."
				if {$missing > 0} {
					LWDAQ_print $t "WARNING: Export contains $missing s\
						less recording time than requested."
				}
				if {$excess > 0} {
					LWDAQ_print $t "WARNING: Export spans time interval\
						$excess s longer than requested."
				}

				# Stop the Player and move to Wait state.
				set info(play_state) "Stop"
				set info(export_state) "Wait"

				# Either execute a Repeat or a Video command.
				if {[llength $info(export_vfl)] == 0} {
					LWDAQ_print $t "Export complete in\
						[expr [clock seconds] - $info(export_run_start)] s." $info(title_color)
					LWDAQ_post "Neuroexporter_export Repeat"
				} else {
					LWDAQ_post "Neuroexporter_export Video"
				}
			}
		}
		return ""
	}

	# The Video command handles the concatination of segments in the concatination
	# list prepared by the Start command.
	if {$cmd == "Video"} {

		# We enter the Wait state when we have completed export of signals
		# from NDF files, or upon completion of the Start command if we are
		# exporting video alone. We now start the concatenation of our video
		# segments and enter the Concat state.
		if {$info(export_state) == "Wait"} {
			set num_files [llength $info(export_vfl)]
			LWDAQ_print $t "Concatinating $num_files video segments,\
				expecting final video length\
				[format %.2f [expr $info(export_end_s) - $info(export_start_s)]] s."
			LWDAQ_print $t "Concatination will take approximately\
				[expr $config(export_duration)/600] s on a 1-GHz CPU."

			# We ask ffmpeg to report only errors and direct its standard
			# error output to the concatenation log.
			if {[catch {
				cd $info(video_export_scratch)
				set clf [open concat_list.txt w]
				try {
					foreach vfn $info(export_vfl) {
						set fn [regsub -all {\\} [file nativename $vfn] {\\\\}]
						puts $clf "file $fn"
					}
				} finally {
					close $clf
				}
				file delete Export.mp4
				set info(export_concat_pid) [exec $info(ffmpeg) \
					-nostdin -f concat -safe 0 -loglevel error \
					-i concat_list.txt -c copy \
					Export.mp4 2> $info(video_export_log) &]
			} error_message]} {
				LWDAQ_print $t \
					"ERROR: Cannot start video concatenation, $error_message"
				Neuroexporter_export Abort
				return ""
			}
			set info(export_state) "Concat"
			LWDAQ_post "Neuroexporter_export Video"
			return ""
		}

		# In the Concat state, we wait for ffmpeg to finish. If the
		# concatenation fails, we abort the export. Otherwise we save the video
		# and post the Repeat command.
		if {$info(export_state) == "Concat"} {

			# If there is an export process running, wait a while longer.
			if {[LWDAQ_process_exists $info(export_concat_pid)]} {
				LWDAQ_post "Neuroexporter_export Video"
				return ""
			}

			set info(export_concat_pid) "0"

			# Check the concatenation log for errors and confirm that
			# ffmpeg has produced a video of positive duration. Only
			# then do we move the video into the export directory,
			# replacing any previous export of the same name.
			set log ""
			if {[catch {
				cd $info(video_export_scratch)
				set elf [open $info(video_export_log) r]
				set log [string trim [read $elf]]
				close $elf
				if {$log != ""} {error "ffmpeg error log follows."}
				if {![file exists Export.mp4] || ([file size Export.mp4] == 0)} {
					error "no video produced by ffmpeg."
				}
				set vfi [Neuroplayer_video_info Export.mp4]
				scan $vfi %d%d%f%f width height framerate vlen
				if {$vlen <= 0} {error "invalid video duration."}
				set export_file [file join $config(export_dir) \
					[file tail [lindex $info(export_vfl) 0]]]
				file rename -force Export.mp4 $export_file
			} error_message]} {
				LWDAQ_print $t "ERROR: Cannot complete video export, $error_message"
				if {$log != ""} {LWDAQ_print $t $log $info(debug_color)}
				catch {close $elf}
				Neuroexporter_export Abort
				return ""
			}
			LWDAQ_print $t "Created [file tail $export_file],\
				ffmpeg reports length [format %.2f $vlen] s\
				at $framerate fps."

			# Delete video files if instructed to do so.
			if {$config(video_export_clean)} {
				file delete -- {*}[glob -nocomplain *.mp4]
			}

			# Report, change state to Wait and call Repeat command.
			LWDAQ_print $t "Export complete in\
				[expr [clock seconds] - $info(export_run_start)] s." $info(title_color)
			set info(export_state) "Wait"
			LWDAQ_post "Neuroexporter_export Repeat"
			return ""
		}
	}

	# The Repeat command checks to see if we should start another export. If so,
	# we begin at the end of the last interval we exported, or at the start of
	# the next archive if we have reached the end of the previous one. When
	# exporting video alone, we begin at the requested end time of the previous
	# export.
	if {$cmd == "Repeat"} {
		if {$info(export_state) != "Wait"} {
			return ""
		}

		if {$config(export_reps) == "*"} {
			set repeat 1
		} elseif {[string is integer $config(export_reps)] \
			&& ($config(export_reps) > 1)} {
			set repeat 1
			set config(export_reps) [expr $config(export_reps) - 1]
		} else {
			set repeat 0
			set config(export_reps) 1
		}

		if {$repeat} {
			if {$play_ndf} {
				# If the export_backup flag is set, we have entered a new
				# archive and jumped past the end time of the previous export.
				# So we back up to the start of the new archive before we begin
				# our next export.
				if {$info(export_backup)} {
					LWDAQ_post [list Neuroexporter_set_start Archive 0]
				} elseif {$config(play_time) == $info(play_end_time)} {
				# If our export ends exactly at the end time of an archive, we
				# step to the next archive and set the export start to the start
				# of that archive. This way, we preserve the timestamps of the
				# original NDF files in our export files.
					LWDAQ_post [list Neuroplayer_play Step]
					LWDAQ_post [list Neuroexporter_set_start Archive 0]
				} else {
				# We are well within an archive, so set the start time to the
				# end of the current interval.
					LWDAQ_post [list Neuroexporter_set_start Step 0]
				}
			} else {
				# If we are just exporting video files, set set the next export
				# start time to the current export end time.
				set config(export_start_datetime) \
					[Neuroplayer_clock_convert $info(export_end_s)]
			}

			# Set the Neuroexporter state to Idle and start another export. We
			# post the export to the queue, so it will begin after that tasks
			# posted in the lines above.
			set info(export_state) "Idle"
			LWDAQ_post [list Neuroexporter_export Start]
			return ""
		} else {
			# If we are not repeating, got to Idle and exit.
			set info(export_state) "Idle"
			return ""
		}
	}

	return ""
}

#
# Neuroplayer_clock_jump constructs an event string from the datetime entered
# in the Clock Panel and passes it to Neuroplayer_jump. We retain the current
# channel selection. If we cannot find an archive containing the entire playback
# interval beginning at the specified datetime, Neuroplayer_jump reports an
# error.
#
proc Neuroplayer_clock_jump {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	set jump_time [Neuroplayer_clock_convert $config(jump_to_datetime)]
	if {$jump_time > 0} {
		set config(jump_to_datetime) [Neuroplayer_clock_convert $jump_time]
		Neuroplayer_jump "$jump_time 0.0 ? \"$config(jump_to_datetime)\"" 0
	}
	return ""
}

#
# Neuroplayer_calibration allows us to view and edit the global baseline
# power values used by some processors to produce interval characteristics
# that are independent of the sensitivity of the sensor. The processor can
# use these global variables to keep track of a "baseline" power value by
# which other power measurements may be divided to obtain a normalised
# power measurement. We can save the baseline power values to the metadata
# of an NDF file, or load them from the metadata.
#
proc Neuroplayer_calibration {{name ""}} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	# Abort if we don't have graphics.
	if {!$info(gui)} {return ""}

	set w $info(window)\.baselines
	if {[winfo exists $w]} {
		raise $w
		return ""
	}
	toplevel $w
	wm title $w "Calibration Panel V$info(version)"
	scan [wm maxsize .] %d%d x y
	wm maxsize $w [expr $x*4] [expr $y*1]

	set f [frame $w.controls]
	pack $f -side left -fill both

	button $f.refresh -text "Update Panel" -command {
		destroy $Neuroplayer_info(window)\.baselines
		LWDAQ_post Neuroplayer_calibration
	}
	pack $f.refresh -side top
	button $f.rstclr -text "Reset Colors" -command {
		set Neuroplayer_config(color_table) {0 0}
		destroy $Neuroplayer_info(window)\.baselines
		LWDAQ_post Neuroplayer_calibration
	}
	pack $f.rstclr -side top

	label $f.lsel -text "Include String:" -fg $info(label_color)
	entry $f.einc -textvariable Neuroplayer_config(calibration_include) -width 35
	pack $f.lsel $f.einc -side top

	label $f.bpl -text "Baseline Power Control:" -fg $info(label_color)
	pack $f.bpl -side top

	set f [frame $w.controls.f1  -border 4]
	pack $f -side top -fill both

	button $f.nb -text "Set Baselines To:" -command {Neuroplayer_baselines_set}
	entry $f.bset -textvariable Neuroplayer_config(bp_set)
	grid $f.nb $f.bset -sticky news

	set f [frame $w.controls.f2 -border 4]
	pack $f -side top -fill both

	button $f.reset -text "Reset Baselines" -command {Neuroplayer_baseline_reset}
	pack $f.reset -side top
	button $f.read -text "Read Baselines from Metadata" \
		-command {Neuroplayer_baselines_read $Neuroplayer_config(bp_name)}
	pack $f.read -side top
	button $f.save -text "Write Baselines to Metadata" \
		-command {Neuroplayer_baselines_write $Neuroplayer_config(bp_name)}
	pack $f.save -side top

	set f [frame $w.controls.f3 -border 4]
	pack $f -side top -fill both

	label $f.lname -text "Name for Metadata Reads and Writes:" -fg $info(label_color)
	pack $f.lname -side top
	entry $f.name -textvariable Neuroplayer_config(bp_name)
	pack $f.name -side top

	set f [frame $w.controls.f4 -border 4]
	pack $f -side top -fill both

	label $f.lplayback -text "Playback Strategy:" -fg $info(label_color)
	pack $f.lplayback -side top
	checkbutton $f.autoreset -variable Neuroplayer_config(bp_autoreset) \
		-text "Reset Baselines on Playback Start"
	pack $f.autoreset -side top
	checkbutton $f.autoread -variable Neuroplayer_config(bp_autoread) \
		-text "Read Baselines from Metadata on Playback Start"
	pack $f.autoread -side top
	checkbutton $f.autowrite -variable Neuroplayer_config(bp_autowrite) \
		-text "Write Baselines to Metadata on Playback Finish"
	pack $f.autowrite -side top

	set f [frame $w.controls.f5 -border 4]
	pack $f -side top -fill both

	label $f.ljump -text "Jumping Strategy:" -fg $info(label_color)
	pack $f.ljump -side top
	radiobutton $f.jumpread -variable Neuroplayer_config(jump_strategy) \
		-text "Read Baselines from Metadata" -value "read"
	radiobutton $f.jumplocal -variable Neuroplayer_config(jump_strategy) \
		-text "Use Current Baseline Power" -value "local"
	radiobutton $f.jumpevent -variable Neuroplayer_config(jump_strategy) \
		-text "Use Baseline Power in Event Description" -value "event"
	pack $f.jumpread $f.jumplocal $f.jumpevent -side top

	# Get a list of the channels we are supposed to display in the calibration
	# window, and the codes for including channels based upon their alert
	# values.
	set inclist ""
	foreach inc_code $config(calibration_include)	{
		if {[regexp {([0-9]+)\-([0-9]+)} $inc_code match a b]} {
			for {set id $a} {$id <= $b} {incr id} {
				lappend inclist $id
			}
		} else {
			lappend inclist $inc_code
		}
	}

	# Determine which channels we should display by consulting the include
	# string and the channel states. For each selected channel, we display
	# its identifier, its plotting color, and an entry box in which we can
	# edit its baseline power.
	set count 0
	for {set id $info(min_id)} {$id <= $info(max_id)} {incr id} {
		if {$id % $info(set_size) == $info(set_size) - 1} {continue}
		if {$id % $info(set_size) == 0} {continue}

		if {$count % $config(activity_rows) == 0} {
			set f [frame $w.calib$count -relief groove -border 4]
			pack $f -side left -fill y -expand 1
			label $f.id -text "ID" -fg $info(title_color)
			label $f.color -text "  " -fg $info(title_color)
			label $f.baseline -text "BP" -fg $info(title_color)
			grid $f.id $f.color $f.baseline -sticky ew
			incr count
		}

		if {([set info(status_$id)] != "None") && ([set info(qty_$id)] == 0)} {
			set info(status_$id) "Off"
		}

		if {([lsearch $inclist "All"] >= 0) \
				|| ([lsearch $inclist [set info(status_$id)] ] >= 0) \
				|| ([lsearch $inclist $id] >= 0)} {
			set color [lwdaq tkcolor [Neuroplayer_color $id]]
			label $f.l$id -text $id -anchor w
			label $f.c$id -text "   " -bg $color
			bind $f.c$id <ButtonPress> \
				[list Neuroplayer_color_swap $id $f.c$id Press %x %y]
			entry $f.e$id -textvariable Neuroplayer_info(bp_$id) \
				-relief sunken -bd 1 -width 7
			grid $f.l$id $f.c$id $f.e$id -sticky ew
			incr count
		}
	}
	return ""
}

#
# Neuroplayer_baseline_reset sets all the baseline power values to the
# reset value, which is supposed to be so high that no channel will have a
# baseline power exceeding it.
#
proc Neuroplayer_baseline_reset {} {
	upvar #0 Neuroplayer_info info

	for {set i $info(min_id)} {$i <= $info(max_id)} {incr i} {
		set info(bp_$i) $info(bp_reset)
	}
	return ""
}

#
# Neuroplayer_baselines_set sets all the baseline power values to the bp_set
# value.
#
proc Neuroplayer_baselines_set {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	for {set i $info(min_id)} {$i <= $info(max_id)} {incr i} {
		set info(bp_$i) $config(bp_set)
	}
	Neuroplayer_print "Set baselines for all active channels to $config(bp_set)."
	return ""
}

#
# Neuroplayer_baselines_write saves the baseline powers of all channels
# whose status is not "None" in the metadata of the current playback
# archive. We replace any existing baseline power string of the same name.
# We include baseline powers that meet or exceed the reset value, although
# Neuroplayer_baselines_read will ignore these values.
#
proc Neuroplayer_baselines_write {name} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {[regexp {[^a-zA-Z0-9_\-\.]} $name]} {
		Neuroplayer_print "ERROR: Name \"$name\" invalid contains illegal characters."
		return ""
	}

	if {[catch {set metadata [LWDAQ_ndf_string_read $config(play_file)]} error_string]} {
		Neuroplayer_print "ERROR: $error_string"
		return ""
	}

	if {$name == $info(no_name)} {
		set pattern "<baseline>\[^<\]*</baseline>"
	} else {
		set escaped_name [string map [list . {\.}] $name]
		set pattern "<baseline id=\"$escaped_name\">\[^<\]*</baseline>"
	}
	set metadata [string trim [regsub -all $pattern $metadata ""]]

	if {$name == $info(no_name)} {
		append metadata "\n<baseline>\n"
	} else {
		append metadata "\n<baseline id=\"$name\">\n"
	}

	for {set id $info(min_id)} {$id <= $info(max_id)} {incr id} {
		if {$info(status_$id) != "None"} {
			append metadata "$id $info(bp_$id)\n"
		}
	}
	append metadata "</baseline>\n"
	LWDAQ_ndf_string_write $config(play_file) [string trim $metadata]\n
	Neuroplayer_print "Wrote baselines \"$name\" to [file tail $config(play_file)]."
	return ""
}

#
# Neuroplayer_baselines_read looks for a baseline power string of the
# specified name in the metadata of the current playback archive. We read
# the baseline powers into the baseline power array, ignoring any that
# meet or exceed the reset value. We leave unchanged the baseline powers
# of channels for which we find no valid baseline power.
#
proc Neuroplayer_baselines_read {name} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {[regexp {[^a-zA-Z0-9_\-\.]} $name]} {
		Neuroplayer_print "ERROR: Baseline name \"$name\" contains illegal characters."
		return ""
	}

	if {[catch {set metadata [LWDAQ_ndf_string_read $config(play_file)]} error_string]} {
		Neuroplayer_print "ERROR: $error_string"
		return ""
	}

	if {$name == $info(no_name)} {
		set pattern "<baseline>(\[^<\]*)</baseline>"
	} else {
		set escaped_name [string map [list . {\.}] $name]
		set pattern "<baseline id=\"$escaped_name\">(\[^<\]*)</baseline>"
	}

	if {[regexp $pattern $metadata match baselines]} {
		foreach {id bp} [string trim $baselines] {
			if {$bp < $info(bp_reset)} {
				set info(bp_$id) $bp
			}
		}
	} else {
		Neuroplayer_print "ERROR: No baselines \"$name\" in\
			[file tail $config(play_file)]."
		return ""
	}
	Neuroplayer_print "Read baselines \"$name\" from [file tail $config(play_file)]."
	return ""
}

#
# Neuroplayer_activity opens the Activity Panel, in which we display the
# number of samples received in the playback interval, the nominal sample
# rate, and the reception state of each channel selected for display. The
# nominal sample rate may have been specified by the user or determined
# by Neuroplayer_signal from the default sample rates.
#
proc Neuroplayer_activity {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	# Abort if we don't have graphics.
	if {!$info(gui)} {return ""}

	set w $info(window)\.activity
	if {[winfo exists $w]} {
		raise $w
		return ""
	}
	toplevel $w
	scan [wm maxsize .] %d%d x y
	wm maxsize $w [expr $x*4] [expr $y*1]
	wm title $w "Activity Panel V$info(version)"

	# Make a frame for controls.
	set ff [frame $w.controls]
	pack $ff -side top -fill x -expand 1

	# Controls.
	label $ff.include -text "Include Channels:" -fg $info(label_color)
	pack $ff.include -side left -expand yes
	entry $ff.string -textvariable Neuroplayer_config(activity_include) -width 35
	pack $ff.string -side left -expand yes

	# Make another frame for controls.
	set ff [frame $w.controls2]
	pack $ff -side top -fill x -expand 1

	button $ff.update -text "Update Panel" -command {
		destroy $Neuroplayer_info(window)\.activity
		LWDAQ_post Neuroplayer_activity
	}
	pack $ff.update -side left -expand yes
	button $ff.reset -text "Reset States" -command {
		for {set id $Neuroplayer_info(min_id)} \
			{$id <= $Neuroplayer_info(max_id)} \
			{incr id} {
			set Neuroplayer_info(status_$id) "None"
		}
	}
	pack $ff.reset -side left -expand yes
	button $ff.rstclr -text "Reset Colors" -command {
		set Neuroplayer_config(color_table) {0 0}
		destroy $Neuroplayer_info(window)\.activity
		LWDAQ_post Neuroplayer_activity
	}
	pack $ff.rstclr -side left -expand yes


	# Make large frame for the activity columns.
	set ff [frame $w.activity]
	pack $ff -side top -fill x -expand 1

	# Get a list of the channels we are supposed to display in the activity
	# window, and the codes for including channels based upon their alert
	# values.
	set inclist ""
	foreach inc_code $config(activity_include)	{
		if {[regexp {([0-9]+)\-([0-9]+)} $inc_code match a b]} {
			for {set id $a} {$id <= $b} {incr id} {
				lappend inclist $id
			}
		} else {
			lappend inclist $inc_code
		}
	}

	# Determine which channels we should display by consulting the include
	# string and the channel states. For each selected channel, we display
	# its identifier, its plotting color, the number of samples received,
	# its nominal sample rate, and its reception state.
	set count 0
	set info(activity_selected) [list]
	for {set id $info(min_id)} {$id <= $info(max_id)} {incr id} {
		if {$id % $info(set_size) == $info(set_size) - 1} {continue}
		if {$id % $info(set_size) == 0} {continue}

		if {$count % $config(activity_rows) == 0} {
			set f [frame $ff.column_$count -relief groove -border 4]
			pack $f -side left -fill y -expand 1
			label $f.id -text "ID" -fg $info(title_color)
			label $f.cc -text "   " -fg $info(title_color)
			label $f.csps -text "Qty" -fg $info(title_color)
			label $f.msps -text "SPS" -fg $info(title_color)
			label $f.alert -text "State" -fg $info(title_color)
			grid $f.id $f.cc $f.csps $f.msps $f.alert -sticky ew
			incr count
		}

		if {([set info(status_$id)] != "None") && ([set info(qty_$id)] == 0)} {
			set info(status_$id) "Off"
		}

		if {([lsearch $inclist "All"] >= 0) \
				|| ([lsearch $inclist [set info(status_$id)]] >= 0) \
				|| ([lsearch $inclist $id] >= 0)} {
			label $f.id_$count -text $id -anchor w
			set color [lwdaq tkcolor [Neuroplayer_color $id]]
			label $f.cc_$count -text " " -bg $color
			bind $f.cc_$count <ButtonPress> \
				[list Neuroplayer_color_swap $id $f.cc_$count Press %x %y]
			label $f.csps_$count -textvariable Neuroplayer_info(qty_$id) -width 4
			label $f.msps_$count -textvariable Neuroplayer_info(sps_$id) -width 4
			label $f.status_$count -textvariable Neuroplayer_info(status_$id) -width 6
			grid $f.id_$count $f.cc_$count $f.csps_$count \
				$f.msps_$count $f.status_$count -sticky ew
			lappend info(activity_selected) $id
			incr count
		}
	}
	return ""
}

#
# Neuroplayer_color_swap uses mouse events to switch the display colors.
#
proc Neuroplayer_color_swap {id w e x y} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	# Abort if we don't have graphics.
	if {!$info(gui)} {return ""}

	if {$e == "Press"} {
		if {[LWDAQ_inside_widget $w $x $y]} {
			set index [lsearch -index 0 $config(color_table) $id]
			if {$index >= 0} {
				set code [lindex $config(color_table) $index 1]
				set code [expr $code + 1]
				lset config(color_table) $index 1 $code
			} else {
				set code [expr $id + 31]
				lappend config(color_table) "$id $code"
			}
			set color [lwdaq tkcolor $code]
		} else {
			set color [lwdaq tkcolor [Neuroplayer_color $id]]
		}
	} else {
		set color "white"
	}
	$w configure -bg $color
	return ""
}

#
# Neuroplayer_fresh_vt clears the value-time image and prepares its grid.
#
proc Neuroplayer_fresh_vt {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {![winfo exists $info(window)]} {return ""}
	lwdaq_graph "0 0" $info(vt_image) -fill 1 \
		-x_min 0 -x_max 1 -x_div $config(t_div) \
		-y_min 0 -y_max 1 -y_div $config(v_div) \
		-color 1
	return ""
}

#
# Neuroplayer_fresh_af clears the amplitude-frequency image and prepares its grid.
#
proc Neuroplayer_fresh_af {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {![winfo exists $info(window)]} {return ""}
	lwdaq_graph "0 0" $info(af_image) -fill 1 -x_min 0 -x_max 1 -y_min 0 -y_max 1
	
	if {$config(log_frequency)} {
		if {$config(f_min) < [lindex $info(log_lines) 0]} {
			set config(f_min) [lindex $info(log_lines) 0]
		}
		foreach f $info(log_lines) {
			if {$f < $config(f_min)} {continue}
			if {$f > $config(f_max)} {break}
			lwdaq_graph "[expr log($f)] 0 [expr log($f)] 1" $info(af_image) -fill 0 \
				-x_min [expr log($config(f_min))] -x_max [expr log($config(f_max))] \
				-y_min 0 -y_max 1 -color $info(log_color)
		}
	} else {
		lwdaq_graph "0 0" $info(af_image) -fill 0 \
			-x_min 0 -x_max 1 -x_div $config(f_div) \
			-y_min 0 -y_max 1 -y_div 0 \
			-color 1
	}
	
	if {$config(log_amplitude)} {
		if {$config(a_min) < [lindex $info(log_lines) 0]} {
			set config(a_min) [lindex $info(log_lines) 0]
		}
		foreach a $info(log_lines) {
			if {$a < $config(a_min)} {continue}
			if {$a > $config(a_max)} {break}
			lwdaq_graph "0 [expr log($a)] 1 [expr log($a)]" $info(af_image) -fill 0 \
				-y_min [expr log($config(a_min))] -y_max [expr log($config(a_max))] \
				-x_min 0 -x_max 1 -color $info(log_color)
		}
	} else {
		lwdaq_graph "0 0" $info(af_image) -fill 0 \
			-x_min 0 -x_max 1 -x_div 0 \
			-y_min 0 -y_max 1 -y_div $config(a_div) \
			-color 1
	}

	return ""
}

#
# Neuroplayer_draw_vt displays the value-time image in the Neuroplayer and
# in its magnified view, if open.
#
proc Neuroplayer_draw_vt {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {!$info(gui)} {return ""}
	lwdaq_draw $info(vt_image) $info(vt_photo)
	if {[winfo exists $info(vt_view)]} {
		lwdaq_draw $info(vt_image) $info(vt_view_photo) -zoom $config(vt_view_zoom)
	}
	return ""
}

#
# Neuroplayer_draw_af displays the amplitude-frequency image in the Neuroplayer
# and in its magnified view, if open.
#
proc Neuroplayer_draw_af {} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	if {!$info(gui)} {return ""}
	lwdaq_draw $info(af_image) $info(af_photo)
	if {[winfo exists $info(af_view)]} {
		lwdaq_draw $info(af_image) $info(af_view_photo) -zoom $config(af_view_zoom)
	}
	return ""
}

#
# Neuroplayer_magnified_view opens a separate window in which we display
# the value-time graph if figure is "vt" or the amplitude-frequency graph
# if figure is "af". The magnification of the graphs is determined by
# vt_view_zoom and af_view_zoom respectively. If the requested window
# already exists, we raise it.
#
proc Neuroplayer_magnified_view {figure} {
	upvar #0 Neuroplayer_info info

	# Abort if we don't have graphics.
	if {!$info(gui)} {return ""}

	if {$figure == "vt"} {
		set w $info(vt_view)
		if {[winfo exists $w]} {
			raise $w
			return ""
		}
		toplevel $w
		wm title $w "Value vs. Time Magnified View, Neuroplayer $info(version)"
   		set info(vt_view_photo) [image create photo "_Neuroplayer_vt_view_photo_"]
   		set l $w.plot
   		label $l -image $info(vt_view_photo)
		pack $l -side top
	}
	if {$figure == "af"} {
		set w $info(af_view)
		if {[winfo exists $w]} {
			raise $w
			return ""
		}
		toplevel $w
		wm title $w "Amplitude vs. Frequency Magnified View, Neuroplayer $info(version)"
   		set info(af_view_photo) [image create photo "_Neuroplayer_af_view_photo_"]
   		set l $w\.plot
   		label $l -image $info(af_view_photo)
		pack $l -side top
	}

	set f [frame $w.controls]
	entry $f.b -textvariable Neuroplayer_info(play_file_tail) \
		-width $info(file_tail_width)
	pack $f.b -side left -expand yes
	button $f.pick -text "Pick" -command "Neuroplayer_command Pick"
	pack $f.pick -side left -expand yes
	if {$figure == "vt"} {
		foreach a "SP CP NP" {
			set b [string tolower $a]
			radiobutton $f.$b -variable Neuroplayer_config(vt_mode) \
				-text $a -value $a
			pack $f.$b -side left -expand yes
		}
		label $f.lv_range -text "v_range:" -fg $info(label_color)
		entry $f.ev_range -textvariable Neuroplayer_config(v_range) -width 5
		pack $f.lv_range $f.ev_range -side left -expand yes
	}
	pack $f -side top
	foreach a {Play Step Stop Repeat Back} {
		set b [string tolower $a]
		button $f.$b -text $a -command "Neuroplayer_command $a"
		pack $f.$b -side left -expand yes
	}
	button $f.metadata -text "Metadata" -command {
		LWDAQ_post [list Neuroplayer_metadata_view play]
	}
	pack $f.metadata -side left -expand yes
	button $f.overview -text "Overview" -command {
		LWDAQ_post [list LWDAQ_post "Neuroplayer_overview"]
	}
	pack $f.overview -side left -expand yes

	LWDAQ_bind_command_key $w Left {Neuroplayer_command Back}
	LWDAQ_bind_command_key $w Right {Neuroplayer_command Step}
	LWDAQ_bind_command_key $w greater {Neuroplayer_command Play}
	LWDAQ_bind_command_key $w Up [list LWDAQ_post {Neuroplayer_jump Next_NDF 0}]
	LWDAQ_bind_command_key $w Down [list LWDAQ_post {Neuroplayer_jump Previous_NDF 0}]
	LWDAQ_bind_command_key $w less [list LWDAQ_post {Neuroplayer_jump Current_NDF 0}]

	# A processor may have plotted on an image whose display is clear.
	if {$figure == "vt"} {
		if {$info(vt_clear)} {Neuroplayer_fresh_vt}
		Neuroplayer_draw_vt
	} else {
		if {$info(af_clear)} {Neuroplayer_fresh_af}
		Neuroplayer_draw_af
	}

	return $figure
}

#
# Neuroplayer_plot_signal plots a signal in the overlay of vt_image by
# calling lwdaq_graph. We leave the display of the graph on the screen
# until we have plotted all the signals. The signal is a list of timestamp
# and sample value pairs. If we don't specify a signal, we use info(signal).
# If we don't specify a color, we call Neuroplayer_color to obtain the
# plotting color of the current channel. For more information about
# lwdaq_graph, see the LWDAQ Command Reference.
#
proc Neuroplayer_plot_signal {{color ""} {signal ""}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	upvar result result
	global LWDAQ_Info

	# Abort if running in no-gui mode.
	if {!$info(gui)} {return ""}

	# Select colors and signal.
	if {$color == ""} {set color [Neuroplayer_color $info(channel_num)]}
	if {$signal == ""} {set signal $info(signal)}

	# Check the range and offset parameters for errors.
	foreach a {v_range v_offset} {
		if {![string is double -strict $config($a)]} {
			set result "ERROR: Invalid value, \"$config($a)\" for $a."
			return ""
		}
	}

	# Check color for errors.
	if {[llength $color] > 1} {
		set result "ERROR: Invalid color, \"$color\"."
		return ""
	}

	# Set up the range and plot the values.
	if {$config(vt_mode) == "CP"} {
		lwdaq_graph $signal $info(vt_image) \
			-y_min [expr $config(v_offset) - ($config(v_range) / 2) ] \
			-y_max [expr $config(v_offset) + ($config(v_range) / 2) ] \
			-color $color -width $config(vt_pen_width) \
			-ac_couple 1
	} elseif {$config(vt_mode) == "NP"} {
		lwdaq_graph $signal $info(vt_image) \
			-y_min 0 -y_max 0 \
			-color $color -width $config(vt_pen_width) \
			-ac_couple 0
	} else {
		lwdaq_graph $signal $info(vt_image) \
			-y_min $config(v_offset) \
			-y_max [expr $config(v_offset) + $config(v_range)] \
			-color $color -width $config(vt_pen_width) \
			-ac_couple 0
	}

	# Check for errors and report.
	if {[lwdaq_error_string] != ""} {Neuroplayer_print [lwdaq_error_string]}

	LWDAQ_support
	return ""
}

#
# Neuroplayer_plot_values takes a list of values and plots them in the value
# versus time display as if they were evenly-spaced samples. The routine is
# identical to Neuroplayer_plot_signal except that we don't have to pass it a
# string of x-y values, only the y-values. We pass the routine a color and a
# string of values. If the values are omitted, the routine uses the current
# string of values in info(values).
#
proc Neuroplayer_plot_values {{color ""} {values ""}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	upvar result result
	global LWDAQ_Info

	# Abort if running in no-gui mode.
	if {!$info(gui)} {return ""}

	# Select values.
	if {$values == ""} {set values $info(values)}

	# Construct a signal for Neuroplayer_plot_signal.
	set timestamp 0
	set signal ""
	foreach v $values {
		append signal "$timestamp $v "
		incr timestamp
	}

	# Call the plot routine.
	Neuroplayer_plot_signal $color $signal

	return ""
}



#
# Neuroplayer_plot_spectrum plots a spectrum in the overlay of af_image.
# We leave the display of the graph on the screen until we have plotted
# all the spectra. The spectrum must be in the format returned by
# Neuroplayer_spectrum. We obtain the amplitude of each component from
# the first number in each pair and calculate its frequency by starting
# at zero and adding info(f_step) for each successive pair. If we don't
# specify a spectrum, we use info(spectrum). If we don't specify a color,
# we call Neuroplayer_color to obtain the plotting color of the current
# channel.
#
proc Neuroplayer_plot_spectrum {{color ""} {spectrum ""}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	upvar result result
	global LWDAQ_Info

	# Abort if running in no-gui mode.
	if {!$info(gui)} {return ""}

	# Select color and spectrum values.
	if {$color == ""} {set color [Neuroplayer_color $info(channel_num)]}
	if {$spectrum == ""} {set spectrum $info(spectrum)}

	# Check the range parameters for errors.
	foreach a {a_min a_max f_min f_max} {
		if {![string is double -strict $config($a)]} {
			set result "ERROR: Invalid value, \"$config($a)\" for $a."
			return ""
		}
	}

	# Extract the amplitudes and associate them with frequencies.
	set amplitudes ""
	set frequency 0
	foreach {a p} $spectrum {
		if {($frequency >= $config(f_min)) && ($frequency <= $config(f_max))} {

			if {$config(log_amplitude)} {
				if {$a > 0.0} {
					set plot_y [format %.3f [expr log($a)]]
				} else {
					set plot_y [format %.3f [expr log([lindex $info(log_lines) 0])]]
				}
			} else {
				set plot_y $a
			}

			if {$config(log_frequency)} {
				set plot_x [format %.3f [expr log($frequency)]]
			} else {
				set plot_x $frequency
			}

			append amplitudes "$plot_x $plot_y "
		}
		set frequency [expr $frequency + $info(f_step)]
	}

	# Set ranges.
	if {$config(log_frequency)} {
		set x_min [expr log($config(f_min))]
		set x_max [expr log($config(f_max))]
	} else {
		set x_min $config(f_min)
		set x_max $config(f_max)
	}
	if {$config(log_amplitude)} {
		set y_min [expr log($config(a_min))]
		set y_max [expr log($config(a_max))]
	} else {
		set y_min $config(a_min)
		set y_max $config(a_max)
	}

	# Plot in the af image.
	lwdaq_graph $amplitudes $info(af_image) \
		-x_min $x_min -x_max $x_max \
		-y_min $y_min -y_max $y_max \
		-color $color -width $config(af_pen_width)

	# Detect errors.
	if {[lwdaq_error_string] != ""} {Neuroplayer_print [lwdaq_error_string]}

	LWDAQ_support
	return ""
}

#
# Neuroplayer_play manages the playback and processing of signals from
# archive files. We read messages from the playback archive into buffer_image
# until we have enough clock messages to span the playback interval. We
# transfer the messages belonging to this interval to data_image and retain
# the remaining messages in buffer_image for subsequent intervals. We
# determine which channels are active and select those we want to process
# with the channel_selector string. For each selected channel we extract or
# reconstruct the signal, calculate its spectrum if required, and perform
# any processing, plotting, tracking, and exporting requested by the user.
# We can print the results of processing and save them to a characteristics
# file. If we don't specify a command, we continue with the action indicated
# by info(play_state). The available commands are Play, Step, Stop, Repeat,
# Back, Pick, PickDir, First, Last, and Reload.
#
proc Neuroplayer_play {{command ""}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config
	upvar #0 LWDAQ_config_Receiver iconfig
	upvar #0 LWDAQ_info_Receiver iinfo
	global LWDAQ_Info

	# Make sure we have the info array.
	if {![array exists info]} {return ""}

	# Check if we have an overriding command.
	if {$command != ""} {set info(play_state) $command}

	# Stop can cancel reprocessing during LWDAQ_support. In that case we must
	# not pass the interrupted step to the ordinary classification handler.
	set reprocess_step [expr {$info(classifier_state) == "Reprocess"}]

	# Configure the event queue for slow or fast play.
	if {$config(slow_play)} {
		set LWDAQ_Info(queue_ms) $config(slow_play_ms)
	} else {
		set LWDAQ_Info(queue_ms) $config(fast_play_ms)
	}

	# Consider various ways in which we will do nothing and return.
	if {$LWDAQ_Info(reset)} {
		set info(play_state) "Idle"
		return ""
	}
	if {$info(gui) && ![winfo exists $info(window)]} {
		array unset info
		array unset config
		return ""
	}
	if {$info(play_state) == "Stop"} {
		Neuroplayer_notice "Idle"
		set info(play_state) "Idle"
		return ""
	}
	if {$config(video_enable) && ($config(play_interval) < $info(video_min_interval))} {
		Neuroplayer_print "ERROR: Playback interval must be a multiple\
			of $info(video_min_interval) when video is enabled."
		Neuroplayer_notice "Idle"
		set info(play_state) "Idle"
		return ""
	}

	# Check to see if there are any videos playing. We must wait for them
	# to finish before we continue with playback of the archive.
	if {$info(video_state) == "Play"} {
		LWDAQ_post Neuroplayer_play
		return ""
	}

	# When retrying Play or Step, preserve Wait until we have enough data
	# for the next interval or switch to another archive.
	if {($info(play_activity) != "Wait") || ($info(play_state) ni {Play Step})} {
		if {$info(play_state) == "Play"} {
			Neuroplayer_notice "Play"
		} else {
			Neuroplayer_notice "Busy"
		}
	}

	# Format the play time variable and save the play interval.
	set config(play_time) [Neuroplayer_play_time_format $config(play_time)]
	set info(play_interval_copy) $config(play_interval)

	# If Pick, we choose an archive for playback.
	if {$info(play_state) == "Pick"} {
		Neuroplayer_pick play_file
		set config(play_time) 0.0
		set info(play_time_copy) $config(play_time)
		set info(play_time_saved) $config(play_time)
		set info(play_file_saved) "none"
		if {![string match $config(play_dir)* $config(play_file)]} {
			Neuroplayer_print "WARNING: Directory tree changed\
				to include new play file."
			set config(play_dir) [file dirname $config(play_file)]
		}
	}

	# If PickDir we choose a directory in which to find archives for
	# playback.
	if {$info(play_state) == "PickDir"} {
		Neuroplayer_pick play_dir
		set info(play_state) "First"
	}

	# If Reload, we clear the saved play file name so that we will read
	# the archive metadata again. We reset the play time to zero, clear
	# the graphs, and change the play control to Repeat so that we will
	# process the first interval of the archive.
	if {$info(play_state) == "Reload"} {
		set info(play_file_saved) "none"
		set config(play_time) 0.0
		set info(play_time_copy) $config(play_time)
		set info(play_time_saved) 0.0
	}

	# If First or Last, we find the first or last NDF file in the
	# playback directory tree. If First, we set the play time to zero
	# and return after opening the archive. If Last, we set the play
	# time to the start of the final interval in the archive.
	if {($info(play_state) == "First") || ($info(play_state) == "Last")} {
		set play_list [LWDAQ_find_files $config(play_dir) *.ndf]
		set play_list [LWDAQ_sort_files $play_list]
		if {[llength $play_list] < 1} {
			Neuroplayer_print "ERROR: No NDF files in playback directory tree."
			Neuroplayer_notice "Idle"
			set info(play_state) "Idle"
			return ""
		}
		if {$info(play_state) == "First"} {
			set config(play_file) [lindex $play_list 0]
		} else {
			set config(play_file) [lindex $play_list end]
		}
		set config(play_time) 0.0
		set info(play_time_copy) $config(play_time)
		set info(play_file_saved) "none"
	}

	# Clear both displays when selecting or reloading an archive, even if
	# we will not be playing an interval immediately.
	if {$info(play_state) in {Pick First Last Reload}} {
		set info(signal) "0 0"
		set info(values) "0"
		set info(spectrum) "0 0"
		Neuroplayer_fresh_vt
		Neuroplayer_fresh_af
		Neuroplayer_draw_vt
		Neuroplayer_draw_af
		set info(vt_clear) 1
		set info(af_clear) 1
		if {$info(play_state) == "Reload"} {set info(play_state) "Repeat"}
		if {$info(gui)} {LWDAQ_support}
	}

	# Check that the play file exists.
	if {![file exists $config(play_file)]} {
		Neuroplayer_print "ERROR: Cannot find play file \"$config(play_file)\"."
		Neuroplayer_notice "Idle"
		set info(play_state) "Idle"
		return ""
	}

	# If we have changed files, check the new file is NDF.
	if {$config(play_file) != $info(play_file_saved)} {
		if {[catch {LWDAQ_ndf_data_check $config(play_file)} error_message]} {
			Neuroplayer_print "ERROR: Checking archive, $error_message."
			Neuroplayer_notice "Idle"
			set info(play_state) "Idle"
			return ""
		}
	}

	# If we have changed files, get the new end time for this file, set the
	# play time to the start of the file, read the payload length from the
	# new file metadata, read tracker coordinates and background powers if
	# they exist, and update the clock.
	if {$config(play_file) != $info(play_file_saved)} {
		set config(play_index) 0
		set info(play_file_tail) [file tail $config(play_file)]
		set info(play_file_saved_mtime) [file mtime $config(play_file)]
		set info(play_file_saved) $config(play_file)

		if {[catch {
			set metadata [LWDAQ_ndf_string_read $config(play_file)]
		} error_message]} {
			Neuroplayer_print "ERROR: $error_message."
			Neuroplayer_notice "Idle"
			set info(play_state) "Idle"
			return ""
		}
		set payload [LWDAQ_xml_get_list $metadata "payload"]
		if {[string is integer -strict $payload]} {
			set info(player_payload) $payload
		} else {
			set info(player_payload) 0
		}
		set coordinates [LWDAQ_xml_get_list $metadata "coordinates"]
		if {[llength $coordinates] >= 1} {
			set config(tracker_coordinates) ""
			foreach {x y} [lindex $coordinates end] {
				lappend config(tracker_coordinates) $x $y "2"
			}
		} else {
			set config(tracker_coordinates) ""
		}
		set alt [LWDAQ_xml_get_list $metadata "alt"]
		if {[llength $alt] >= 1} {
			set config(tracker_coordinates) [lindex $alt end]
		}
		set alt_bg [LWDAQ_xml_get_list $metadata "alt_bg"]
		if {[llength $alt_bg] >= 1} {
			set config(tracker_background) [lindex $alt_bg end]
		} else {
			set config(tracker_background) ""
			foreach {x y z} $config(tracker_coordinates) {
				lappend config(tracker_background) "0"
			}
		}
		set info(play_end_time) \
			[Neuroplayer_end_time $config(play_file) $info(player_payload)]
		set info(play_previous_clock) -1
		if {$config(play_time) < 0.0} {
			set config(play_time) 0.0
		}
		if {($config(play_time) \
			> [expr $info(play_end_time) - $info(play_interval_copy)])} {
			set config(play_time) [Neuroplayer_play_time_format \
				[expr $info(play_end_time) - \
				$info(play_interval_copy) - \
				fmod($info(play_end_time),$info(play_interval_copy))] ]
		}
		if {$config(play_time) < 0} {
			set config(play_time) 0.0
		}
		set info(play_time_saved) 0.0
		Neuroplayer_clock_update
		lwdaq_data_manipulate $info(buffer_image) clear
		set info(buffer_size) 0
		set info(standing_values) ""
	}

	# If the archive has changed, update its end time. This also lets
	# playback follow an archive that is still being written.
	if {$info(play_file_saved_mtime) != [file mtime $config(play_file)]} {
		set info(play_file_saved_mtime) [file mtime $config(play_file)]
		set info(play_end_time) \
			[Neuroplayer_end_time $config(play_file) $info(player_payload)]
	}

	# If Pick or First we are done.
	if {($info(play_state) == "Pick") || ($info(play_state) == "First")} {
		Neuroplayer_notice "Idle"
		set info(play_state) "Idle"
		return ""
	}

	# If Back, we move back one interval from the start of the current
	# interval. If we move before the start of this archive, we try to
	# find an earlier archive in the playback directory tree.
	if {$info(play_state) == "Back"} {
		# Set the play time back by two intervals.
		set config(play_time) [Neuroplayer_play_time_format \
			[expr $config(play_time) - 2.0 * $info(play_interval_copy)]]

		# If we are going back before the start of this archive, we try to find
		# an earlier archive, and to do this we make a list of all NDF files in the
		# directory tree, sort them alphabetically, and see if we can find our play
		# file and one earlier file in the sorted list.
		if {$config(play_time) < 0.0} {
			set p [string index [file tail $config(play_file)] 0]
			set fl [LWDAQ_find_files $config(play_dir) "*.ndf"]
			set fl [LWDAQ_sort_files $fl]
			set i [lsearch $fl $config(play_file)]
			if {$i < 0} {
				Neuroplayer_print "ERROR: Cannot find current play file\
					\"[file tail $config(play_file)]\" in playback directory tree."
				Neuroplayer_notice "Idle"
				set info(play_state) "Idle"
				return ""
			}
			set file_name [lindex $fl [expr $i - 1]]
			if {$file_name != ""} {
				Neuroplayer_print "Playback switching to $file_name."
				set config(play_file) $file_name
				set info(play_file_tail) [file tail $file_name]
				set config(play_time) $info(max_play_time)
			} else {
				Neuroplayer_print "ERROR: No earlier file in playback directory tree."
				set config(play_time) 0.0
				Neuroplayer_notice "Idle"
				set info(play_state) "Idle"
				return ""
			}
		}

		set info(play_state) "Step"
		LWDAQ_post Neuroplayer_play
		return ""
	}

	# If Repeat, we move back one interval from the start of the next
	# interval, which is the start of the interval most recently processed.
	if {$info(play_state) == "Repeat"} {
		set config(play_time) [Neuroplayer_play_time_format \
			[expr $config(play_time) - $info(play_interval_copy)]]
		if {$config(play_time) < 0.0} {
			set config(play_time) 0.0
		}
		set info(play_state) "Step"
		LWDAQ_post Neuroplayer_play front
		return ""
	}

	# We trim the text window to a maximum number of lines.
	if {[winfo exists $info(text)]} {
		if {[$info(text) index end] > 1.2 * $LWDAQ_Info(num_lines_keep)} {
			$info(text) delete 1.0 "end [expr 0 - $LWDAQ_Info(num_lines_keep)] lines"
		}
	}

	# If we have jumped since the previous interval display, we must seek
	# the point in the archive that corresponds to the desired time.
	if {$config(play_time) != $info(play_time_saved)} {
		# Because we are jumping to a new location, we set the previous clock
		# variable to the undefined code.
		set info(play_previous_clock) -1

		# Our target play time is play_time. We seek through the archive and
		# find the last clock message that occurs in the data before or exactly
		# at the target time.
		scan [Neuroplayer_seek_time \
				$config(play_file) $info(player_payload) $config(play_time)] \
			%f%u new_play_time new_play_index

		# If the new play time is less than our target, we either asked for
		# a time that does not correspond to a clock message, or there are
		# clock messages missing from the data. In either case, we move to
		# the interval boundary just before the new play time.
		if {$new_play_time < $config(play_time)} {
			set new_play_time [Neuroplayer_play_time_format \
				[expr $new_play_time - fmod($new_play_time,$info(play_interval_copy))]]
			scan [Neuroplayer_seek_time \
					$config(play_file) $info(player_payload) $new_play_time] \
				%f%u new_play_time new_play_index
		}

		# If our new play time is greater than our target play time, and the target
		# play time is itself greater than zero, something has gone wrong in the
		# seek operation.
		if {($new_play_time > $config(play_time)) && ($config(play_time) > 0)} {
			Neuroplayer_print "WARNING: No clock message preceding\
				time $config(play_time) s in [file tail $config(play_file)],\
				moving to $new_play_time s."
		}

		# Report the move to the text window when verbose is set.
		Neuroplayer_print "Moving to clock at $new_play_time s,\
			index $new_play_index,\
			closest to target $config(play_time) s." verbose

		# Set the play time and index.
		set config(play_time) $new_play_time
		set config(play_index) $new_play_index

		# Set the saved play time and clear the data buffer standing value list.
		set info(play_time_saved) $config(play_time)
		Neuroplayer_clock_update
		lwdaq_data_manipulate $info(buffer_image) clear
		set info(buffer_size) 0
		set info(standing_values) ""
	}

	# At the start of an archive, we might have to reset baseline powers and read new
	# baseline powers.
	if {$config(play_time) == 0.0} {
		if {$config(bp_autoreset)} {Neuroplayer_baseline_reset}
		if {$config(bp_autoread)} {Neuroplayer_baselines_read $config(bp_name)}
	}

	# Direct LWDAQ library error messages to the Neuroplayer text window.
	lwdaq_config -text_name $info(text)

	# Check the data we already have in the buffer image, and set our counters
	# and indeces. If we have just jumped to a new time, the buffer_size value
	# will be zero, so we don't have to check the buffer at all. But if we are
	# simply moving through a file, we will most likely have some data left over
	# data from previous file reads.
	set play_num_clocks [expr round($info(play_interval_copy) * $info(clocks_per_second))]
	if {$info(buffer_size) > 0} {
		set clocks [lwdaq_receiver $info(buffer_image) \
			"-payload $info(player_payload) -size $info(buffer_size)\
				clocks 0 $play_num_clocks"]
	} else {
		set clocks "0 0 0 0 0"
	}
	scan $clocks %d%d%d%d%d num_buff_errors num_clocks num_messages start_index end_index

	# We read more data from the file until we have enough to make an entire playback
	# interval. If the file ends, we set a flag. Our NDF read routine handles the end
	# of the file by returning all bytes available.
	set end_of_file 0
	set message_length [expr $info(core_message_length) + $info(player_payload)]
	while {($num_clocks < $play_num_clocks) && !$end_of_file} {
		if {[catch {
			set data [LWDAQ_ndf_data_read $config(play_file) \
				[expr $message_length * ($config(play_index) + $info(buffer_size))] \
				[expr $message_length * $info(block_size)]]} error_message]} {
			Neuroplayer_print "ERROR: $error_message."
			Neuroplayer_notice "Idle"
			set info(play_state) "Idle"
			return ""
		}
		set num_bytes_read [string length $data]
		set num_messages_read [expr $num_bytes_read / $message_length ]
		set num_stray_bytes [expr $num_bytes_read % $message_length ]
		if {$num_messages_read > 0} {
			Neuroplayer_print "Read $num_messages_read messages from\
				[file tail $config(play_file)]." verbose

			if {$info(max_buffer_bytes) <= \
					($info(buffer_size) * $message_length) + [string length $data]} {
				# If we have not accumulated enough clock messages so far,
				# either our buffer is not big enough to handle the message rate
				# in the telemetry system for our chosen interval, or the file
				# is corrupted. It is the corruption possibility that dominates
				# our response to the overflow. We discard the existing buffer
				# data and replace it with our new buffer data. We move the play
				# index to the first message of the newly-read data. Then we try
				# to play the file again.
				Neuroplayer_print "WARNING: Corruption or overflow\
					at $config(play_time) s, index $config(play_index)\
					in [file tail $config(play_file)]."
				set config(play_index) [expr $config(play_index) + $info(buffer_size)]
				lwdaq_data_manipulate $info(buffer_image) clear
				lwdaq_data_manipulate $info(buffer_image) write 0 $data
				set info(buffer_size) $num_messages_read
				set info(standing_values) ""

				if {$config(show_messages) && $config(verbose)} {
					Neuroplayer_print [lwdaq_receiver $info(buffer_image) \
						"-payload $info(player_payload) -size $info(data_size)\
							print 0 $config(show_messages)"]
				}

				LWDAQ_post Neuroplayer_play
				return ""
			}

			lwdaq_data_manipulate $info(buffer_image) write \
				[expr $info(buffer_size) * $message_length] $data
			set info(buffer_size) [expr $info(buffer_size) + $num_messages_read]
			set clocks [lwdaq_receiver $info(buffer_image) \
				"-payload $info(player_payload) -size $info(buffer_size)\
					clocks 0 $play_num_clocks"]
			scan $clocks %d%d%d%d%d num_buff_errors \
				num_clocks num_messages start_index end_index
		} else {
			set end_of_file 1
		}
	}

	# The file ends without supplying us with enough data for the playback
	# interval. We try to find the next file and continue. Otherwise we wait.
	if {$end_of_file} {
		# We are at the end of the file, so write baselines to metadata if
		# instructed by the user.
		if {$config(bp_autowrite)} {
			Neuroplayer_baselines_write $config(bp_name)
		}

		# Stop now if play_stop_at_end is set. We don't have enough data
		# to display a full interval.
		if {$config(play_stop_at_end)} {
			Neuroplayer_notice "Idle"
			set info(play_state) "Idle"
			return ""
		}

		# We find the current file in the sorted list of NDF files and switch to
		# the next file if one is available. If there is no later file, we post
		# Neuroplayer_play again and wait for more data or a new archive to
		# appear.
		set fl [LWDAQ_find_files $config(play_dir) "*.ndf"]
		set fl [LWDAQ_sort_files $fl]
		set i [lsearch $fl $config(play_file)]
		if {$i < 0} {
			Neuroplayer_print "ERROR: Cannot find current play file\
				\"[file tail $config(play_file)]\" in playback directory tree."
			Neuroplayer_notice "Idle"
			set info(play_state) "Idle"
			return ""
		}

		# We see if there is a later file in the directory tree. If so, we
		# switch to the later file. Otherwise, we post Neuroplayer_play again
		# to wait for a new file or more data. Our clock update routine gets
		# the archive start time from the ten-digit UNIX timestamp just before
		# the file extension. Without the timestamp, the start time is zero.
		set file_name [lindex $fl [expr $i + 1]]
		if {$file_name != ""} {
			Neuroplayer_print "Playback switching to $file_name."
			set config(play_file) $file_name
			set info(play_file_tail) [file tail $file_name]
			set config(play_time) 0.0
			set info(play_time_copy) $config(play_time)
			set old_end_time [Neuroplayer_clock_convert $info(play_datetime)]
			Neuroplayer_clock_update
			set new_start_time [Neuroplayer_clock_convert $info(start_datetime)]
			set time_gap [expr $new_start_time - $old_end_time]
			if {$time_gap > $info(play_interval_copy)} {
				Neuroplayer_print "WARNING: Jumping $time_gap s from\
					[Neuroplayer_clock_convert $old_end_time] to\
					[Neuroplayer_clock_convert $new_start_time]\
					when switching to [file tail $file_name]."
			}
			Neuroplayer_notice "Idle"
			LWDAQ_post Neuroplayer_play
			return ""
		} else {
			# This is the case where we don't yet have $play_num_clocks and we
			# have no later file to switch to. This case arises during live
			# play-back, when the player is trying to read more data out of the
			# file that is being written to by the recorder. We report the
			# wait only when we first enter it, with or without graphics.
			if {$info(play_activity) != "Wait"} {
				Neuroplayer_print "Have $num_clocks clocks, need $play_num_clocks.\
					Waiting for next archive to be recorded." verbose
				Neuroplayer_notice "Wait"
			}
			LWDAQ_post Neuroplayer_play
			return ""
		}
	}

	# We expect the buffer to contain at least the number of clocks required for
	# this interval. If it does not, we issue a warning and continue processing
	# the available data.
	if {$num_clocks < $play_num_clocks} {
		Neuroplayer_print "WARNING: Internal error, num_clocks < play_num_clocks."
	}

	# We have enough data to proceed with the interval.
	if {$info(play_state) == "Play"} {
		Neuroplayer_notice "Play"
	} else {
		Neuroplayer_notice "Busy"
	}

	# By this point, start_index and end_index should be the indices within the
	# buffer image of the first clock message in the current playback interval
	# and the first clock message in the next playback interval. It is possible,
	# however, for the buffer to contain the current interval and no additional
	# clock messages, so our end_index is now -1. If the index is -1, we set it
	# to the number of messages.
	if {$end_index < 0} {
		set end_index $num_messages
	}

	# We transfer this interval's data from the buffer image into our data
	# image, which we will use for analysis and reconstruction. The transfer
	# involves copying the interval data from the buffer image and deleting it
	# from the buffer image.
	set start_addr [expr $start_index * $message_length]
	set end_addr [expr $end_index * $message_length]
	set data [lwdaq_data_manipulate $info(buffer_image) read \
		$start_addr [expr $end_addr - $start_addr]]
	lwdaq_data_manipulate $info(data_image) clear
	lwdaq_data_manipulate $info(data_image) write 0 $data
	set info(data_size) [expr [string length $data] / $message_length]
	lwdaq_data_manipulate $info(buffer_image) shift $end_addr
	set info(buffer_size) [expr $info(buffer_size) - $end_index]

	# Purge duplicate messages from the image data if we want to. We change the
	# size of the data to the size of the purged data. Note that purging should
	# have no affect upon subsequent analysis. We include the purge option here
	# for diagnostic purposes.
	if {$config(purge_duplicates)} {
		set info(data_size) [lwdaq_receiver $info(data_image) \
			"-payload $info(player_payload) -size $info(data_size) purge"]
	}

	# We count the number of clocks and determine the index, within the
	# interval data, of the first and last clocks. We use these indices to
	# obtain the value of the first and last clocks as well. In the process
	# we get a count of errors in the data block. Note that the last clock
	# in the interval is not the one that marks the beginning of the next
	# interval, but the one before that, which we obtain with the index -1.
	# We set the num_errors variable so it contains the number of clock
	# message errors in the interval data.
	set clocks [lwdaq_receiver $info(data_image) \
		"-payload $info(player_payload) -size $info(data_size)\
			clocks 0 -1"]
	scan $clocks %d%d%d%d%d num_errors num_clocks num_messages first_index last_index
	set indices [lwdaq_receiver $info(data_image) \
		"-payload $info(player_payload) -size $info(data_size)\
			get $first_index $last_index"]
	set first_clock [lindex $indices 1]
	set last_clock [lindex $indices 4]

	# We check for a gap or discontinuity between the end of the previous
	# interval and the start of this one. If we find one, we issue a warning and
	# calculate the duration of the initial skip.
	if {([expr $first_clock - $info(play_previous_clock)] != 1) \
			&& (($info(play_previous_clock) != $info(max_sample)) \
					|| ($first_clock != 0)) \
			&& ($info(play_previous_clock) != -1)} {
		set initial_skip [expr ($first_clock - $info(play_previous_clock)) \
			/ $info(clocks_per_second) ]
		if {$initial_skip <= 0} {
			set initial_skip [expr $initial_skip + \
				1.0 * ($info(max_sample)+1) / $info(clocks_per_second) ]
		}
		Neuroplayer_print "WARNING: Loss of at least $initial_skip s\
			at $config(play_time) s in [file tail $config(play_file)]."
	} else {
		set initial_skip 0.0
	}

	# We determine the time span represented by the clock messages in this
	# interval. If clock errors occurred, we calculate the span from the first
	# and last clock values and extend it to at least the selected playback
	# interval.
	set display_span $info(play_interval_copy)
	if {$num_errors > 0} {
		set display_span [expr 1.0 * \
			($last_clock - $first_clock + 1) / \
			$info(clocks_per_second)]
		while {$display_span < $info(play_interval_copy)} {
			set display_span [expr $display_span + \
				1.0 * ($info(max_sample) + 1) / $info(clocks_per_second)]
		}
	}

	# We report upon the number of errors within this interval, as provided
	# by the lwdaq_receiver routine.
	if {$num_errors > 0} {
		Neuroplayer_print "WARNING: Encountered $num_errors errors\
			in [file tail $config(play_file)] between $config(play_time) s and\
			[expr $config(play_time) + $info(play_interval_copy)] s."
	}

	# If the time span is greater than the play interval, the interval contains
	# some kind of corruption. In verbose mode, we inform the user.
	if {$display_span > $info(play_interval_copy)} {
		Neuroplayer_print "Missing\
			[format %.2f [expr $display_span - $info(play_interval_copy)]] s\
			after $config(play_time) s,\
			display spans [format %.2f $display_span] s." verbose
	}

	# We show the raw message data in the text window if the user wants to see
	# it in verbose mode, or if we have encountered an error in verbose mode.
	if {($config(show_messages) || ($num_errors > 0)) && $config(verbose)} {
		set report [lwdaq_receiver $info(data_image) \
			"-payload $info(player_payload) -size $info(data_size)\
				print 0 1"]
		if {[regexp {index=([0-9]*) } $report match index]} {
			if {$config(show_messages) > $info(min_show_messages)} {
				set extent [expr $config(show_messages)/2]
			} else {
				set extent [expr $info(min_show_messages)/2]
			}
			set lo_index [expr $index - $extent]
			if {$lo_index < 0} {set lo_index 0}
			set hi_index [expr $index + $extent]
			if {$hi_index < $lo_index + 2*$extent} \
				{set hi_index [expr $lo_index + 2*$extent]}
			Neuroplayer_print [lwdaq_receiver $info(data_image) \
				"-payload $info(player_payload) -size $info(data_size)\
					print $lo_index $hi_index"]
		} else {
			Neuroplayer_print [lwdaq_receiver $info(data_image) \
				"-payload $info(player_payload) -size $info(data_size)\
					print 0 $config(show_messages)"]
		}
	}

	# If verbose, let the user know how many messages are included in this
	# interval. The total includes null messages, if corruption has introduced
	# them into the interval. The number of clocks should be equal to the
	# interval length multiplied by the clock frequency, but in case of
	# errors in playback, we print the number we are actually using.
	Neuroplayer_print "Interval $config(play_time) s to\
		[expr $config(play_time)+$info(play_interval_copy)] s,\
		using $num_messages messages, including $num_clocks clocks." verbose

	# Prepare both images for the processor, even when their displays are
	# disabled. Leave the previous interval on the screen until we finish.
	set info(signal) "0 0"
	set info(values) "0"
	set info(spectrum) "0 0"
	Neuroplayer_fresh_vt
	Neuroplayer_fresh_af
	if {$info(gui)} {LWDAQ_support}

	# Clear the Neurotracker graphs.
	Neurotracker_fresh_graphs

	# Get a list of the active signal channels and message counts. The list
	# includes any channel in which we have a minimum activity, as specified by
	# the activity threshold. The list takes the form of a space-delimited
	# string of channel numbers and message counts. The list will not include
	# auxiliary or system messages.
	set min_activity [expr $config(activity_threshold) * $info(play_interval_copy)]
	set all_signal_channels [lwdaq_receiver $info(data_image) \
		"-payload $info(player_payload)\
		-size $info(data_size)\
		-activity $min_activity\
		 list"]

	# We make a list of the active channels, in which channel numbers and numbers
	# of samples are separated by colons as in 4:256 for channel four with two
	# hundred and fifty six samples in the interval.
	if {![LWDAQ_is_error_result $all_signal_channels]} {
		for {set id $info(min_id)} {$id <= $info(max_id)} {incr id} {
			set info(qty_$id) 0
		}
		set info(active_channels) ""
		foreach {id qty} $all_signal_channels {
			set info(qty_$id) $qty
			if {$qty > $config(activity_threshold) * $info(play_interval_copy)} {
				if {($id >= $info(min_id)) && ($id <= $info(max_id))} {
					lappend info(active_channels) "$id:$qty"
				}
			}
		}
	} else {
		Neuroplayer_print $all_signal_channels
		set info(active_channels) ""
		set all_signal_channels ""
	}

	# We select all active channels or all channels specified by the channel
	# selector string directly. The selected_channels elements either take the
	# form of "id:sps" or just "id", where "sps" is the nominal sample rate of
	# the channel, as specified by the use. The active_channels elements are
	# "id:qty", where qty is the actual number of samples received, as opposed
	# to the nominal sample rate.
	if {[string trim $config(channel_selector)] == "*"} {
		set selected_channels ""
		foreach code $info(active_channels) {
			set id [lindex [split $code :] 0]
			lappend selected_channels $id
		}
	} else {
		set selected_channels $config(channel_selector)
	}

	# Some active channels may be ignored by a user-specified channel list. We
	# will determine quality of reception for these now, before moving on to
	# processing the selected channels. We pass a status-only flag to the signal
	# procedure, which causes it to return before performing any reconstruction.
	foreach code $info(active_channels) {
		set id [lindex [split $code :] 0]
		if {([lsearch $selected_channels "$id"] < 0) \
				&& ([lsearch $selected_channels "$id\:*"] < 0)} {
			Neuroplayer_signal $id 1
		}
	}

	# If the activity or calibration panels are open, we set the status of
	# previously active channels displayed in these panels to "Off" when they
	# are no longer active.
	if {[winfo exists $info(window)\.activity]} {
		foreach id $info(activity_selected) {
			if {[set info(status_$id)] != "None"} {
				if {[lsearch $info(active_channels) "$id\:*"] < 0} {
					set info(status_$id) "Off"
				}
			}
		}
	}
	if {[winfo exists $info(window)\.baselines]} {
		foreach id $info(calibration_selected) {
			if {[set info(status_$id)] != "None"} {
				if {[lsearch $info(active_channels) "$id\:*"] < 0} {
					set info(status_$id) "Off"
				}
			}
		}
	}

	# We look for new messages in the auxiliary channels.
	set new_aux_messages [lwdaq_receiver $info(data_image) \
		"-payload $info(player_payload) -size $info(data_size) auxiliary"]

	# We are going to calculate a timestamp for each auxiliary message. The
	# timestamps allow us to detect pairs of auxiliary messages transmitted one
	# immediately following the other, as when an implant transmits a metadata
	# and confirmation message. The timestamps also allow us to use timing as a
	# form of addressing for slow data transmissions, although we have not yet
	# implemented this scheme in any existing device. To obtain an absolute
	# timestamp for each auxiliary message, we start by extracting the time of
	# the first clock message in the current data image. This time is a
	# sixteen-bit value that has counted the number of 256-tick periods since
	# the data receiver clock was last reset, wrapping around to zero every time
	# it overflows.
	scan [lwdaq_receiver $info(data_image) \
		"-payload $info(player_payload) get $first_index"] %d%d%d cid bts fvn

	# We create a new list of auxiliary messages. We clear the old list. We
	# assume that any tool that uses the Neuroplayer's auxiliary message list
	# will have had the opportunity to do so between executions of this playback
	# procedure. These tools should use the auxiliary list each in the following
	# way: they store the list in a previous list string and compare the latest
	# list with the stored list. They act on the list only if the stored list is
	# not equal to the new list. To construct the new list, we take each new
	# auxiliary message and break it up into three parts. The first part is a
	# four-bit ID, which is the primary channel number of the device producing
	# the auxiliary message. The second part is a four-bit field address. The
	# third is eight bits of data. These sixteen bits are the contents of the
	# auxiliary message. We add a fourth number, which is the timestamp of
	# message reception. We give the timestamp modulo 65536, which gives us
	# sufficient precision to detect any time-based address encoding of
	# auxiliary data. These four numbers make one entry in the auxiliary message
	# list, so we append them to the existing list. If the four-bit ID is zero
	# or fifteen, this is a bad message, so we don't store it.
	set info(aux_messages) ""
	foreach {cn mt md} $new_aux_messages {
		set id [expr ($md / 4096)]
		if {($id == $info(set_size) - 1) || ($id == 0)} {continue}
		set id [expr (($cn / $info(set_size)) * $info(set_size)) + $id]
		set fa [expr ($md / 256) % 16]
		set d [expr $md % 256]
		set ts  [expr ($mt + $bts * 256) % (65536)]
		lappend info(aux_messages) "$id $fa $d $ts"
		Neuroplayer_print "Aux: id=$id=0x[format %02X $id]\
			addr=$fa=0x[format %02X $fa]\
			data=$d=0x[format %02X $d]\
			time=$ts" verbose
	}

	# We read the processor script from disk. We replace "Neuroarchiver" with
	# "Neuroplayer" for backward compatibility with old processors, prior to the
	# partition of the Neuroarchiver into two parts, player and recorder.
	set result ""
	set en_proc $config(enable_processing)
	if {$en_proc} {
		if {![file exists $config(processor_file)]} {
			set result "ERROR: Processor script $config(processor_file) does not exist."
		} else {
			set info(processor_file_tail) [file tail $config(processor_file)]
			set f [open $config(processor_file) r]
			set info(processor_script) [read $f]
			close $f
			set info(processor_script) [regsub -all Neuroarchiver \
				$info(processor_script) Neuroplayer]
		}
	}

	# We apply processing to each channel for this interval, plot the signal,
	# and plot the spectrum, as enabled by the user. We run the processor
	# script, provided it is enabled, and after that we export the signal, if
	# the exporter is running.
	set info(play_time_copy) $config(play_time)
	set info(classifier_results) [list]
	foreach info(channel_code) $selected_channels {
		set info(channel_num) [lindex [split $info(channel_code) :] 0]
		if {![string is integer -strict $info(channel_num)] \
				|| ($info(channel_num) < $info(clock_id)) \
				|| ($info(channel_num) > $info(max_id))} {
			set result "ERROR: Invalid channel number \"$info(channel_num)\"."
			set info(play_state) "Stop"
			break
		}

		set info(signal) [Neuroplayer_signal]
		set info(values) [Neuroplayer_values]
		set original_signal $info(signal)
		set plot_original_signal 1

		if {$config(enable_af) || $config(af_calculate)} {
			set info(spectrum) [Neuroplayer_spectrum]
		}
		if {$config(enable_af)} {
			Neuroplayer_plot_spectrum
		}

		if {$config(alt_calculate) || [winfo exists $info(tracker_window)]} {
			Neurotracker_extract
			set info(tracker_slices) [lrange $info(track_$info(channel_num)) 1 end]
		} else {
			set info(tracker_slices) [list "0 0 0 0 0 0 0"]
		}
		if {[winfo exists $info(tracker_window)]} {
			Neurotracker_plot
		}

		if {![LWDAQ_is_error_result $result] && $en_proc} {
			if {[catch {eval $info(processor_script)} error_result]} {
				set result "ERROR: In $info(processor_file_tail)\
					for channel $info(channel_num),\
					$error_result"
				if {[regexp -nocase {ABORTING} $error_result]} {
					set info(play_state) "Stop"
					break
				}
			}
		}

		# A processor can plot a filtered signal and set plot_original_signal
		# to zero to suppress the original trace for this channel alone.
		if {$config(enable_vt) && $plot_original_signal} {
			Neuroplayer_plot_signal "" $original_signal
		}

		if {$info(export_state) == "Play"} {
			Neuroexporter_export "Play"
			if {$info(play_state) == "Stop"} {break}
		}
		LWDAQ_support
	}

	# We check the processing result for errors, report it, and write it
	# to the characteristics file if requested. Reprocessing continues even
	# when the Neuroclassifier window is closed.
	if {$result != ""} {
		if {![LWDAQ_is_error_result $result]} {
			set result "[file tail $config(play_file)] $info(play_time_copy) $result"
		}
		if {[LWDAQ_is_error_result $result] \
			|| [regexp {^WARNING: } $result] \
			|| !$config(quiet_processing)} {
			Neuroplayer_print $result
		}
		if {$config(save_processing)} {
			set cfn [file root [file tail $config(play_file)]]_[\
				regsub {\.tcl} [file tail $config(processor_file)] .txt]
			set cfn [file join [file dirname $config(processor_file)] $cfn]
			if {[catch {
				if {$info(player_buffer) != ""} {
					set data_backlog 1
				} else {
					set data_backlog 0
				}
				append info(player_buffer) "$result\n"
				LWDAQ_print -nonewline $cfn $info(player_buffer)
				set info(player_buffer) ""
				if {$data_backlog} {
					Neuroplayer_print "WARNING: Wrote buffered characteristics to\
						[file tail $cfn] after previous write failure."
				}
			} error_result]} {
				if {!$data_backlog} {
					Neuroplayer_print "WARNING: Could not write to [file tail $cfn],\
						permission denied, buffering characteristics."
				}
			}
		}

		# If the interval processor has returned a valid result and the
		# Neuroclassifier is active, we pass the result to the Neuroclassifier
		# for processing. During ordinary playback, the Neuroclassifier
		# identifies the event type for each channel and executes the event
		# handler if enabled. During reprocessing, the Neuroclassifier updates
		# the baseline power and metrics of existing library events without
		# classifying the intervals or executing the event handler.
		#
		# At the beginning of this execution of Neuroplayer_play, we recorded in
		# reprocess_step whether we were reprocessing a library event. In the
		# meantime, the user may have pressed Stop during a call to
		# LWDAQ_support, in which case the Neuroclassifier will no longer be in
		# the Reprocess state. If we were to pass the result to the
		# Neuroclassifier now, it would treat the interval as one of ordinary
		# playback and could execute the event handler. We therefore proceed
		# only if this step began as ordinary playback or if reprocessing is
		# still in progress.
		if {![LWDAQ_is_error_result $result] \
				&& [Neuroclassifier_active] \
				&& (!$reprocess_step || ($info(classifier_state) == "Reprocess"))} {
			set info(classifier_results) [Neuroclassifier_processing $result]
		}
	} else {
		if {$config(save_processing) && !$config(enable_processing)} {
			Neuroplayer_print "WARNING: Processing is disabled, so will not be saved."
		}
	}

	# We are done reconstructing and processing the interval, and have only plotting
	# and video playback remaining. We set the player notice to Idle so that, during
	# rapid playback, it will flash to show progress. We do not change the state of
	# the player do Idle, only the notification label.
	Neuroplayer_notice "Idle"

	# Draw each enabled display. When we disable a display, remove any
	# processor plots and draw the empty grid once.
	if {$config(enable_vt)} {
		Neuroplayer_draw_vt
		set info(vt_clear) 0
	} elseif {!$info(vt_clear)} {
		Neuroplayer_fresh_vt
		Neuroplayer_draw_vt
		set info(vt_clear) 1
	}
	if {$config(enable_af)} {
		Neuroplayer_draw_af
		set info(af_clear) 0
	} elseif {!$info(af_clear)} {
		Neuroplayer_fresh_af
		Neuroplayer_draw_af
		set info(af_clear) 1
	}
	Neurotracker_draw_graphs
	Neuroplayer_overview_cursor

	# Play any video that needs to be played, specifying the current play time as a
	# Unix time, and the current interval length.
	if {$config(video_enable)} {
		Neuroplayer_video_play \
			[Neuroplayer_clock_convert $info(play_datetime)] \
			$info(play_interval_copy)
	}

	# We set the new previous clock to the last clock of this interval.
	set info(play_previous_clock) $last_clock

	# Our new play index will be the previous index plus the end index of the
	# interval we just played.
	set config(play_index) [expr $config(play_index) + $end_index]

		# The new play time is the start time of the interval just processed
		# plus its length, regardless of any errors in the data.
	set config(play_time) [Neuroplayer_play_time_format \
		[expr $info(play_time_copy) + $info(play_interval_copy)]]
	set info(play_time_saved) $config(play_time)

	# We update the time values of the Clock Panel and format the play time in
	# the Player window.
	Neuroplayer_clock_update

	# Post another execution of this routine to the queue, or terminate.
	if {$info(play_state) == "Play"} {
		LWDAQ_post Neuroplayer_play
	} else {
   		Neuroplayer_notice "Idle"
		set info(play_state) "Idle"
	}

	# Return the result of processing, if any.
	return $result
}

#
# Neuroplayer_jump displays an event. We can pass the event directly to the
# routine, or we can pass a keyword that directs the routine to select an event
# from an event list, or to move to the archive preceeding or following the
# current playback archive. An event list is a file on disk. Each line in such a
# file must itself be an event. An event is a list of values. The first two
# elements in the list give the location of the event. The location can be
# specified with a file name and an file time in seconds from the file start, or
# as an absolute date-time string and an offset in seconds from that time. The
# third element in the list is a selection string, which lists the channel
# numbers involved in the event. If the selection string is a list of numbers,
# the jump routine sets the Player's select string to the event selection
# string. If the selection string is "*", the Player's channel select string
# will be set to "*" and all channels will be selected after the jump. If the
# string is "?", the Player's channel select string will be left unchanged. We
# can suppress the alteration of the Player's select string by setting the
# Neuroplayer configuration parameter "isolate_events" to 0. If, instead of an
# event string composed of event elements, we pass one of the keywords "Back",
# "Go", "Step", "Hop", "Play", or "Stop" the routine will read the current event
# list from disk and select one of its events for display, just as if this event
# were passed to the jump routine. The Back, Go, and Step keywords instruct the
# jump routine to decrement, leave unaltered, or increment the Neuroplayer's
# event_index. The Hop keyword instructs the jump routine to select an event at
# random from the list, by setting the event_index to a random number between
# one and the event list length. We use the Hop instruction to move at random in
# large event lists to perform random sampling for confirmation of effective
# event classification. The Play instruction causes the Neuroplayer to move
# through the event list, displaying each event as fast as it can. The Stop
# instruction stops the Play instruction but does nothing else. The jump routine
# will set the baseline powers in preparation for display and processing,
# according to the jump_strategy parameter. If this is "local" we use the
# current baseline powers, if "read" we read them from the archive metadata
# using the baseline power name in the Baselines Panel. If it is "event" we
# assume the fourth element in the event list is a keyword describing the event
# and the fifth element is the baseline power we should apply to the selected
# channels. Another option is "verbose", which if set to zero, suppresses the
# event description printout in the Neuroplayer text window. The "Next_NDF",
# "Current_NDF", "Previous_NDF" keywords jump to the start of the next, current,
# or previous NDF files in the alphabetical list of archives in the playback
# directory tree.
#
proc Neuroplayer_jump {{event ""} {verbose 1}} {
	upvar #0 Neuroplayer_info info
	upvar #0 Neuroplayer_config config

	# If the event is anything other than the Play instruction,
	# we clear every pending Neuroplayer_jump event in the
	# LWDAQ event queue so that this event will stop all jump
	# activity when it completes.
	if {$event != "Play"} {
		LWDAQ_queue_clear "Neuroplayer_jump*"
	}

	# Restore the Idle notice on Stop and show Busy during a jump.
	if {($event == "Stop") } {
		Neuroplayer_notice "Idle"
		return ""
	} else {
		Neuroplayer_notice "Busy"
	}

	# In order to jump to the next or preceeding file, we must obtain
	# a list of NDFs in the playback directory tree, so as to identify
	# the next or preceeding file.
	if {[lsearch "Next_NDF Current_NDF Previous_NDF" $event] >= 0} {
		# We obtain a list of all NDF files in the play_dir directory tree. We
		# sort ehe list in increasing order, find the play file in the list and
		# select either the next, current, or previous file as our next play
		# file.
		set fl [LWDAQ_find_files $config(play_dir) "*.ndf"]
		set fl [LWDAQ_sort_files $fl]
		set index [lsearch $fl $config(play_file)]
		if {$index < 0} {
			set error_message "ERROR: Cannot find current play file\
				in playback directory tree."
			Neuroplayer_print $error_message
			Neuroplayer_notice "Idle"
			return $error_message
		}

		# We see if there is a next or previous file in the directory tree.
		if {$event == "Next_NDF"} {set file_name [lindex $fl [expr $index + 1]]}
		if {$event == "Previous_NDF"} {set file_name [lindex $fl [expr $index - 1]]}
		if {$event == "Current_NDF"} {set file_name [lindex $fl [expr $index]]}
		if {$file_name == ""} {
			set error_message "ERROR: Cannot find \"$event\" in playback directory tree."
			Neuroplayer_print $error_message
			Neuroplayer_notice "Idle"
			return $error_message
		}

			# We compose an event for the new NDF file, with a play time
			# of zero, no channel selection, and the navigation keyword.
		set event "[file tail $file_name] 0.0 ? $event"
		Neuroplayer_print "Playback switching to $file_name."
	}

	# The repeat flag will be set by the Play event keyword. Otherwise
	# it's going to stay zero and we'll use the flag to control subsequent
	# play-related actions.
	set repeat 0

	# If the event is an event list action keyword, we read in the
	# event file, adjust the event index and pick the event_index'th
	# event in the file, with event one being the first.
	if {[lsearch "Back Go Step Hop Play Stop" $event] >= 0} {
		if {![file exists $config(event_file)]} {
			set error_message "ERROR: Cannot find \"[file tail $config(event_file)]\"."
			Neuroplayer_print $error_message
			Neuroplayer_notice "Idle"
			return $error_message
		}

		set f [open $config(event_file) r]
		set event_list [split [string trim [read $f]] \n]
		close $f

		if {[llength $event_list] < 1} {
			set error_message "ERROR: Empty event list."
			Neuroplayer_print error_message
			Neuroplayer_notice "Idle"
			return $error_message
		}

		set info(num_events) [llength $event_list]

		switch $event {
			"Back" {incr config(event_index) -1}
			"Step" {incr config(event_index) +1}
			"Hop"  {set config(event_index) [expr round(rand()*$info(num_events))]}
			"Step" {incr config(event_index) +1}
			"Play" {
				incr config(event_index) +1
				set repeat 1
			}
		}

		if {$config(event_index) < 1} {
			set config(event_index) 1
		}
		if {$config(event_index) >= $info(num_events)} {
			set config(event_index) $info(num_events)
			set repeat 0
		}

		set event [lindex $event_list [expr $config(event_index)-1]]
	}

	# If the event contains an archive name and a play time, we try to find
	# the archive in the playback directory tree, and jump to the specified
	# time within that archive.
	if {([string match -nocase *.ndf [lindex $event 0]]) \
			&& ([string is double [lindex $event 1]])} {

		# Try to find the event file in the playback directory tree.
		set fl [LWDAQ_find_files $config(play_dir) *.ndf]
		set pft [lindex $event 0]
		set index [lsearch $fl "*[lindex $event 0]"]
		if {$index < 0} {
			set error_message "ERROR: Cannot find $pft in $config(play_dir)."
			Neuroplayer_print $error_message
			Neuroplayer_notice "Idle"
			return $error_message
		}
		set pf [lindex $fl $index]
		if {[catch {LWDAQ_ndf_data_check $pf} error_message]} {
			set error_message "ERROR: Checking archive, $error_message."
			Neuroplayer_print $error_message
			Neuroplayer_notice "Idle"
			return $error_message
		}

		# Set the play file and play time to match this event.
		set config(play_file) $pf
		set info(play_file_tail) [file tail $pf]
		set config(play_time) [Neuroplayer_play_time_format \
		  [expr [lindex $event 1] + $config(jump_offset)]]

	# If the event contains an absolute time, in the form of a UNIX timestamp,
	# we find the archive with start time closest before the absolute time, and
	# see if we can jump to the correct absolute time within this archive.
	} elseif {([regexp {^[0-9]{10}$} [lindex $event 0] datetime]) \
			&& ([string is double [lindex $event 1]])} {

		# Our desired time is the clock time plus an offset in the
		# second event parameter. We add whole seconds of this offset
		# to the absolute time, leaving only the fractional time in
		# the offset.
		set offset [expr fmod([lindex $event 1],1.0)]
		set datetime [expr round($datetime + [lindex $event 1] - $offset)]

		# Make a list of all NDF files in the directory tree and sort them.
		set fl [LWDAQ_find_files $config(play_dir) *.ndf]
		set fl [LWDAQ_sort_files $fl]
		set pf ""
		set atime 0
		foreach fn $fl {
			if {[regexp {([0-9]{10})\.ndf$} [file tail $fn] match newtime]} {
				if {($newtime <= $datetime) && ($newtime > $atime)} {
					set pf $fn
					set atime $newtime
				}
			}
		}
		if {$pf == ""} {
			set error_message "ERROR: Cannot find time\
				\"[Neuroplayer_clock_convert $datetime]\"\
				in playback directory tree."
			Neuroplayer_print $error_message
			Neuroplayer_notice "Idle"
			return $error_message
		}
		# Read the payload length from the archive to which we are jumping
		# so we can determine its duration.
		if {[catch {
			LWDAQ_ndf_data_check $pf
			set metadata [LWDAQ_ndf_string_read $pf]
			set payload [LWDAQ_xml_get_list $metadata "payload"]
			if {![string is integer -strict $payload]} {set payload 0}
			set alen [Neuroplayer_end_time $pf $payload]
		} error_message]} {
			set error_message "ERROR: Checking archive, $error_message."
			Neuroplayer_print $error_message
			Neuroplayer_notice "Idle"
			return $error_message
		}

		# Check that the archive contains the entire interval we are about
		# to play. We use the interval length now selected by the user.
		if {$alen + $atime < $datetime + $offset + $config(play_interval)} {
			set error_message "ERROR: Cannot find\
				\"[Neuroplayer_clock_convert $datetime]\"\
				in $config(play_dir)."
			Neuroplayer_print $error_message
			Neuroplayer_notice "Idle"
			return $error_message
		}

		# Set the play file and play time to match this event.
		set config(play_file) $pf
		set info(play_file_tail) [file tail $pf]
		set config(play_time) [Neuroplayer_play_time_format \
			[expr $datetime + $offset - $atime] ]
	} else {
		set error_message "ERROR: Invalid event \"[string range $event 0 60]\"."
		Neuroplayer_print $error_message
		Neuroplayer_notice "Idle"
		return $error_message
	}

	# If event isolation is turned on, we adjust the Player's channel
	# select string according to the event's channel select string.
	if {$config(isolate_events)} {
		set cs [lindex $event 2]
		if {$cs != "?"} {
			set config(channel_selector) $cs
		}
	}

	# Display the event in the text window with a jump button.
	if {$verbose} {Neuroplayer_print_event $event}

	# Set up the baseline powers according to the jump configuration in the
	# Baselines Panel. If we are supposed to use the baseline calibration in
	# the event description, we try to extract one baseline for each channel
	# listed in event.
	switch $config(jump_strategy) {
		"read" {
			Neuroplayer_baselines_read $config(bp_name)
		}
		"event" {
			set index 0
			foreach id [lindex $event 2] {
				set bp [lindex $event 4 $index]
				if {[string is double -strict $bp]} {set info(bp_$id) $bp}
				incr index
			}
		}
		default {
		# In all other cases we do nothing, and use the current baseline power.
		}
	}

	# We execute the jump in the command routine.
	Neuroplayer_command "Step"

	# If we are playing through the event list, post another jump.
	if {$repeat} {
		LWDAQ_post [list Neuroplayer_jump "Play"]
	}

	# We return the event.
	return $event
}

#
# Neuroplayer_video_download downloads the Videoarchiver zip archive with the
# help of a web browser.
#
proc Neuroplayer_video_download {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	set result [LWDAQ_url_open $info(video_library_archive)]
	if {[LWDAQ_is_error_result $result]} {
		LWDAQ_print $info(text) $result
	}
	return ""
}

#
# Neuroplayer_video_suggest prints instructions for installing ffmpeg. With
# graphics, we can click on the download link in the Neuroplayer text window.
# Without graphics, we print the URL of the Videoarchiver zip archive.
#
proc Neuroplayer_video_suggest {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	LWDAQ_print $info(text) ""
	LWDAQ_print $info(text) "ERROR: Cannot find ffmpeg utility."
	if {[winfo exists $info(text)]} {
		LWDAQ_print $info(text) \
			"  Click below to download the Videoarchiver zip archive."
		$info(text) insert end "           "
		$info(text) insert end \
			"$info(video_library_archive)" "textbutton download"
		$info(text) tag bind download <Button> Neuroplayer_video_download
		$info(text) insert end "\n"
	} else {
		LWDAQ_print $info(text) "  Download the Videoarchiver zip archive from"
		LWDAQ_print $info(text) "           $info(video_library_archive)"
	}
	LWDAQ_print $info(text) {
After download, expand the zip archive. Move the entire Videoarchiver directory
into the same directory as your LWDAQ installation, so the LWDAQ and
Videoarchiver directories will be next to one another. You now have FFMpeg
installed for use by the Videoarchiver and Neuroplayer on Linux, MacOS, and
Windows.
	}
}

#
# Neuroplayer_video_info calls ffmpeg to determine the width, height, frame rate
# and duration of an existing video file. The frame rate is frames per second.
# The duration is in seconds. If the file does not exist, the routine returns "0
# 0 0 -1".
#
proc Neuroplayer_video_info {fn} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	if {![file exists $fn]} {return "0 0 0 -1"}

	catch {[exec $info(ffmpeg) -i [file normalize $fn]]} answer

	if {![regexp {Duration: ([0-9]*):([0-9]*):([0-9\.]*)} $answer match hr min sec]} {
		set duration -1
	} else {
		scan $hr %d hr
		scan $min %d min
		scan $sec %f sec
		set duration [expr $hr*3600+$min*60+$sec]
	}

	if {![regexp { ([0-9\.]+) fps,} $answer match framerate]} {
		set framerate 20
	}

	if {![regexp { ([1-9][0-9]+)x([1-9][0-9]+)} $answer match width height]} {
		set width 820
		set height 616
	}

	return [list $width $height $framerate $duration]
}

#
# Neuroplayer_video_close shuts down the video player, causing its window
# to close.
#
proc Neuroplayer_video_close {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	catch {puts $info(video_channel) "videoplayer stop"}
	catch {puts $info(video_channel) "exit"}
	catch {close $info(video_channel)}
	LWDAQ_process_stop $info(video_process)
	set info(video_channel) "none"
	set info(video_process) "0"
}

#
# Neuroplayer_video_watchdog monitors video playback. It checks to see if the
# Videoplayer still exists: the window may have been closed by the user. If the
# Videoplayer is closed, the watchdog makes sure its channel and process are
# closed and stopped, and clears the channel and process variables to show other
# Neuroplayer routines that there is no active Videoplayer running. If the video
# has finished playing, the watchdog restores the video state and the player's
# activity to Idle. If the user has issued a command, the watchdog will see
# the video state turn to Stop, to which it
# responds by sending a stop command to the Videoplayer. So long as the
# Videoplayer exists, the watchdog posts itself to the event queue and keeps
# working. As soon as the Videoplayer ceases to exist, the watchdog lets itself
# terminate.
#
proc Neuroplayer_video_watchdog {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	# If the video monitor should not be open, close it.
	if {![info exists config] \
		|| ($info(gui) && ![winfo exists $info(window)]) \
		|| !$config(video_enable)} {
		Neuroplayer_video_close
		Neuroplayer_notice "Idle"
		set info(video_state) "Idle"
		return ""
	}

	if {$info(video_state) == "Stop"} {

		# In response to a stop command, we stop playback, but carry on with our
		# watchdog. The Neuroplayer sets the video state to Stop whenever the user
		# issues a command, because any such command will conflict with continued
		# video playback.
		catch {puts $info(video_channel) "videoplayer stop"}
		Neuroplayer_notice "Idle"
		set info(video_state) "Idle"
		Neuroplayer_print "Video playback aborted by user command." verbose
		LWDAQ_post [list Neuroplayer_video_watchdog]
		return ""

	} elseif {$info(video_state) == "Play"} {

		if {[catch {

			# Check to see if the videoplayer still exists.
			if {![LWDAQ_process_exists $info(video_process)] \
				|| [catch {puts $info(video_channel) ""}]} {
				error "Videoplayer closed."
			}

			# Read any available answers from the Videoplayer. If we encounter an
			# error message, print it and generate an error. Otherwise try to extract
			# busy bit, file name, play time and frame count.
			set busy 1
			while {[gets $info(video_channel) message] > 0} {
				if {[LWDAQ_is_error_result $message]} {error $message}
				if {![regexp {busy=([0-1]+)} $message match busy]} {
					Neuroplayer_print "Videoplayer: $message" verbose
				}
				if {![regexp {file=.*?(V[0-9]{10}\.mp4)} $message match vf]} {
					set vf "V0000000000.mp4"
				}
				if {![regexp {play_time_s=([^ ]*)} $message match vtime]} {
					set vtime "0"
				}
				if {![regexp {frame_count=([^ ]*)} $message match fcnt]} {
					set fcnt "0"
				}
			}

			# Request status from the Videoplayer with a certain period. We don't want
			# to check too often, because doing so will distract the player from its
			# job. But we want to do so often enough that we do not delay starting play
			# of the next interval.
			if {[clock milliseconds]-$info(video_check_prev) > $info(video_check_ms)} {
				puts $info(video_channel) "videoplayer status"
				set info(video_check_prev) [clock milliseconds]
			}
		} error_message]} {

			# Force the Viodeoplayer to close. Terminate the watchdog.
			Neuroplayer_print "ERROR: $error_message Video playback aborted." verbose
			Neuroplayer_video_close
			Neuroplayer_notice "Idle"
			set info(video_state) "Idle"
			return ""
		}

		# If not busy, go to Idle state.
		if {!$busy} {
			Neuroplayer_print "Playback of $vf complete at video time $vtime s,\
				played $fcnt frames." verbose
			Neuroplayer_notice "Idle"
			set info(video_state) "Idle"
		}

		# Continue the watchdog process.
		LWDAQ_post Neuroplayer_video_watchdog
		return ""
	} else {

		# Continue the watchdog process.
		LWDAQ_post Neuroplayer_video_watchdog
		return ""
	}
}

#
# Neuroplayer_video_seek looks for a video file whose correct time span contains
# a particular datetime expressed in UNIX seconds, including fractional
# seconds. The "correct time span" is the time between a video's start time and
# the timestamp of the next video file in the video directory. The "correct
# length", clen, is this time span. If there is no next file, the correct length
# defaults to the video's duration rounded down to the nearest whole second. The
# datetime must be greater than or equal to the start of the correct time span,
# and less than the end of the correct time span. The routine calculates the
# "seek time", vseek, which is the time from the start of the correct time span
# of the video that corresponds to the specified datetime. It returns the video
# file name, vseek, vlen, clen, and the width, height, and framerate of the
# video. The routine uses a cache of recently-used video files to save time when
# searching for the correct file, because the search requires that we get the
# length of the video calculated by ffmpeg, and this calculation is
# time-consuming. If the video is not in the cache, we use the video directory
# as a source of video files.
#
proc Neuroplayer_video_seek {datetime} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info

	# Return an empty result if ffmpeg is not available.
	if {![file exists $info(ffmpeg)]} {
		return "none 0 0 0 0 0 0"
	}

	# Look in our video file cache to see if the start of the requested interval
	# is contained in a video we have already read from the video directory and
	# assessed previously.
	set vf ""
	foreach entry $info(video_cache) {
		set fn [lindex $entry 0]
		scan [lrange $entry 1 end] %d%f%f%d%d%f vtime vlen clen width height framerate
		if {($vtime <= $datetime) && ($vtime + $clen > $datetime)} {
			set vf $fn
			break
		}
	}

	# If we have not found a file that includes the start of the requested
	# interval, look for one in the file system.
	if {$vf == ""} {

		# Make a list of video files in the camera directory and sort them
		# in chronological order.
		set fl [LWDAQ_find_files $config(video_dir) V??????????.mp4]
		set fl [LWDAQ_sort_files $fl]

		# Find the newest file that begins before or at the start of our
		# interval. Determine the start time of the next file in the list.
		set vtime 0
		set ntime 0
		foreach fn $fl {
			if {[regexp {([0-9]{10})\.mp4$} [file tail $fn] match newtime]} {
				if {($newtime <= $datetime)} {
					set vf $fn
					set vtime $newtime
				} else {
					set ntime $newtime
					break
				}
			}
		}

		# If we still have no file return null values.
		if {$vf == ""} {return "none 0 0 0 0 0 0"}

		# Calculate the actual video file length.
		set vfi [Neuroplayer_video_info $vf]
		scan $vfi %d%d%f%f width height framerate vlen

		# Calculate the length of time between the start of this video file and
		# the start of the next video file, if one exists. We call this length
		# the "correct length" of the video. If there is no subsequent file, set
		# set the correct length equal to the actual length of the file, dropped
		# to the nearest whole second. Thus clen will always be a whole number
		# of seconds, which is consistent with the whole number of seconds provide
		# by the timestamps in the file names.
		if {$ntime > 0} {
			set clen [format %.0f [expr $ntime - $vtime]]
		} else {
			set clen [format %.0f [expr floor($vlen)]]
		}

		# If the correct span of the video does not contain our requested
		# video time, we have failed to find a file.
		if {$vtime + $clen <= $datetime} {return "none 0 0 0 0 0 0"}

		# Add the video to our cache.
		lappend info(video_cache) [list $vf $vtime $vlen $clen $width $height $framerate]
		if {[llength $info(video_cache)] > $info(max_video_files)} {
			set info(video_cache) [lrange $info(video_cache) 10 end]
		}
	}

	# We calculate the time within the video recording that corresponds to the
	# sought-after moment in the signal recording.
	set vseek [format %.2f [expr $datetime - $vtime]]
	if {$vseek < 0} {set vseek 0.00}

	# Return the file name, seek position, and file length.
	return [list $vf $vseek $vlen $clen $width $height $framerate]
}

#
# Neuroplayer_video_play tries to put together a list of one or more files and
# times within those files that together compose a video corresponding to an
# interval of "length" seconds starting at absolute time "datetime". We specify
# the absolute time in UNIX seconds, and the length in seconds also. Both values
# can be fractional. If no Videoplayer exists, the routine launches one. If the
# start of the interval exists in no file, or if no video covers a significant
# portion of the interval, the routine gives up and prints an error message.
#
proc Neuroplayer_video_play {datetime length} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info
	global LWDAQ_Info

	# Check to see if ffmpeg is available. If not, we suggest
	# downloading the Videoarchiver package and go to idle state.
	if {![file exists $info(ffmpeg)]} {
		Neuroplayer_video_suggest
		set info(video_state) "Idle"
		return ""
	}

	# We are going to make a list of files, each with a play start time and play
	# end time, that we can queue up to present the entire "length" seconds
	# starting at "datetime" in the record.
	set missing $length
	set previous_missing $missing
	set vpos $datetime
	set vfl [list]
	set counter 0

	while {$missing > 0} {
		# Find the video file containing vpos and obtain the seek time,
		# video duration, and correct time span for that file.
		set result [Neuroplayer_video_seek $vpos]
		set vf [lindex $result 0]
		scan [lrange $result 1 end] %f%f%f%d%d%f start_s vlen clen width height framerate

		# If we have no file containing time vpos, print error message and
		# give up.
		if {$vf == "none"} {
			Neuroplayer_print "ERROR: Video missing for some or all of\
				$datetime s to [expr $datetime + $length] s."
			set info(video_state) "Idle"
			return ""
		}

		# If the remaining interval fits within this video's correct time span,
		# set the end time and finish composing the video.
		if {$start_s + $missing <= $clen} {
			set end_s [format %.2f [expr $start_s + $missing]]
			set missing "0.00"
		} else {
		# If the missing length goes past the end of the correct span of the
		# file, we take what we can from the correct span and leave the rest to
		# the correct span of the next video. We are assuming for the moment
		# that such a video exists. We take care at this point to make sure
		# end_s and clen are equal.
			set vpos [format %.2f [expr $vpos + $clen - $start_s]]
			set clen [format %.2f $clen]
			set end_s $clen
			set missing [format %.2f [expr $missing - $clen + $start_s]]
		}

		# Suppose clen is greater than vlen, and the end time of playback has
		# been placed a significant time after the end of the actual video. For
		# significance we use the video minimum interval length. In this
		# situation, we print an error and abort.
		if {$end_s > $vlen + $info(video_min_interval)} {
			Neuroplayer_print "ERROR: Video missing for some or all of\
				$datetime s to [expr $datetime + $length] s."
			set info(video_state) "Idle"
			return ""
		}

		# Suppose clen is less than vlen, and the end time of playback has been
		# placed at clen. We want to make sure all video is played, but at the
		# same time, we don't want to start playing all of a video that is hours
		# longer than its correct length. So we will add up to the video minimum
		# interval to the end time, but no more. We will not adjust our number
		# of missing seconds, because our absolute time calculations are all based
		# upon the correct time spans of the files.
		if {($end_s == $clen) && ($clen < $vlen)} {
			set end_s [format %.2f [expr $end_s + $info(video_min_interval)]]
		}

		# Append the file, play start time, and video position to our playback
		# list.
		lappend vfl [list $vf $start_s $end_s $vlen $clen]

		# If our logic fails to handle correctly a sequence of videos, we will find
		# that the number of missing seconds does not decrement.
		if {$missing >= $previous_missing} {
			Neuroplayer_print "ERROR: Failed to compose video\
				for $datetime s to [expr $datetime + $length] s."
			set info(video_state) "Idle"
			return ""
		}
		set previous_missing $missing
	}

	# If no video player window is open, we create a new one.
	set new_process 0
	if {![LWDAQ_process_exists $info(video_process)] \
		|| [catch {puts $info(video_channel) ""}]} {

		# Make sure the old video process is destroyed.
		LWDAQ_process_stop $info(video_process)
		catch {close $info(video_channel)}

		# Prepare a nice title for the Videoplayer window.
		set title "Videoplayer for Camera [file tail $config(video_dir)]"

		# Create slave Videoplayer process with channel to write in commands and
		# read back answers.
		cd $LWDAQ_Info(program_dir)
		set ch [open "| ./lwdaq --quiet --gui --no-prompt" w+]
		set info(video_channel) $ch
		set info(video_process) [pid $ch]
		fconfigure $ch -translation auto -buffering line -blocking 0
		puts $ch [list cd $config(video_dir)]
		puts $ch "LWDAQ_run_tool Videoplayer.tcl Slave"

		# Configure the Videoplayer for our first video file by giving the file
		# name and our display parameters. The Videoplayer will configure itself
		# to suit this first video, and set its speed, scale, and zoom values.
		# Our assumption is that all videos have the same width, height, and
		# framerate. But videos can have different lengths: we will pass the
		# length of each video into the Videoplayer when we instruct it to play
		# future files.
		puts $ch "videoplayer pickfile \
			-file [lindex $vfl 0 0] \
			-title \"$title\" \
			-speed $config(video_speed) \
			-scale $config(video_scale) \
			-zoom $config(video_zoom)"
		Neuroplayer_print "Opened videoplayer with\
			speed $config(video_speed),\
			scale $config(video_scale),\
			and zoom $config(video_zoom)" verbose

		# Start up the Videoplayer watchdog.
		LWDAQ_post [list Neuroplayer_video_watchdog]
	}

	# Start playing the files that cover our requested interval.
	foreach pb $vfl {
		set fn [lindex $pb 0]
		scan [lrange $pb 1 end] %f%f%f%f start_s end_s vlen clen
		puts $info(video_channel) "videoplayer play -file \"$fn\" \
			-start $start_s -end $end_s -length_s $vlen"
		Neuroplayer_print "Playing video [file tail $fn],\
			start_s=$start_s, end_s=$end_s, vlen=$vlen, clen=$clen\." verbose
	}

	# Read pending messages from the Videoplayer. If we see an error, abort
	# playback. Discard other messages so the watchdog can handle subsequent
	# status reports.
	while {[gets $info(video_channel) message] > 0} {
		if {[LWDAQ_is_error_result $message]} {
			Neuroplayer_print "$message"
			Neuroplayer_notice "Idle"
			set info(video_state) "Idle"
			return ""
		}
	}

	# Set the video state to play.
	Neuroplayer_notice "Video"
	set info(video_state) "Play"

	# Return the list of files and intervals.
	return $vfl
}

#
# Neuroplayer_open creates the Neuroplayer window, with all its buttons, boxes,
# and displays. It uses routines from the TK library to make the frames and
# widgets. To make sense of what the procedure is doing, look at the features in
# the Neuroplayer from top-left to bottom right. That's the order in which we
# create them in the code. Frames enclose rows of buttons, labels, and entry
# boxes. The images are TK "photos" associated with label widgets. The last
# thing to go into the Neuroplayer panel is its text window.
#
proc Neuroplayer_open {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info
	global LWDAQ_Info

	# Open the tool window. If we get an empty string back from the opening
	# routine, something has gone wrong, or a window already exists for this
	# tool, so we abort.
	set w [LWDAQ_tool_open $info(name)]
	if {$w == ""} {return ""}

	# If we are running in slave or standalone mode, we make sure that we close
	# any existing Videoplayer.
	if {($info(mode) == "Slave") || ($info(mode) == "Standalone")} {
		wm protocol . WM_DELETE_WINDOW {
			Neuroplayer_video_close
			exit
		}
	}

	# Get on with creating the display in the tool's frame or window.
	set f $w.displays
	frame $f -border 2
	pack $f -side top -fill x

	set f $w.displays.signal
	frame $f -relief groove -border 2
	pack $f -side left -fill y

	set f $w.displays.signal.title
	frame $f
	pack $f -side top -fill x

	checkbutton $f.enable -variable Neuroplayer_config(enable_vt) -text "Enable"
	label $f.title -text "Value vs. Time" -fg $info(label_color)
	pack $f.enable $f.title -side left -expand yes
	foreach a "SP CP NP" {
		set b [string tolower $a]
		radiobutton $f.$b -variable Neuroplayer_config(vt_mode) \
			-text $a -value $a
		pack $f.$b -side left -expand yes
	}

	set f $w.displays.signal
	set info(vt_photo) [image create photo "_Neuroplayer_vt_photo_"]
	label $f.graph -image $info(vt_photo)
	bind $f.graph <Double-Button-1> {Neuroplayer_magnified_view vt}
	pack $f.graph -side top -expand yes

	set f $w.displays.signal.controls
	frame $f
	pack $f -side top -fill x
	label $f.lv_offset -text "v_offset:" -fg $info(label_color)
	entry $f.ev_offset -textvariable Neuroplayer_config(v_offset) -width 5
	pack $f.lv_offset $f.ev_offset -side left -expand yes
	label $f.lv_range -text "v_range:" -fg $info(label_color)
	entry $f.ev_range -textvariable Neuroplayer_config(v_range) -width 5
	pack $f.lv_range $f.ev_range -side left -expand yes
	label $f.l_glitch -text "glitch_threshold:" -fg $info(label_color)
	entry $f.e_glitch -textvariable Neuroplayer_config(glitch_threshold) -width 5
	pack $f.l_glitch $f.e_glitch -side left -expand yes
	label $f.lt_left -text "t_min:" -fg $info(label_color)
	label $f.et_left -textvariable Neuroplayer_info(play_time_copy) -width 7
	pack $f.lt_left $f.et_left -side left -expand yes

	set f $w.displays.spectrum
	frame $f -relief groove -border 2
	pack $f -side right -fill y

	set f $w.displays.spectrum.title
	frame $f
	pack $f -side top -fill x

	label $f.title -text "Amplitude vs. Frequency" -fg $info(label_color)
	checkbutton $f.lf -variable Neuroplayer_config(log_frequency) -text "Log"
	checkbutton $f.la -variable Neuroplayer_config(log_amplitude) -text "Log"
	checkbutton $f.enable -variable Neuroplayer_config(enable_af) -text "Enable"
	pack $f.la $f.title $f.lf $f.enable -side left -expand yes

	set f $w.displays.spectrum
	set info(af_photo) [image create photo "_Neuroplayer_af_photo_"]
	label $f.graph -image $info(af_photo)
	bind $f.graph <Double-Button-1> {Neuroplayer_magnified_view af}
	pack $f.graph -side top -expand yes

	set f $w.displays.spectrum.controls
	frame $f
	pack $f -side top -fill x
	foreach a {a_min a_max f_min f_max} {
		label $f.l$a -text "$a\:" -fg $info(label_color)
		entry $f.e$a -textvariable Neuroplayer_config($a) \
			-relief sunken -bd 1 -width 5
		pack $f.l$a $f.e$a -side left -expand yes
	}

	set f $w.play
	frame $f -border 4
	pack $f -side top -fill x

	set f $w.play.a
	frame $f
	pack $f -side top -fill x

	label $f.notice -textvariable Neuroplayer_info(play_state) \
		-fg $info(notice_color) -width 8
	set info(play_notice) $f.notice
	pack $f.notice -side left -expand yes

	foreach a {Play Step Stop Repeat Back} {
		set b [string tolower $a]
		button $f.$b -text $a -command "Neuroplayer_command $a"
		pack $f.$b -side left -expand yes
	}

	label $f.lrs -text "Interval (s):" -fg $info(label_color)
	menubutton $f.mrs -menu $f.mrs.m -textvariable Neuroplayer_config(play_interval) \
		-relief raised -indicatoron 1
	menu $f.mrs.m
	foreach x {0.0625 0.125 0.25 0.5 1.0 2.0 4.0 8.0 16.0 32.0} {
		$f.mrs.m add command -label $x -command \
			[list set Neuroplayer_config(play_interval) $x]
	}
	pack $f.lrs $f.mrs -side left -expand yes
	label $f.li -text "Time (s):" -fg $info(label_color)
	entry $f.ei -textvariable Neuroplayer_config(play_time) -width 8
	pack $f.li $f.ei -side left -expand yes
	label $f.le -text "Length (s):" -fg $info(label_color)
	label $f.ee -textvariable Neuroplayer_info(play_end_time) -width 8 \
		-bg $info(variable_bg) -anchor w
	pack $f.le $f.ee -side left -expand yes
	checkbutton $f.seq -variable Neuroplayer_config(sequential_play) \
		-text "Sequential"
	pack $f.seq -side left -expand yes
	checkbutton $f.slp -variable Neuroplayer_config(slow_play) \
		-text "Slow"
	pack $f.slp -side left -expand yes

	set f $w.play.ac
	frame $f -bd 1
	pack $f -side top -fill x

	label $f.al -text "Activity:" -anchor w -fg $info(label_color)
	pack $f.al -side left
	switch $LWDAQ_Info(os) {
		"MacOS" {set width 110}
		"Windows" {set width 85}
		"Linux" {set width 95}
		default {set width 100}
	}
	label $f.ae -textvariable Neuroplayer_info(active_channels) \
		-width $width -bg $info(variable_bg) -anchor w
	pack $f.ae -side left -expand yes
	button $f.ab -text "Panel" -command "LWDAQ_post Neuroplayer_activity"
	pack $f.ab -side left -expand yes

	set f $w.play.b
	frame $f -bd 1
	pack $f -side top -fill x

	label $f.a -text "Archive:" -anchor w -fg $info(label_color)
	pack $f.a -side left
	entry $f.b -textvariable Neuroplayer_info(play_file_tail) \
		-width $info(file_tail_width)
	button $f.pick -text "Pick" -command "Neuroplayer_command Pick"
	button $f.pickd -text "PickDir" -command "Neuroplayer_command PickDir"
	button $f.first -text "First" -command "Neuroplayer_command First"
	button $f.reload -text "Reload" -command  "Neuroplayer_command Reload"
	button $f.clist -text "List" -command {
		LWDAQ_post [list Neuroplayer_list 0 ""]
	}
	pack $f.b $f.pick $f.pickd $f.first $f.reload $f.clist -side left -expand yes
	button $f.metadata -text "Metadata" -command {
		LWDAQ_post [list Neuroplayer_metadata_view play]
	}
	pack $f.metadata -side left -expand yes
	button $f.overview -text "Overview" -command {
		LWDAQ_post [list LWDAQ_post "Neuroplayer_overview"]
	}
	pack $f.overview -side left -expand yes

	label $f.v -text "Video:" -fg $info(label_color)
	pack $f.v -side left -expand no
	button $f.vp -text "PickDir" -command "Neuroplayer_pick video_dir 1"
	checkbutton $f.ve -variable Neuroplayer_config(video_enable) -text "Enable"
	pack $f.vp $f.ve -side left -expand yes

	set f $w.play.c
	frame $f -bd 1
	pack $f -side top -fill x

	label $f.title -text "Processing:" -anchor w -fg $info(label_color)
	pack $f.title -side left
	label $f.file -textvariable Neuroplayer_info(processor_file_tail) \
		-width 16 -bg $info(variable_bg)
	button $f.pick -text "Pick" -command "Neuroplayer_pick processor_file 1"
	button $f.edit -text "Edit" -command {
		LWDAQ_edit_script Open $Neuroplayer_config(processor_file)
	}
	checkbutton $f.enable -variable \
		Neuroplayer_config(enable_processing) -text "Enable"
	checkbutton $f.save -variable \
		Neuroplayer_config(save_processing) -text "Save"
	checkbutton $f.quiet -variable \
		Neuroplayer_config(quiet_processing) -text "Quiet"
	pack $f.title $f.pick $f.edit $f.enable $f.save $f.quiet -side left -expand yes

	label $f.lchannels -text "Select:" -anchor e -fg $info(label_color)
	switch $LWDAQ_Info(os) {
		"MacOS" {set width 50}
		"Windows" {set width 40}
		"Linux" {set width 40}
		default {set width 40}
	}
	entry $f.echannels -textvariable Neuroplayer_config(channel_selector) \
		-width $width
	pack $f.lchannels $f.echannels -side left -expand yes
	button $f.autofill -text "Autofill" -command {
		set Neuroplayer_config(channel_selector) "*"
		for {set id $Neuroplayer_info(min_id)} \
			{$id <= $Neuroplayer_info(max_id)} \
			{incr id} {set Neuroplayer_info(status_$id) "None"}
		LWDAQ_post [list Neuroplayer_play "Repeat"]
		LWDAQ_post Neuroplayer_autofill
	}
	pack $f.autofill -side left -expand yes

	set f $w.play.d
	frame $f -bd 1
	pack $f -side top -fill x

	label $f.e -text "Events:" -anchor w -fg $info(label_color)
	pack $f.e -side left
	button $f.g -text "Pick" -command "Neuroplayer_pick event_file 1"
	pack $f.g -side left -expand yes
	foreach a {Hop Play Back Go Step Stop} {
		set b [string tolower $a]
		button $f.$b -text $a -command [list LWDAQ_post "Neuroplayer_jump $a"]
		pack $f.$b -side left -expand yes
	}
	label $f.il -text "Index:" -fg $info(label_color)
	entry $f.ie -textvariable Neuroplayer_config(event_index) -width 5
	label $f.ll -text "Length:" -fg $info(label_color)
	label $f.le -textvariable Neuroplayer_info(num_events) -width 5
	button $f.mark -text "Mark" -command [list LWDAQ_post "Neuroplayer_print_event"]
	pack $f.il $f.ie $f.ll $f.le $f.mark -side left -expand yes
	checkbutton $f.isolate -variable Neuroplayer_config(isolate_events) -text "Isolate"
	pack $f.isolate -side left -expand yes

	set f $w.play.e
	frame $f -bd 1
	pack $f -side top -fill x

	label $f.e -text "Extensions:" -anchor w -fg $info(label_color)
	pack $f.e -side left
	button $f.baselines -text "Calibration" -command "Neuroplayer_calibration"
	pack $f.baselines -side left -expand yes
	button $f.cb -text "Classifier" -command "LWDAQ_post Neuroclassifier_open"
	pack $f.cb -side left -expand yes
	button $f.clock -text "Clock" -command "LWDAQ_post Neuroplayer_clock"
	pack $f.clock -side left -expand yes
	button $f.export -text "Exporter" -command "LWDAQ_post Neuroexporter_open"
	pack $f.export -side left -expand yes
	button $f.tb -text "Tracker" -command "LWDAQ_post Neurotracker_open"
	pack $f.tb -side left -expand yes
	button $f.stimb -text "Stimulator" -command {
		LWDAQ_post "LWDAQ_run_tool Stimulator"
	}
	pack $f.stimb -side left -expand yes
	button $f.tmb -text "Telemaster" -command {
		LWDAQ_post "LWDAQ_run_tool Telemaster"
	}
	pack $f.tmb -side left -expand yes
	button $f.conf -text "Configure" -command "Neuroplayer_configure"
	pack $f.conf -side left -expand yes
	button $f.help -text "Help" -command "LWDAQ_tool_help Neuroplayer"
	pack $f.help -side left -expand yes
	checkbutton $f.verbose -variable Neuroplayer_config(verbose) -text "Verbose"
	pack $f.verbose -side left -expand yes

	set info(text) [LWDAQ_text_widget $w 100 10 1 1]

	# We have to bind keys to a window, not a frame, and in standalone mode our
	# $w is a frame in the root window, so we use the root window instead.
	if {$info(mode) == "Standalone"} {
		set b .
	} else {
		set b $w
	}
	LWDAQ_bind_command_key $b Left {Neuroplayer_command Back}
	LWDAQ_bind_command_key $b Right {Neuroplayer_command Step}
	LWDAQ_bind_command_key $b greater {Neuroplayer_command Play}
	LWDAQ_bind_command_key $b Down \
		[list LWDAQ_post {Neuroplayer_jump Next_NDF 0}]
	LWDAQ_bind_command_key $b Up \
		[list LWDAQ_post {Neuroplayer_jump Previous_NDF 0}]
	LWDAQ_bind_command_key $b less \
		[list LWDAQ_post {Neuroplayer_jump Current_NDF 0}]
	$info(text) tag configure textbutton -background $info(textbutton_color)
	$info(text) tag bind textbutton <Enter> {%W configure -cursor arrow}
	$info(text) tag bind textbutton <Leave> {%W configure -cursor xterm}

	return ""
}

#
# Neuroplayer_close closes the Neuroplayer and deletes its configuration and
# info arrays.
#
proc Neuroplayer_close {} {
	upvar #0 Neuroplayer_config config
	upvar #0 Neuroplayer_info info
	global LWDAQ_Info
	if {$info(gui) && [winfo exists $info(window)]} {
		destroy $info(window)
	}
	array unset config
	array unset info
	return ""
}

Neuroplayer_init
Neuroplayer_open
Neuroplayer_fresh_vt
Neuroplayer_fresh_af
Neuroplayer_draw_vt
Neuroplayer_draw_af

return ""

----------Begin Help----------

http://www.opensourceinstruments.com/Electronics/A3018/Neuroplayer.html

----------End Help----------

