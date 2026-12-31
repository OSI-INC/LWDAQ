# Telemaster, A LWDAQ Tool
#
# Copyright (C) 2026 Kevan Hashemi, Open Source Instruments
#
# The Telemaster controls and configures telemetry sensors equipped with
# crystal radio receivers, such as the A3054 Intraperitoneal Transmitter (IPT).
#
# This program is free software: you can redistrixbute it and/or modify it under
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
# Telemaster_init initializes the Telemaster Tool.
#
proc Telemaster_init {} {
	upvar #0 Telemaster_info info
	upvar #0 Telemaster_config config
	global LWDAQ_Info LWDAQ_Driver
	
	LWDAQ_tool_init "Telemaster" "1.19"
	if {[winfo exists $info(window)]} {return ""}
	
	# Communication parameters.
	set config(ip_addr) "10.0.0.37"
	set config(driver_socket) "8"
	set config(mux_socket) "1"
	set config(default_id) "AA55"
	set info(multicast_id) "FFFF"
	
	# Device parameters.
	set info(runtime_tick_s) "512"
	set info(s_per_hr) "3600"
	set info(hr_per_day) "24"

	# Command transmission parameters.
	set config(initiate_delay) "0.005"
	set config(spacing_delay_A2037E) "0.0000"
	set config(spacing_delay_A2071E) "0.0014"
	set config(spacing_delay_cmd) "0.0"
	set config(byte_processing_time) "0.0002"
	set config(rf_off_op) "0080"
	set config(rf_on_op) "0081"
	set config(rf_xmit_op) "82"
	set config(tm_element) "2"
	set config(checksum_preload) "1111111111111111"
	set config(log_enable) "0"
	set config(log_file) "~/Desktop/Telemaster_Log.txt"	
	
	# The most recent command transmission time.
	set info(transmit_ms) "0"
	
	# Auxiliary message types and saved auxiliary message list.
	set info(at_id) "1"
	set info(at_ack) "2"
	set info(at_batt) "3"
	set info(at_conf) "4"
	set info(at_ver) "5"
	set info(at_runtime_h) "6"
	set info(at_runtime_l) "7"
	set info(at_charge_h) "8"
	set info(at_charge_m) "9"
	set info(saved_aux) ""

	# Telemetry Command Operation Codes. We list all defined operation codes, not
	# just the ones that are supported by programmable telemetry sensors.
	set info(op_stop) "0" 
	set info(op_start) "1" 
	set info(op_xon) "2"
	set info(op_xoff) "3"
	set info(op_batt) "4" 
	set info(op_id) "5"
	set info(op_pgld) "6"
	set info(op_pgon) "7"
	set info(op_pgoff) "8"
	set info(op_pgrst) "9"
	set info(op_shdn) "10"
	set info(op_ver) "11"
	set info(op_ton) "12"
	set info(op_toff) "13"
	set info(op_zon) "14"
	set info(op_zoff) "15"
	set info(op_nvmwr) "16"
	set info(op_flash) "17"
	set info(op_reset) "18"
	set info(op_runtime) "19"
	
	# Main window user interface controls.
	set info(state) "Idle"
	set info(monitor_ms) "0"
	set info(button_padx) "0"
	set info(dev_list) [list]	
	set config(dev_list_file) [file normalize "~/Desktop/DevList.tcl"]
	set config(ton_color) "lightgreen"
	set config(toff_color) "lightgray"
	set config(label_color) "brown"
	set config(conf_delay) "3"
	set config(aux_show) "0"
	set config(aux_color) "orange"
	set info(time_format) {%d-%b-%Y %H:%M:%S}
	
	# Colors.
	set info(calibrator_color) "red"
	set info(reboot_color) "brown"
	set info(flash_color) "orange"
	set info(zon_color) "green"
	set info(zoff_color) "black"
	set info(query_color) "black"
	set info(configurator_color) "black"

	# Configurator panel controls.
	set info(config_id) $info(multicast_id)
	set info(config_ver) "0"
	set config(config_file) "~/Desktop/Config.txt"
	set info(nvm_pagelen) "16"
	set info(config_seglen) $info(nvm_pagelen)
	set info(config_ew) $info(window).configew
	
	# Calibrator panel controls
	set info(calibrator_keyfile) [file join \
		[file dirname $info(settings_file_name)] \
		Telemaster_Enable_Calibrator.txt]
	set info(calib_id) $config(default_id)
	set config(calib_file) "~/Desktop/Calib.txt"
	set info(calib_addr) "0x0000"
	set info(calib_ew) $info(window).calibew
	
	if {[file exists $info(settings_file_name)]} {
		uplevel #0 [list source $info(settings_file_name)]
	} 

	return ""   
}

#
# Telemaster_print writes a line to the text window. In addition, if the
# log_enable is set, the routine writes all messages to a log file. The routine
# does not keep an infinite number of lines but instead limits the number of
# lines in the text window to the global num_lines_keep value.
#
proc Telemaster_print {line {color black}} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	global LWDAQ_Info

	LWDAQ_print $info(text) $line $color
	if {$config(log_enable)} {
		if {[catch {LWDAQ_print $config(log_file) $line} message]} {
			LWDAQ_print $info(text) "ERROR: $message writing to \"$config(log_file)\"."
		}
	}
	
	if {[$info(text) index end] > 1.2 * $LWDAQ_Info(num_lines_keep)} {
		$info(text) delete 1.0 "end [expr 0 - $LWDAQ_Info(num_lines_keep)] lines"
	}

	return ""
}

#
# Telemaster_transmit takes a device identifier and a list of command
# bytes and transmits them through a Command Transmitter such as the A3029A. The
# device identifier must be a four-digit hex value. The bytes must be decimal
# values 0..255. The routine appends a sixteen-bit checksum. The checksum is the
# two bytes necessary to return a sixteen-bit linear feedback shift register to
# all zeros, thus performing a sixteen-bit cyclic redundancy check. We assume
# the destination shift register is preloaded with the checksum_preload value.
# The shift register has taps at locations 16, 14, 13, and 11. The routine
# prints the identifier, the commands, and the checksum at the end. The
# identifier and checksum are given as four-digit hex strings. The other bytes
# are decimal numbers 0..255.
#
proc Telemaster_transmit {id commands} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	global LWDAQ_Driver
	
	# Take the four-digit hex code for an identifier, or a wild card character,
	# and returns two decimal numbers giving the decimal values of the two bytes
	# that make up either the specific identifier or the wild card identifier.
	set id [string trim $id]
	if {$id == "*"} {set id $info(multicast_id)}
	if {[regexp {([0-9A-Fa-f]{2})([0-9A-Fa-f]{2})} $id match b1 b2]} {
		set commands "[expr 0x$b1] [expr 0x$b2] $commands"
	} else {
		Telemaster_print "ERROR: Bad device identifier \"$id\", using 0x000."
		set id "0000"
		set commands "0 0 $commands"
	}
	
	# Append a two-byte checksum.
	set checksum $config(checksum_preload)
	foreach c "$commands 0 0" {
		binary scan [binary format c $c] B8 bits
		for {set i 0} {$i < 8} {set i [expr $i + 1]} {
			set bit [string index $bits $i]
			set fb [string index $checksum 15]
			set new [string range $checksum 5 14]
			set new "[expr [string index $checksum 4] ^ $fb]$new"
			set new "[string index $checksum 3]$new"
			set new "[expr [string index $checksum 2] ^ $fb]$new"
			set new "[expr [string index $checksum 1] ^ $fb]$new"
			set new "[string index $checksum 0]$new"
			set new "[expr $fb ^ $bit]$new"
			set checksum $new
			binary scan [binary format b16 $checksum] cu1cu1 d21 d22
		}
	}

	# Print the commands to the text window before appending checksum, and show
	# checksum in hex.
	Telemaster_print "Transmit: 0x[format %4s $id] $commands\
		0x[format %04X [expr $d22*255+$d21]]" green

	# Append checksum as two bytes.	
	append commands " $d22 $d21"
		
	# Open a socket to the command transmitter's LWDAQ server, select the
	# command transmitter, and instruct it to transmit each byte of the
	# command, including the checksum.
	if {[catch {
		set sock [LWDAQ_socket_open $config(ip_addr)]
		if {[LWDAQ_hardware_id $sock] == "37"} {
			set sd $config(spacing_delay_A2037E)		
		} {
			set sd $config(spacing_delay_A2071E)
		}
		LWDAQ_set_driver_mux $sock $config(driver_socket) $config(mux_socket)
		LWDAQ_set_device_element $sock $config(tm_element)
		LWDAQ_transmit_command_hex $sock $config(rf_on_op)
		LWDAQ_delay_seconds $sock $config(initiate_delay)
		LWDAQ_transmit_command_hex $sock $config(rf_off_op)
		if {$sd > 0} {LWDAQ_delay_seconds $sock $sd}
		set counter 0
		foreach c $commands {
			LWDAQ_transmit_command_hex $sock "[format %02X $c]$config(rf_xmit_op)"
			if {$sd > 0} {LWDAQ_delay_seconds $sock $sd}
		}
		LWDAQ_transmit_command_hex $sock "0000"
		LWDAQ_delay_seconds $sock \
			[expr $config(byte_processing_time)*[llength $commands]]
		LWDAQ_wait_for_driver $sock
		LWDAQ_socket_close $sock
	} error_result]} {
		Telemaster_print "ERROR: Transmit failed, [string tolower $error_result]"
		if {[info exists sock]} {LWDAQ_socket_close $sock}
		return ""
	}
	
	# If we get here, we have no reason to believe the transmission failed,
	# although we could have instructed an empty driver socket or the
	# Telemaster could have failed to receive the command.
	set info(transmit_ms) [clock milliseconds]
	return ""
}

#
# Telemaster_id takes either a device list index or a four-digit
# hexadecimal value and returns a four-digit hexadecimal value. If first looks
# to see if the value it is passed is an element in the device list. If so, it
# returns the identifier of this device. If not, it checks to see if the value
# is a four-digit hex string, and if so returns the value. Otherwise, it returns
# the default identifier and prints a warning to the Telemaster window.
#
proc Telemaster_id {n} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	if {[lsearch $info(dev_list) $n] >= 0} {
		return $info(dev$n\_id)
	} elseif {[regexp {[0-9A-Fa-f]{4}} $n]} {
		return $n
	} else {
		Telemaster_print "WARNING: Invalid device identifier \"$n\",\
			using $config(default_id) instead."
		return "$config(default_id)"
	}
}

#
# Telemaster_reboot transmits a reset command to the target device.
#
proc Telemaster_reboot {n} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	# Set the tool state variable.
	if {$info(state) != "Idle"} {return}
	set info(state) "Reboot"

	# Compose command with a reset command.
	set commands [list $info(op_reset)]
	
	# Transmit the commands.
	Telemaster_transmit [Telemaster_id $n] $commands

	# Set state variables.
	set info(state) "Idle"
	
	return ""
}

#
# Telemaster_flash transmits a command to flash the target's indicator
# lamp.
#
proc Telemaster_flash {n} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	# Set the tool state variable.
	if {$info(state) != "Idle"} {return}
	set info(state) "Flash"

	# Compose command with flash instruction.
	set commands [list $info(op_flash)]
	
	# Transmit the commands.
	Telemaster_transmit [Telemaster_id $n] $commands

	# Set state variables.
	set info(state) "Idle"
	
	return ""
}

#
# Telemaster_zon transmits a command to close the sensor's impedance
# measurement switch.
#
proc Telemaster_zon {n} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	# Set the tool state variable.
	if {$info(state) != "Idle"} {return}
	set info(state) "Zon"

	# Compose command with a Zon instruction.
	set commands [list $info(op_zon)]
	
	# Transmit the commands.
	Telemaster_transmit [Telemaster_id $n] $commands

	# Set state variables.
	set info(state) "Idle"
	
	return ""
}

#
# Telemaster_zoff transmits a command to open the sensor's impedance
# measurement switch.
#
proc Telemaster_zoff {n} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	# Set the tool state variable.
	if {$info(state) != "Idle"} {return}
	set info(state) "Zoff"

	# Compose command with Zoff instruction.
	set commands [list $info(op_zoff)]
	
	# Transmit the commands.
	Telemaster_transmit [Telemaster_id $n] $commands

	# Set state variables.
	set info(state) "Idle"
	
	return ""
}

#
# Telemaster_identify requests a identifying messages from all devices. It uses
# the data acquisition configuration of the first device in our list, but
# applies the multicast identifier to reach all devices.
#
proc Telemaster_identify {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	# We will use the first device's data acquisition configuration
	# as a starting point.
	set n [lindex $info(dev_list) 0]

	# Set the tool state variable.
	if {$info(state) != "Idle"} {return}
	set info(state) "Identify"

	# Add the idenfity command.
	set commands [list $info(op_id)]
	
	# Report to user.
	Telemaster_print "Sending identification command."

	# Transmit commands to multicast address.
	Telemaster_transmit $info(multicast_id) $commands
	
	# Set state variable.
	set info(state) "Idle"
	
	return ""
}

#
# Telemaster_query transmits version number and run-time counter requests
# to the target device.
#
proc Telemaster_query {n} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	# Set the tool state variable.
	if {$info(state) != "Idle"} {return}
	set info(state) "Query"

	# Request version and run-time counter.
	set commands [list $info(op_ver) $info(op_runtime)]
	
	# Transmit the commands.
	Telemaster_transmit [Telemaster_id $n] $commands
	
	# Set state variables.
	set info(state) "Idle"
	
	return ""
}

#
# Telemaster_all takes a parameter "action" that it uses to define a
# procedure it will call on every Telemaster in the current list,
# provided that its ID is not "*". We introduce a delay after each action to
# give Telemasters a chance to get ready for the next command.
# 
proc Telemaster_all {action} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	foreach n $info(dev_list) {
		if {$info(dev$n\_id) != "*"} {
			LWDAQ_post [list Telemaster_$action $n]
		}
	}

	return ""
}

#
# Telemaster_clear clears the version, run-time counter, and charge consumption
# values in the Telemasters in the list.
#
proc Telemaster_clear {n} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	LWDAQ_set_bg $info(dev$n\_state) $config(toff_color)
	set info(dev$n\_runtime_h) "0"
	set info(dev$n\_runtime_l) "0"
	set info(dev$n\_charge_h) "0"
	set info(dev$n\_charge_m) "0"
	set info(dev$n\_days) "?"	
	set info(dev$n\_uAd) "?"
	set info(dev$n\_version) "?"	

	return ""
}

#
# Telemaster_runtime takes the low and high bytes of a device's runtime counter
# and combines them to create a run time value in days for display in the device
# list.
#
proc Telemaster_runtime {n} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	set rh [set info(dev$n\_runtime_h)]
	set rl [set info(dev$n\_runtime_l)]
	set hr [expr 1.0 * ($rl + ($rh * 0x100)) * $info(runtime_tick_s) \
		/ $info(s_per_hr) / $info(hr_per_day)]
	set info(dev$n\_days) [format %.2f $hr]
	
	return ""
}

#
# Telemaster_consumption takes the mid and high bytes of a device's charge
# consumption counter and combines them to create a charge consumption value
# for display in the device list.
#
proc Telemaster_consumption {n} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	set ch [set info(dev$n\_charge_h)]
	set cm [set info(dev$n\_charge_m)]
	set uAd [expr {256.0 * ($cm + ($ch * 0x100))
		* $info(runtime_tick_s)
		/ $info(s_per_hr) / $info(hr_per_day)}]
	set info(dev$n\_uAd) [format %.1f $uAd]

	return ""
}
#
# Telemetry_Monitor_monitor captures and interprets auxiliary messages from
# telemetry sensors. Each such sensor has a two-byte identifier in which the
# lowest nibble is neither 0x0 nor 0xF. The auxiliary messages arrive in pairs
# and specify together the two-byte identifier. While the monitor is running, it
# enables analysis in the Receiver Instrument so that we can get auxiliary
# messages. The routine looks for auxiliary messages first in the Neuroplayer
# Tool, if one exists, and second in the Receiver Instrument. Auxiliary messages
# from implants must arrive in pairs, with the pair being separated in time by
# no more than conf_delay ticks of the receiver's 32.768 kHz clock. The sensors
# themselves transmit the two messages within one tick, but the receivers do no
# necessarily record the two messages within one tick. Both messages use the
# auxiliary channel that goes with the telemetry channel given by the lower byte
# of the sensor's two-byte identifier. The first message contains some kind of
# information about the device, or an acknowledgement, and the second message
# contains the upper byte of the two-byte identifier. The pair of messages
# therefore provides both the information and the identifier, as well as making
# it unlikely that we will receive auxiliary information from random
# interference messages. The Telemaster is not the only tool that
# examines auxiliary messages. The Stimulator Tool also examines them. All tools
# that use the list save the auxiliary list and acts upon only new lists. Both
# tools first look for a Neuroplayer list of auxiliary messages. If they find
# such a list, they compare it to the previous list they used, and if they are
# different, they act upon the list. If they do not find a Neuroplayer list,
# they look for a Receiver list and handle it in the same way. The Neuroplayer
# and Receiver clear old messages from their list whenever they analyze a new
# interval, and so generate a new or empty list. The system of ignoring
# non-confirmed messages in the list works fine except when the first member of
# the pair is separated from its confirmation by an interval boundary. Right now
# the Telemaster Tool operates only with a graphical user interface, so
# we use the existence of its window to determine if the monitor should shut
# down.
#
proc Telemaster_monitor {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	upvar #0 LWDAQ_info_Receiver rconfig
	upvar #0 LWDAQ_info_Receiver rinfo
	upvar #0 Neuroplayer_info ninfo
	upvar #0 Neuroplayer_config nconfig
	global LWDAQ_Info
	
	# Stop if reset or window closed. 
	if {![winfo exists $info(window)] || $LWDAQ_Info(reset)} {
		return ""
	} 
	
	# Set the analysis enable flag in the Receiver Instrument. This flag will 
	# remain set if we close the Telemaster.
	set rconfig(analysis_enable) "1"

	# Look for auxiliary message lists. If we find one, copy it and set the time
	# of the messages accordingly. Receiver messages arrive now, Neuroplayer
	# messages arrived at the play time.
	set aux_messages ""
	if {[info exists ninfo(aux_messages)]} {
		set aux_messages $ninfo(aux_messages)
		set now_time \($ninfo(play_datetime)\)
	} elseif {[info exists rinfo(aux_messages)]} {
		set aux_messages $rinfo(aux_messages)
		set now_time \([clock format [clock seconds] -format $info(time_format)]\)
	}
	
	# If the auxiliary message list is the same as the previous list, we
	# are done. Otherwise we set the previous list to the new list.
	if {[string match $info(saved_aux) $aux_messages]} {
		LWDAQ_post Telemaster_monitor
		return ""
	} else {
		set info(saved_aux) $aux_messages
	}
	
	# If we have no auxiliary messages, we are done.
	if {[llength $aux_messages] == 0} { 
		LWDAQ_post Telemaster_monitor
		return ""
	}
	
	# Compose a list of active device numbers with their sixteen-bit identifiers,
	# as listed in our Telemaster window.
	set id_list ""
	foreach n $info(dev_list) {lappend id_list "$n $info(dev$n\_id)"}
	
	# Go through the auxiliary message list and find messages that could be from
	# implantable sensors. As we proceed, we save the previous valid auxiliary
	# message so that we can avoid processing duplicates in the list. Duplicates
	# arise sometimes in the telemetry data stream because multiple detector
	# modules receive it. Duplicate elimination by the receiver logic is only
	# partially effective.
	set previd 0
	set prevfa 0
	set prevdb 0
	foreach am $aux_messages {
	
		# Scan the auxiliary message for identifier, field address, data byte
		# and timestamp. The timestamp is a sixteen-bit positive integer that
		# counts 32.768 kHz clock ticks.
		scan $am %d%d%d%d id fa db ts
		if {$config(aux_show)} {
			Telemaster_print "Auxiliary Message:\
				id=$id fa=$fa db=$db ts=$ts" $config(aux_color)
		}
		
		# If this is a repeat of a previously processed auxilliary message,
		# proceed.
		if {($previd == $id) && ($prevfa == $fa) && ($prevdb == $db)} {continue}

		# If this is a confirmation message, proceed to next auxiliary message.
		if {$fa == $info(at_conf)} {continue}
		
		# If this is not a confirmation message, look for a confirmation that
		# arrived no more than conf_delay ticks after our auxiliary message. If
		# we don't find one, proceed to next auxiliary message. If we do find
		# one, use it to obtain the full device identifier. If we do not find
		# a confirmation, continue. We will not add this message to the new
		# list, nor its confirmation.
		if {$fa != $info(at_conf)} {
			set device_id "0"
			foreach cam $aux_messages {
				scan $cam %d%d%d%d cid cfa cdb cts
				if {$cfa != $info(at_conf)} {continue}
				if {($cid == $id) && (($cts - $ts) % 65536 <= $config(conf_delay))} {
					set device_id [format %04X [expr $cid + (256 * $cdb)]]
					break
				}
			}
			if {$device_id == "0"} {continue}
		}
		
		# Look for the device in our list. If we find it, set n to the device
		# number, otherwise set n to zero.
		set i [lsearch -index 1 $id_list $device_id]
		if {$i >= 0} {set n [lindex $id_list $i 0]} else {set n 0}

		# Check the auxiliary message type, now that it has been confirmed.
		if {$fa == $info(at_ack)} {
			# Acknowledgements encode the type of command in their data byte. We
			# use the rare list format of the switch command in order to resolve
			# variables in the matching clauses.
			switch $db \
				$info(op_zon) {
					set type "zon"
				} \
				$info(op_zoff) {
					set type "zoff"
				} \
				$info(op_flash) {
					set type "flash"
				} \
				$info(op_nvmwr) {
					set type "nvmwr"
				} \
				$info(op_reset) {
					set type "reset"
				} \
				default {
					set type "unknown"
				}

			Telemaster_print "Acknowledge:\
				id=$device_id type=$type value=$db ts=$ts $now_time"
		} elseif {$fa == $info(at_id)} {
			
			# Print identification message.
			Telemaster_print "Identification:\
				id=$device_id value=$db ts=$ts $now_time" green
		} elseif {$fa == $info(at_ver)} {

			# Set version number of a device in our list.
			if {$n != 0} {
				set info(dev$n\_version) "$db"
			}
			
			# Print version message.
			Telemaster_print "Version:\
				id=$device_id value=$db ts=$ts $now_time"
		} elseif {$fa == $info(at_runtime_h)} {

			# Set the upper runtime counter byte in our version list and calculate
			# a new run-time value in days using the low and high bytes of the 
			# run-time counter. 
			if {$n != 0} {
				set info(dev$n\_runtime_h) "$db"
				Telemaster_runtime $n
			}
			
			# Print runtime message.
			Telemaster_print "Runtime_H:\
				id=$device_id value=$db ts=$ts $now_time"

		} elseif {$fa == $info(at_runtime_l)} {

			# Set the lower runtime counter byte in our version list.
			if {$n != 0} {
				set info(dev$n\_runtime_l) "$db"
				Telemaster_runtime $n
			}
			
			# Print runtime message.
			Telemaster_print "Runtime_L:\
				id=$device_id value=$db ts=$ts $now_time"

		} elseif {$fa == $info(at_charge_h)} {

			# Set the upper charge consumption counter byte in our version list
			# and calculate a new charge consumption value in microamp-days
			# using the mid and high bytes of the counter.
			if {$n != 0} {
				set info(dev$n\_charge_h) "$db"
				Telemaster_consumption $n
			}
			
			# Print charge consumption message.
			Telemaster_print "Charge_H:\
				id=$device_id value=$db ts=$ts $now_time"

		} elseif {$fa == $info(at_charge_m)} {

			# Set the mid charge consumption counter byte in our version list.
			if {$n != 0} {
				set info(dev$n\_charge_m) "$db"
				Telemaster_consumption $n
			}
			
			# Print charge consumption message.
			Telemaster_print "Charge_M:\
				id=$device_id value=$db ts=$ts $now_time"

		} else {
			
			# Report unknown auxiliary message.
			Telemaster_print "Unknown:\
				id=$device_id value=$db ts=$ts $now_time"
		}
		
		# By this point, we have processed and reported on all confirmed and
		# relevant auxiliary message pairs, and we have passed any confirmed and
		# irrelevant pairs into the remainint list. We record the first message
		# identifier, field address, and data byte in order to avoid processing
		# a subsequent duplicates.
		set previd $id
		set prevfa $fa
		set prevdb $db
	}
	
	# We post the monitor to the event queue and report success.
	LWDAQ_post Telemaster_monitor
	return ""
}

#
# Telemaster_undraw_list removes the Telemaster list from the
# Telemaster window.
#
proc Telemaster_undraw_list {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	foreach n $info(dev_list) {
		set ff $info(window).dev_list.dev$n
		catch {destroy $ff}
	}
	
	return ""
}

#
# Telemaster_draw_list draws the current list of Telemasters in
# the Telemaster window.
#
proc Telemaster_draw_list {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	set f $info(window).dev_list
	if {![winfo exists $f]} {
		frame $f
		pack $f -side top -fill x
	}
	
	set padx $info(button_padx)
	
	foreach n $info(dev_list) {
	
		# If this Telemaster's state variable does not exist, then create
		# it now, as well as other system parameters.
		if {![info exists info(dev$n\_id)]} {
			set info(dev$n\_id) $config(default_id)
			set info(dev$n\_version) "?"
			set info(dev$n\_runtime_l) "0"
			set info(dev$n\_runtime_h) "0"
			set info(dev$n\_days) "?"
			set info(dev$n\_charge_m) "0"
			set info(dev$n\_charge_h) "0"
			set info(dev$n\_uAd) "?"
		}

		set ff $f.dev$n
		frame $ff -relief sunken -bd 2
		pack $ff -side top -fill x
		
		entry $ff.id -textvariable Telemaster_info(dev$n\_id) -width 5
		pack $ff.id -side left -expand 1
		set info(dev$n\_state) $ff.id
		LWDAQ_set_bg $info(dev$n\_state) $config(toff_color)
		
		foreach {a} {Reboot Flash Zon Zoff Query Configurator} {
			set b [string tolower $a]
			button $ff.$b -text $a -padx $padx -fg $info($b\_color) -command \
				[list LWDAQ_post "Telemaster_$b $n" front]
			pack $ff.$b -side left -expand 1
		}

		foreach {a c} {version 3} {
			label $ff.l$a -text "$a\:" -fg $config(label_color)
			entry $ff.$a -textvariable Telemaster_info(dev$n\_$a) -width $c
			pack $ff.l$a $ff.$a -side left -expand 1
		}

		foreach {a c} {days 6 uAd 8} {
			label $ff.l$a -text "$a\:" -fg $config(label_color)
			label $ff.$a -textvariable Telemaster_info(dev$n\_$a) -width $c
			pack $ff.l$a $ff.$a -side left -expand 1
		}

		button $ff.delete -text "X" -padx $padx -command \
			[list LWDAQ_post "Telemaster_ask_remove $n" front]
		pack $ff.delete -side left -expand 1
	}
	
	return ""
}

#
# Telemaster_ask_remove ask if the user is certain they want to remove an 
# Telemaster from the list.
#
proc Telemaster_ask_remove {n} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	# Find the Telemaster in our list.
	set index [lsearch $info(dev_list) $n]
	
	# Exit if the Telemaster does not exist.
	if {$index < 0} {
		Telemaster_print "ERROR: No Telemaster with list index $n\."
		return ""
	}
	
	set w $info(window)\.remove$n
	if {[winfo exists $w]} {
		raise $w
		return ""
	}
	toplevel $w
	wm title $w "Remove $info(dev$n\_id), Index $n?"
	label $w.q -text "Remove $info(dev$n\_id), Index $n?" \
		-padx 10 -pady 5 -fg purple
	button $w.yes -text "Yes" -padx 10 -pady 5 -command \
		[list LWDAQ_post "Telemaster_remove $n" front]
	button $w.no -text "No" -padx 10 -pady 5 -command \
		[list LWDAQ_post "destroy $w" front]
	pack $w.q $w.yes $w.no -side left -expand 1

	return ""
}

#
# Telemaster_remove remove a Telemaster from the list.
#
proc Telemaster_remove {n} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	# Find the Telemaster in our list.
	set index [lsearch $info(dev_list) $n]
	
	# If a remove window exists, destroy it
	set w $info(window)\.remove$n
	if {[winfo exists $w]} {destroy $w}

	# Exit if the Telemaster does not exist.
	if {$index < 0} {
		Telemaster_print "ERROR: No Telemaster with list index $n\."
		return ""
	}
	
	# Destroy the device window frame, remove the device from our
	# list, and unset its variables.
	catch {destroy $info(window).dev_list.dev$n}
	set info(dev_list) [lreplace $info(dev_list) $index $index]
	unset info(dev$n\_id)
	unset info(dev$n\_version)
	unset info(dev$n\_runtime_l)
	unset info(dev$n\_runtime_h)
	unset info(dev$n\_charge_h)
	unset info(dev$n\_charge_m)
	unset info(dev$n\_days)
	unset info(dev$n\_uAd)
	
	return ""
}

#
# Telemaster_add_device adds a new Telemaster to the list.
#
proc Telemaster_add_device {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	# Delete the list display.
	Telemaster_undraw_list
	
	# Find a new index for this sensor, add the new id to the list.
	set n 1
	while {[lsearch $info(dev_list) $n] >= 0} {
		incr n
	}
	
	# Add the new sensor index to the list.
	lappend info(dev_list) $n
	
	# Configure the new sensor to default values.
	set info(dev$n\_id) $config(default_id)
	set info(dev$n\_runtime_l) "0"
	set info(dev$n\_runtime_h) "0"
	set info(dev$n\_days) "?"
	set info(dev$n\_charge_h) "0"
	set info(dev$n\_charge_m) "0"
	set info(dev$n\_uAd) "?"
	set info(dev$n\_version) "?"
	
	# Re-draw the sensor list.
	Telemaster_draw_list
	
	return ""
}

#
# Telemaster_save_list save a Telemaster list to disk.
#
proc Telemaster_save_list {{fn ""}} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	# Try to get a valid file name.
	if {$fn == ""} {
		set fn [LWDAQ_put_file_name "DevList.tcl"]
		if {$fn == ""} {return ""}
	}

	# Write Telemaster list to disk.
	set f [open $fn w]
	puts $f "set Telemaster_info(dev_list) \"$info(dev_list)\""
	foreach n $info(dev_list) {
		foreach p {id version} {
			set e "dev$n\_$p"
			puts $f "set Telemaster_info($e) \"[set info($e)]\"" 
		}
	}
	close $f
	
	# Change the Telemaster list file parameter.
	set config(dev_list_file) $fn

	return ""
}

#
# Telemaster_load_list loads a Telemaster list from disk. If we
# don't specify the list file name, the routine uses a browser to get a file
# name.
#
proc Telemaster_load_list {{fn ""}} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	# Try to get a valid file name.
	if {$fn == ""} {
		set fn [LWDAQ_get_file_name]		
		if {$fn == ""} {return ""}
	} else {
		if {![file exists $fn]} {return ""}
	}

	# Undraw the list, run the Telemaster list file, and re-draw the list.
	if {[catch {
		Telemaster_undraw_list	
		set info(dev_list) [list]
		uplevel #0 [list source $fn]
		Telemaster_draw_list
		foreach n $info(dev_list) {
			LWDAQ_set_bg $info(dev$n\_state) $config(toff_color)
			set info(dev$n\_runtime_l) "0"
			set info(dev$n\_runtime_h) "0"
			set info(dev$n\_days) "?"
			set info(dev$n\_charge_m) "0"
			set info(dev$n\_charge_h) "0"
			set info(dev$n\_uAd) "?"
			set info(dev$n\_version) "?"	
		}
	} error_message]} {
		Telemaster_print "ERROR: $error_message\."
		return
	}
	
	# Change the Telemaster list file name to match the newly-loaded file.
	set config(dev_list_file) $fn
	
	return ""
}

#
# Telemaster_rename_device changes the device name from one value to
# another, overwriting any pre-existing device of the new name, and deleging the
# device under the old name.
#
proc Telemaster_rename_device {n m} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	set parameters [array name info]
	foreach p $parameters {
		if {[string match "dev$n\_*" $p]} {
			set pp [regsub $n $p $m]
			set info($pp) [set info($p)]
			unset info($p)
		}
	}
	return ""
}

#
# Telemaster_refresh_list assigns ascending, consecutive device numbers
# to the existing rows of the device list. It clears all state indication colors,
# version numbers, and run-time counter values.
#
proc Telemaster_refresh_list {{fn ""}} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	Telemaster_undraw_list	

	set new_list [list]
	set m 1000
	foreach n $info(dev_list) {
		Telemaster_rename_device $n $m
		lappend new_list "$m $info(dev$m\_id)"
		incr m
	}
	set new_list [lsort -increasing -index 1 $new_list]
	
	set info(dev_list) [list]
	set m 1
	foreach dev $new_list {
		set n [lindex $dev 0]
		Telemaster_rename_device $n $m
		set info(dev$m\_days) "?"
		set info(dev$n\_version) "?"	
		lappend info(dev_list) $m
		incr m
	}
	unset new_list
	
	Telemaster_draw_list
	
	return ""
}

#
# Telemaster_menu uses Tk's native menu widget to create a menu button in 
# a parent window.
#
proc Telemaster_menu {parent name label variable choices} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	set f [frame $parent.$name]
	label $f.l -text $label -width 20 -anchor w
	menubutton $f.m -textvariable $variable -relief raised -width 13 \
		-indicatoron 1 -anchor w
	menu $f.m.menu -tearoff 0
	$f.m configure -menu $f.m.menu
	foreach value $choices {
		$f.m.menu add radiobutton -label $value -variable $variable -value $value
	}
	pack $f.l -side left
	pack $f.m -side left
	pack $f -side top -anchor w -pady 1
	return $f
}

#
# Telemaster_entry creates an entry box in a parent widget.
#
proc Telemaster_entry {parent name label variable {width 9}} {
 	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	set f [frame $parent.$name]
	label $f.l -text $label -width 20 -anchor w
	entry $f.e -textvariable $variable -width $width
	pack $f.l $f.e -side left
	pack $f -side top -anchor w -pady 1
	return $f
}

#
# Telemaster_byte_test checks that argument "s" is a decimal, unsigned value in the
# specified range, which is byte by default.
#
proc Telemaster_byte_test {s label {lo 0} {hi 255}} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	if {![regexp {^[0-9]+$} $s]} {
		error "$label must be decimal digits"
	}
	scan $s %d v
	if {$v < $lo || $v > $hi} {
		error "$label must be $lo to $hi"
	}
	return $v
}

#
# Telemaster_addr_test checks that a string is a numeric address. The address
# can be decimal or 0x-prefixed hex.
#
proc Telemaster_addr_test {s label} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	if {[regexp -nocase {^0x([0-9a-f]+)$} $s -> digits]} {
		scan $digits %x v
	} elseif {[regexp {^[0-9]+$} $s]} {
		scan $s %d v
	} else {error "$label must be decimal or 0x-prefixed hex"}
	if {$v < 0 || $v > 65535} {error "$label must be 0 to 65535"}
	return $v
}


#
# Telemaster_A3054_defaults defines the default values for a configuration of an 
# A3054 IPT. Execute this procedure before opening the configurator.
#
proc Telemaster_A3054_defaults {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	if {[info exists info(A3054_initialized)]} {return ""}
	set info(A3054_disabling_shift) "7"
	set info(A3054_config_addr) "0x0100"
	set info(A3054_initialized) "1"
	set info(A3054_coupling) "DC"
	set info(A3054_signals) {x1 x2 x3 x4 acc_x acc_y acc_z temperature pressure}
	set info(A3054_adc_rates) {Off 64 128 256 512 1024}
	set info(A3054_acc_rates) {Off 32 64 128 256}
	set info(A3054_temp_rates) {Off 32 64 128 256 512 1024}
	set info(A3054_temp_periods) {0.25 0.5 1 2 4 8 16}
	set info(A3054_pressure_rates) {Off 32 64 128 256}
	set info(A3054_impedance) "Off"
	set info(A3054_imp_initial) "0"
	set info(A3054_temperature_channel) "8"
	set info(A3054_temperature_rate) "Off"
	set info(A3054_temperature_measure) "2"
	set info(A3054_pressure_channel) "9"
	set info(A3054_pressure_rate) "Off"
	set info(A3054_pressure_range) "1260"
	foreach {i channel} "1 1 2 2 3 3 4 4" {
		set info(A3054_x${i}_channel) $channel
		set info(A3054_x${i}_rate) "64"
	}
	set info(A3054_acc_x_channel) "5"
	set info(A3054_acc_y_channel) "6"
	set info(A3054_acc_z_channel) "7"
	foreach axis {x y z} {
		set info(A3054_acc_${axis}_rate) "Off"
	}
	set info(A3054_acc_mode) "Sleep"
	set info(A3054_acc_range) "2g"
	set info(A3054_acc_odr) "800"
	set info(A3054_acc_osr) "0"
	set info(A3054_acc_filter) "0.45-ODR"
	set info(A3054_acc_source) "Filter"
	set info(A3054_I_Q) "50"
	set info(A3054_I_Nx) "2.5"
	set info(A3054_I_Rx) "0.080"
	set info(A3054_I_Fa) "0.005"
	set info(A3054_I_Ra) "0.092"
	set info(A3054_I_Ea) "5.0"
	return ""
}

# Edit a channel number and transmit rate for each signal in the table.
proc Telemaster_A3054_channels {a signals labels rates} {
	set t [frame $a.table]
	pack $t -fill x
	foreach {c title} {0 Input 1 Channel 2 SPS} {
		grid [label $t.h$c -text $title] -row 0 -column $c
	}
	set i 0
	foreach signal $signals label $labels {
		incr i
		grid [label $t.l$i -text $label] -row $i -column 0
		grid [entry $t.e$i -width 6 -textvariable \
			Telemaster_info(A3054_${signal}_channel)] \
			-row $i -column 1
		set m [menubutton $t.m$i -width 7 -relief raised -indicatoron 1 \
			-textvariable Telemaster_info(A3054_${signal}_rate)]
		menu $m.menu -tearoff 0
		$m configure -menu $m.menu
		foreach v $rates {
			$m.menu add radiobutton -label $v -value $v \
				-variable Telemaster_info(A3054_${signal}_rate)
		}
		grid $m -row $i -column 2
	}
	return ""
}

#
# Telemaster_A3054_panel creates the configuration editing panel that goes in the
# larger configurator panel for the configuration of A3045 devices.
#
proc Telemaster_A3054_panel {f} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	Telemaster_A3054_defaults
	
	foreach w [winfo children $f] {destroy $w}
	set left [frame $f.left]
	set right [frame $f.right]
	pack $left $right -side left -anchor n -padx 5
	
	set a [labelframe $left.analog -text "Biopotentials"]
	pack $a -fill x
	Telemaster_menu $a coupling "Coupling (AC/DC)" \
		Telemaster_info(A3054_coupling) "AC DC"
	Telemaster_A3054_channels $a {x1 x2 x3 x4} {X1 X2 X3 X4} $info(A3054_adc_rates)

	set a [labelframe $left.temperature -text "Thermometer"]
	pack $a -fill x
	Telemaster_entry $a tc "Channel (1-254)" \
		Telemaster_info(A3054_temperature_channel)
	Telemaster_menu $a tr "Transmit Rate (SPS)" \
		Telemaster_info(A3054_temperature_rate) $info(A3054_temp_rates)
	Telemaster_menu $a tm "Measurement Period (s)" \
		Telemaster_info(A3054_temperature_measure) $info(A3054_temp_periods)

	set a [labelframe $left.imp -text "Impedance"]
	pack $a -fill x
	Telemaster_menu $a period "Period (s)" Telemaster_info(A3054_impedance) \
		"Off 1024 2048 4096 8192 16384 32768 65536 131072"
	pack [checkbutton $a.initial -text "Initial measurement" \
		-variable Telemaster_info(A3054_imp_initial)] -anchor w		
		
	set a [labelframe $right.acc -text "Accelerometer"]
	pack $a -fill x
	Telemaster_menu $a mode "Power mode" \
		Telemaster_info(A3054_acc_mode) "Sleep Low-Power Normal"
	Telemaster_menu $a range {Dynamic range} \
		Telemaster_info(A3054_acc_range) "2g 4g 8g 16g"
	Telemaster_menu $a odr {Normal-mode ODR (Hz)} \
		Telemaster_info(A3054_acc_odr) "12.5 25 50 100 200 400 800"
	Telemaster_menu $a osr "Oversampling (0-3)" \
		Telemaster_info(A3054_acc_osr) "0 1 2 3"
	Telemaster_menu $a filter "Filter Corner" \
		Telemaster_info(A3054_acc_filter) "0.45-ODR 0.24-ODR"
	Telemaster_menu $a source "Output Data Source" \
		Telemaster_info(A3054_acc_source) \
		"Filter 100-Hz 100-Hz+1-Hz"
	Telemaster_A3054_channels $a {acc_x acc_y acc_z} {X Y Z} $info(A3054_acc_rates)

	set a [labelframe $right.pressure -text "Pressure Sensor"]
	pack $a -fill x
	Telemaster_entry $a pc "Channel (1-254)" \
		Telemaster_info(A3054_pressure_channel)
	Telemaster_menu $a pr "Transmit Rate (SPS)" \
		Telemaster_info(A3054_pressure_rate) \
		$info(A3054_pressure_rates)
	Telemaster_menu $a fs "Full Scale (hPa)" \
		Telemaster_info(A3054_pressure_range) "1260 4060"
	
	return ""
}

#
# Telemaster_A3054_rates returns the permissable sample rates for a given signal.
#
proc Telemaster_A3054_rates {signal} {
	upvar #0 Telemaster_info info

	switch -glob $signal {
		x[1-4] {set rates $info(A3054_adc_rates)}
		acc_* {set rates $info(A3054_acc_rates)}
		temperature {set rates $info(A3054_temp_rates)}
		pressure {set rates $info(A3054_pressure_rates)}
	}
	return $rates
}

# Assign transmit indices in units of MCK ticks. The longest transmit
# period contains a whole number of cycles of every enabled signal.
proc Telemaster_A3054_schedule {periods} {
	set cycle [tcl::mathfunc::max 1 {*}$periods]
	set messages [lrepeat $cycle 0]
	set reads [lrepeat $cycle 0]
	set indices [lrepeat [llength $periods] 0]

	foreach period [lsort -integer -unique $periods] {
		if {!$period} {continue}
		set signals [lsearch -all -exact $periods $period]
		set distinct [expr {min($period,[llength $signals])}]
		set ordinal 0
		foreach signal $signals {
			# Accelerometer acquisition requires one I2C transaction.
			# Pressure acquisition requires two.
			set transactions 0
			if {$signal >= 4 && $signal <= 6} {
				set transactions 1
			}
			if {$signal == 8} {
				set transactions 2
			}
			# Start evenly spaced for equal-rate signals. Try every phase,
			# scoring the busiest affected tick and then the total load.
			set preferred [expr {($ordinal % $distinct)*$period/$distinct}]
			incr ordinal
			set candidates {}
			for {set n 0} {$n < $period} {incr n} {
				set phase [expr {($preferred+$n) % $period}]
				set peakReads 0
				set peakMessages 0
				set totalReads 0
				set totalMessages 0
				for {set t $phase} {$t < $cycle} {incr t $period} {
					if {$transactions} {
						set r [expr {[lindex $reads $t]+$transactions}]
						set peakReads [expr {max($peakReads,$r)}]
						incr totalReads $r
					}
					set m [lindex $messages $t]
					set peakMessages [expr {max($peakMessages,$m)}]
					incr totalMessages $m
				}
				lappend candidates [list $peakReads \
					$peakMessages $totalReads $totalMessages $phase]
			}
			# Stable sorts put peak I2C load first, peak telemetry load
			# second, and retain the preferred phase for equal scores.
			foreach column {3 2 1 0} {
				set candidates [lsort -integer -index $column $candidates]
			}
			set phase [lindex $candidates 0 4]
			lset indices $signal [expr {$phase+1}]
			for {set t $phase} {$t < $cycle} {incr t $period} {
				lset messages $t [expr {[lindex $messages $t]+1}]
				if {$transactions} {
					lset reads $t [expr {[lindex $reads $t]+$transactions}]
				}
			}
		}
	}

	# Each TMP117 acquisition adds two transactions on a single tick.
	# Its interval is a multiple of 256 ticks, hence also of the cycle.
	# A small timer preload advances the first read by that many ticks.
	set timer 0
	set tempPeriod [lindex $periods 7]
	if {$tempPeriod} {
		set candidates {}
		for {set advance 0} {$advance < $cycle} {incr advance} {
			set t [expr {$cycle-1-$advance}]
			set wait [expr {([lindex $indices 7]-1-$t) % $tempPeriod}]
			lappend candidates [list [lindex $reads $t] [lindex $messages $t] $wait $advance]
		}
		foreach column {2 1 0} {
			set candidates [lsort -integer -index $column $candidates]
		}
		set timer [lindex $candidates 0 3]
	}
	set schedule [list $indices $timer]
	return $schedule
}

#
# Telemaster_A3054_config combines the configuration values in the A3054_*
# parameters into the 64 configuration bytes used by Save and Upload.
#
proc Telemaster_A3054_config {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	# Set up the biopotential channels and sample rates, using the period and
	# the index to disable signals.
	set b [lrepeat 64 0]
	lset b 0 0x87
	lset b 1 0x65
	set periods {}
	set offset 8
	foreach signal $info(A3054_signals) {
		set rate $info(A3054_${signal}_rate)
		set allowed [Telemaster_A3054_rates $signal]
		if {$rate ni $allowed} {error "Invalid $signal transmit rate $rate"}
		set channel [Telemaster_byte_test $info(A3054_${signal}_channel) "$signal channel"]
		set period 0
		if {$rate ne "Off" && $channel != 0} {set period [expr {1024 / $rate}]}
		lset b $offset $channel
		lset b [expr {$offset+1}] $period
		lappend periods $period
		incr offset 3
	}

	# Shift each ADC so its accumulated samples fill the 18-bit sum.
	set shifts {}
	foreach i {0 1 2 3} {
		set period [lindex $periods $i]
		set shift $info(A3054_disabling_shift)
		if {$period} {
			set shift [lsearch -exact {16 8 4 2 1} $period]
			if {[info exists info(A3054_loaded_periods)] \
					&& $period == [lindex $info(A3054_loaded_periods) $i]} {
				set shift [lindex $info(A3054_loaded_shifts) $i]
			}
		}
		lappend shifts $shift
	}
	
	# Pack the ADC shift values and coupling selection into
	# the SX1X2 and SX3X4 firmware control register bytes.
	lassign $shifts s1 s2 s3 s4
	set dc [expr {$info(A3054_coupling) eq "DC"}]
	lset b 35 [expr {$s1 | ($s2 << 3)}]
	lset b 36 [expr {$s3 | ($s4 << 3) | ($dc << 6)}]

	# Configure the automatic impedance measurement.
	set mask 128
	if {$info(A3054_impedance) ne "Off"} {
		set n [lsearch -exact {1024 2048 4096 8192 16384 32768 65536 131072} \
			$info(A3054_impedance)]
		if {$n < 0} {error "Invalid impedance interval"}
		set mask [expr {(1 << ($n+1))-1}]
	}
	lset b 40 $mask
	lset b 41 [Telemaster_byte_test $info(A3054_imp_initial) \
		"Initial impedance measurement" 0 1]
	
	# The panel uses seconds and configuration byte 42 counts quarter-seconds.
	set seconds $info(A3054_temperature_measure)
	if {$seconds ni $info(A3054_temp_periods)} {
		error "Unsupported temperature measurement period: $seconds s"
	}
	set measure [expr {int(4*$seconds)}]
	lset b 42 $measure
	if {[info exists info(A3054_loaded_periods)] \
			&& $periods eq $info(A3054_loaded_periods)
			&& $measure == $info(A3054_loaded_measure)} {
		set indices $info(A3054_loaded_indices)
		set timer $info(A3054_loaded_timer)
	} else {
		lassign [Telemaster_A3054_schedule $periods] indices timer
	}
	set offset 10
	
	# Older files may have a nonzero index for a disabled signal.
	foreach index $indices period $periods {
		if {!$period} {set index 0}
		lset b $offset $index
		incr offset 3
	}
	lset b 43 [expr {$timer >> 8}]
	lset b 44 [expr {$timer & 255}]

	set modes [dict create Sleep 0 Low-Power 1 Normal 2]
	set ranges [dict create {2g} 0 {4g} 1 {8g} 2 {16g} 3]
	set odrs [dict create 12.5 5 25 6 50 7 100 8 200 9 400 10 800 11]
	set sources [dict create Filter 0 100-Hz 1 100-Hz+1-Hz 2]
	set mode [dict get $modes $info(A3054_acc_mode)]
	set range [dict get $ranges $info(A3054_acc_range)]
	set odr [dict get $odrs $info(A3054_acc_odr)]
	set osr [Telemaster_byte_test $info(A3054_acc_osr) \
		{Accelerometer oversampling} 0 3]
	set fc [expr {$info(A3054_acc_filter) eq "0.24-ODR" ? 128 : 0}]
	lset b 45 [expr {$mode | ($osr << 5) | $fc}]
	lset b 46 [expr {$odr | ($osr << 4) | ($range << 6)}]
	lset b 47 [expr {[dict get $sources $info(A3054_acc_source)] << 2}]
	
	# Preserve device register settings that the panel represents with a
	# single control (for example, the two mode-specific OSR fields).
	set controls [list $info(A3054_acc_mode) \
		$info(A3054_acc_range) $info(A3054_acc_odr) \
		$osr $info(A3054_acc_filter) $info(A3054_acc_source)]
	if {[info exists info(A3054_loaded_controls)] \
			&& $controls eq $info(A3054_loaded_controls)} {
		lassign $info(A3054_loaded_registers) c0 c1 c2
		lset b 45 $c0
		lset b 46 $c1
		lset b 47 $c2
	}
	
	# Configure the LPS28DFW for one-shot operation with
	# four-conversion averaging and block data update.
	# When pressure telemetry is disabled, leave the
	# sensor in power-down mode.
	if {[lindex $periods 8]} {
		set ranges [dict create 1260 0 4060 1]
		set fs [dict get $ranges $info(A3054_pressure_range)]
		lset b 48 0
		lset b 49 [expr {0x09 | ($fs << 6)}]
	}
	
	# Calculate the operating current in microamps from the
	# enabled signals and accelerometer operating frequency.
	set Nx 0
	set Rx 0
	set Ra 0
	set Fa 0

	foreach period [lrange $periods 0 3] {
		if {$period} {
			incr Nx
			incr Rx [expr {1024 / $period}]
		}
	}

	# Determine the accelerometer operating frequency.
	switch $info(A3054_acc_mode) {
		Sleep     {set Fa 0}
		Low-Power {set Fa 25}
		Normal    {set Fa $info(A3054_acc_odr)}
	}

	# Count accelerometer coordinate readouts only when
	# the accelerometer is awake.
	if {$Fa > 0} {
		foreach period [lrange $periods 4 6] {
			if {$period} {
				incr Ra [expr {1024 / $period}]
				incr Rx [expr {1024 / $period}]
			}
		}
	}

	# Include temperature and pressure transmission.
	foreach period [lrange $periods 7 8] {
		if {$period} {
			incr Rx [expr {1024 / $period}]
		}
	}
	
	set Ia [expr {round(
		$info(A3054_I_Q)
		+ $info(A3054_I_Nx)*$Nx
		+ $info(A3054_I_Rx)*$Rx
		+ $info(A3054_I_Fa)*$Fa
		+ $info(A3054_I_Ra)*$Ra
		+ $info(A3054_I_Ea)*($Fa > 0)
	)}]
	
	Telemaster_print "Maximum current consumption of this\
		A3054 configuration is $Ia uA."
	
	# Store the operating current as a sixteen-bit
	# big-endian integer in units of microamp.
	lset b 37 [expr {($Ia >> 8) & 255}]
	lset b 38 [expr {$Ia & 255}]	

	return $b
}

# 
# Telemaster_A3054_load reads a configuration file and populates the menubuttons
# with its contents. We first validate the configuration, and only then do
# we commit. 
#
proc Telemaster_A3054_load {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	# Check that the file exists.
	set fn $config(config_file)
	if {![file exists $fn]} {
		Telemaster_print "ERROR: Cannot find file \"$fn\"."
		return ""
	}
	
	# Read the file.
	Telemaster_print "Loading configuration file \"$fn\"."
	set fd [open $config(config_file) r]
	set text [read $fd]
	close $fd
	
	set b {}
	foreach line [split $text \n] {
		set line [string trim [lindex [split $line {;}] 0]]
		foreach v $line {
			set n [Telemaster_addr_test $v Byte]
			if {$n > 255} {error "Byte out of range: $v"}
			lappend b $n
		}
	}
	if {[llength $b] != 64 || [lindex $b 0] != 0x87 || [lindex $b 1] != 0x65} {
		Telemaster_print "ERROR: Expected 64 configuration bytes with key 0x8765."
		return ""
	}
	# Decode the packed ADC configuration registers.
	lassign [lrange $b 35 36] sx1x2 sx3x4
	if {($sx1x2 & 0xC0) || ($sx3x4 & 0x80)} {
		error "Invalid ADC configuration registers"
	}
	set q(A3054_coupling) \
		[lindex {AC DC} [expr {($sx3x4 >> 6) & 1}]]
	set offset 8
	set periods {}
	set indices {}
	foreach signal $info(A3054_signals) {
		lassign [lrange $b $offset [expr {$offset+2}]] channel period index
		set rate Off
		if {$period} {
			set rate [expr {1024 / $period}]
			set allowed [Telemaster_A3054_rates $signal]
			if {1024 % $period || $rate ni $allowed || !$channel || $index < 1 || $index > $period} {
				error "Invalid $signal telemetry record: $channel $period $index"
			}
		}
		set q(A3054_${signal}_rate) $rate
		set q(A3054_${signal}_channel) $channel
		lappend periods $period
		lappend indices $index
		incr offset 3
	}
	set q(A3054_loaded_shifts) [list \
		[expr {$sx1x2 & 7}] \
		[expr {($sx1x2 >> 3) & 7}] \
		[expr {$sx3x4 & 7}] \
		[expr {($sx3x4 >> 3) & 7}]]
	foreach shift $q(A3054_loaded_shifts) {
		if {$shift ni {0 1 2 3 4 7}} {error "Invalid ADC shift $shift"}
	}
	set q(A3054_loaded_periods) $periods
	set q(A3054_loaded_indices) $indices
	set mask [lindex $b 40]
	set q(A3054_impedance) Off
	if {$mask != 128} {
		set n [lsearch -exact {1 3 7 15 31 63 127 255} $mask]
		if {$n < 0} {
			error "Invalid impedance mask $mask"
		} else {
			set q(A3054_impedance) [expr 1024 << $n]
		}
	}
	set q(A3054_imp_initial) [Telemaster_byte_test [lindex $b 41] "Initial impedance measurement" 0 1]
	set measure [Telemaster_byte_test [lindex $b 42] "Temperature measure period" 1 255]
	set timer [expr {([lindex $b 43] << 8) | [lindex $b 44]}]
	if {[lindex $periods 7] && $timer >= 256*$measure} {error "Invalid temperature timer"}
	set seconds [format %g [expr {$measure/4.0}]]
	if {$seconds ni $info(A3054_temp_periods)} {
		error "Unsupported temperature measurement period: $seconds s"
	}
	set q(A3054_temperature_measure) $seconds
	set q(A3054_loaded_measure) $measure
	set q(A3054_loaded_timer) $timer
	lassign [lrange $b 45 47] c0 c1 c2
	set q(A3054_acc_mode) [lindex "Sleep Low-Power Normal" [expr $c0&3]]
	set q(A3054_acc_range) [lindex "2g 4g 8g 16g" [expr $c1>>6]]
	set q(A3054_acc_odr) [lindex "12.5 25 50 100 200 400 800" [expr ($c1&15)-5]]
	if {($q(A3054_acc_mode) in "Sleep Low-Power") && ($q(A3054_acc_odr) eq "")} {
		set q(A3054_acc_odr) 25
	}
	set q(A3054_acc_osr) [expr {$q(A3054_acc_mode) eq "Low-Power" \
		? (($c0>>5)&3) : (($c1>>4)&3)}]
	set q(A3054_acc_filter) [lindex "0.45-ODR 0.24-ODR" [expr $c0>>7]]
	set q(A3054_acc_source) [lindex "Filter 100-Hz 100-Hz+1-Hz Filter" \
		[expr ($c2>>2)&3]]
	if {$q(A3054_acc_mode) eq "" || $q(A3054_acc_odr) eq ""} {
		error "Unsupported accelerometer configuration"
	}

	set q(A3054_loaded_registers) [list $c0 $c1 $c2]
	set q(A3054_loaded_controls) [list $q(A3054_acc_mode) $q(A3054_acc_range) $q(A3054_acc_odr) \
		$q(A3054_acc_osr) $q(A3054_acc_filter) $q(A3054_acc_source)]

	# Decode the LPS28DFW pressure sensor configuration.
	# We support one-shot operation with four-conversion
	# averaging and block data update.
	lassign [lrange $b 48 49] p1 p2
	set q(A3054_pressure_range) \
		[lindex {1260 4060} [expr {($p2 >> 6) & 1}]]
	if {[lindex $periods 8]} {
		if {$p1 != 0 || $p2 ni {9 73}} {
			error "Unsupported pressure sensor configuration"
		}
	}

	Telemaster_print "Load complete, updating configuration panel."
	array set info [array get q]
	return $b
}

#
# Telemaster_A3054_warnings generates warnings when passed an invalid
# configuration string.
#
proc Telemaster_A3054_warnings {b} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	set warnings {}
	set seen [dict create]
	set offset 8
	foreach name $info(A3054_signals) {
		set c [lindex $b $offset]
		set period [lindex $b [expr {$offset+1}]]
		incr offset 3
		if {!$period} {continue}
		if {$c%16 in {0 15}} {
			lappend warnings "$name: illegal channel $c\."
		}
		if {[dict exists $seen $c]} {
			lappend warnings "$name and [dict get $seen $c] share channel $c\."
		}
		dict set seen $c $name
	}
	if {([lindex $b 21] || [lindex $b 24] || [lindex $b 27]) && ([lindex $b 45]&3)==0} {
		lappend warnings "Accelerometer telemetry enabled in sleep mode."
	}
	return $warnings
}

#
# Telemaster_A3054_save writes an A3054 panel configuration to disk. If first
# checks that the panel configuration is correct.
#
proc Telemaster_A3054_save {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	set b [Telemaster_A3054_config]
	set warnings [Telemaster_A3054_warnings $b]
	if {[llength $warnings] > 0} {
		foreach warning $warnings {
			Telemaster_print "ERROR: $warning"
		}
		return ""
	}
	set labels {Key-HI Key-LO Reserved Reserved Reserved Reserved Reserved Reserved}
	foreach signal $info(A3054_signals) {
		lappend labels $signal-channel $signal-period $signal-index
	}
	lappend labels SX1X2 SX3X4 Current-HI Current-LO Reserved \
		Impedance-mask Initial-impedance Temp-measure-period \
		Temp-timer-HI Temp-timer-LO \
		ACC_CONFIG0 ACC_CONFIG1 ACC_CONFIG2 \
		PRESS_CTRL_REG1 PRESS_CTRL_REG2 \
		PRESS_BUFFER_XL PRESS_BUFFER_L PRESS_BUFFER_H
	set fd [LWDAQ_put_file_name $config(config_file)]
	if {$fd == ""} {return ""}
	set config(config_file) $fd
	set fd [open $fd w]
	try {
		for {set i 0} {$i<64} {incr i} {
			set label [lindex $labels $i]
			if {$label eq ""} {set label Reserved}
			puts $fd [format {0x%02X ; %s} [lindex $b $i] $label]
		}
	} finally {close $fd}
	Telemaster_print "Saved panel configuration to\
		[file tail $config(config_file)]."
}

#
# Telemaster_A3054_upload validates the panel configuration and queues it for
# transmission to the selected A3054 device.
#
proc Telemaster_A3054_upload {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	set bytes [Telemaster_A3054_config]
	set warnings [Telemaster_A3054_warnings $bytes]
	if {[llength $warnings] > 0} {
		foreach warning $warnings {
			Telemaster_print "ERROR: $warning"
		}
		return ""
	}
	Telemaster_print "Uploading configuration to\
		0x$info(config_id), addr $info(A3054_config_addr)."
	LWDAQ_post [list Telemaster_upload $info(config_id) $info(A3054_config_addr) $bytes]
	return ""
}

#
# Telemaster_configurator opens a new window that allows the user to upload
# bytes to the non-volatile memory of a telemetry device. We pass as an argument
# the index of a device in our device list. The routine will look up the
# identifier of this device and its firmware version number so as to call the
# correct configuration panel routine for configuration options. If the
# identifier is 0xFFFF, all devices will be programmed.
#
proc Telemaster_configurator {n} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	# Find the identifier and version of the device we want to configure.
	set id [set info(dev$n\_id)]
	set ver [set info(dev$n\_version)]
	
	# Identify the device family from the version number.
	switch $ver {
		"2" {set dev "A3054"}
		default {
			Telemaster_print "ERROR: Unrecognised firmware version \"$ver\"."
			return ""
		}
	}
	
	# If a matching configurator window exists, raise it and return. If a configurator
	# window exists, but does not match, destroy the existing window.
	set w $info(window)\.configurator
	if {[winfo exists $w]} {
		if {($id == $info(config_id)) && ($ver == $info(config_ver))} {
			raise $w
			return ""
		} else {
			destroy $w
		}
	} 
	
	# Assign identifier and version and create new configurator window.
	set info(config_id) $id
	set info(config_ver) $ver	
	toplevel $w
	wm title $w "Telemaster $info(version) Configurator for $dev Devices"
	
	# Make a controls frame and pack the commond controls into it.
	set f [frame $w.controls]
	pack $f -side top -fill x
	label $f.idl -text "Target:"
	label $f.ide -textvariable Telemaster_info(config_id) -width 7
	pack $f.idl $f.ide -side left -expand 1
	button $f.upload -text "Upload Configuration" -command \
		[list Telemaster_$dev\_upload]
	pack $f.upload -side left -expand 1
	button $f.reboot -text "Reboot Device" -command \
		[list LWDAQ_post [list Telemaster_transmit $info(config_id) $info(op_reset)]]
	pack $f.reboot -side left -expand 1
	button $f.bread -text "Load Configuration" -command \
		[list Telemaster_$dev\_load]
	pack $f.bread -side left
	button $f.bsave -text "Save Configuration" -command \
		[list LWDAQ_post [list Telemaster_$dev\_save]]
	pack $f.bsave -side left
	
	# Make a configuration file entry with browse and edit buttons.
	set f [frame $w.configfile]
	pack $f -side top -fill x
	label $f.lfile -text "File:" -fg $config(label_color)
	entry $f.efile -textvariable Telemaster_config(config_file) -width 60
	pack $f.lfile $f.efile -side left -expand 1
	foreach a {Browse Edit} {
		set b [string tolower $a]
		button $f.$b -text $a -command \
			[list LWDAQ_post [list Telemaster_$b config]]
		pack $f.$b -side left -expand 1
	}
	
	# Make the frame for the device panel and call the device-specific panel
	# generator.
	set f [frame $w.devpanel]
	pack $f -side top -fill x
	Telemaster_$dev\_panel $f
	
	# We are done.
	return "" 
}

#
# Telemaster_browse opens a file browser to select the program
# file.
#
proc Telemaster_browse {{caller "config"}} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	set fn [LWDAQ_get_file_name 0 [file dirname $config($caller\_file)]]
	if {$fn != ""} {set config($caller\_file) $fn}
	return ""
}

#
# Telemaster_edit opens a file in an editor window.
#
proc Telemaster_edit {{caller "config"}} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	if {[winfo exists $info($caller\_ew)]} {
		raise $info($caller\_ew)
	} else {
		set info($caller\_ew) [LWDAQ_edit_script Open $config($caller\_file)]
	}
	return $info($caller\_ew)
}

#
# Telemaster_calibrator opens a new window that allows the user to upload bytes
# directly from a file to the non-volatile memory of a telemetry device. We pass
# as an argument the index of a device in our device list. The routine will look
# up the identifier of this device. If the identifier is 0xFFFF, all devices
# will be calibrated. The calibrator does not check what it uploads. It permits
# semicolon-delimited comments in the calibration file. It allows us to specify
# the NVM address to which the calibration will be uploaded, so we can use it to
# calibrate, or to upload an arbitrary configuration file to any device.
#
proc Telemaster_calibrator {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	# If a matching configurator window exists, raise it and return. We have
	# changed the calibration device identifier already to match the device for
	# which we pressed the Calibrator button.
	set w $info(window)\.calibrator
	if {[winfo exists $w]} {
		raise $w
		return ""
	} 
	
	# Assign identifier and version and create new configurator window.
	toplevel $w
	wm title $w "Telemaster $info(version) Calibrator"
	
	# Make a frame for target, address, and controls.
	set f [frame $w.target]
	pack $f -side top -fill x
	label $f.idl -text "Target Identifier (hex):"
	entry $f.ide -textvariable Telemaster_info(calib_id) -width 7
	pack $f.idl $f.ide -side left -expand 1
	label $f.addrl -text "Destination Address (hex or decimal):"
	entry $f.addre -textvariable Telemaster_info(calib_addr) -width 8
	pack $f.addrl $f.addre -side left -expand 1
	
	# Choose and Save calibration file buttons.
	set f [frame $w.files]
	pack $f -side top -fill x
	button $f.reboot -text "Reboot Target" -command {
		LWDAQ_post [list Telemaster_transmit \
			$Telemaster_info(calib_id) $Telemaster_info(op_reset)]
	}
	pack $f.reboot -side left -expand 1
	button $f.upload -text "Upload Calibration to Target" -command \
		[list Telemaster_calibrator_upload]
	pack $f.upload -side left -expand 1
	button $f.browse -text "Choose Calibration File" -command \
		[list LWDAQ_post [list Telemaster_browse calib]]
	pack $f.browse -side left -expand 1
	button $f.edit -text "Edit Calibration File" -command \
		[list LWDAQ_post [list Telemaster_edit calib]]
	pack $f.edit -side left -expand 1
	
	# Make a configuration file entry.
	set f [frame $w.calibfile]
	pack $f -side top -fill x
	label $f.lfile -text "File:" -fg $config(label_color)
	entry $f.efile -textvariable Telemaster_config(calib_file) -width 60
	pack $f.lfile $f.efile -side left -expand 1
	
	# We are done.
	return "" 
}

#
# Telemaster_calibrator_upload reads a calibration file and uploads
# its bytes to the target device.
#
proc Telemaster_calibrator_upload {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	# Check that the calibration file exists.
	if {![file exists $config(calib_file)]} {
		Telemaster_print "ERROR: Cannot find\
			programming data file \"$config(config_file)\"."
		return ""
	}
	
	# Read values from the file, removing comments following semicolons and
	# ignoring empty lines.
	set f [open $config(calib_file)]
	set data [read $f]
	close $f
	set data [regsub -all {;[^\n]*\n} $data " "]
	set data [regsub -all {\n} $data " "]
	set data [string trim $data]
	Telemaster_print "Read [llength $data] data bytes\
		from \"[file tail $config(calib_file)]\"."
	
	# Use the generic Telemaster_upload command to upload to NVM.
	LWDAQ_post [list Telemaster_upload $info(calib_id) $info(calib_addr) $data]
	
	# Return the bytes read.
	return $data
}

#
# Telemaster_upload either receives a string of decimal and hexadecimal
# byte values as its final argument, or reads such a string bytes from a text
# file. When reading from a text file, the routine deletes comments that begin
# with a semicolon and end with a newline, replacing them with a space. The
# routine replaces all remaining newlines with a space. Now it uploads the byte
# values to the sensor's non-volatile memory in segments that are each sixteen
# bytes long. The number of bytes written must be divisible by sixteen, and the
# destination address must lie on a sixteen-byte boundary. The non-volatile
# memory enforces a write page size of sixteen bytes and the pages lie on
# sixteen-byte boundaries. If we pass no arguments to this routine, it picks the
# device identifier from the programming panel, reads the contents of the file
# named in the programming panel, and uses the address provided in the
# programming panel. Otherwise, it uses the identifier, data, and address
# provided in its argument list. The data must be a list of bytes delimited by
# white spaces with each byte in either decimal or 0xFF hexadecimal format. The
# routine takes a segment of bytes from the front of the list and uploads them
# to the given address, then posts itself to the LWDAQ event queue with the
# remaining bytes as data and an address incremented by the segment length. By
# posting itself to the event queue, the upload process allows the Receiver
# Instrument and the Telemaster Monitor to continue operating.
#
proc Telemaster_upload {id addr data} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info
	
	# If no data has been passed, return.
	if {$data == ""} {
		Telemaster_print "ERROR: No data supplied."
		return ""
	}
	
	# Check the address and data lengths.
	if {$addr % $info(nvm_pagelen) != 0} {
		Telemaster_print "ERROR: Memory address must lie\
			on a sixteen-byte boundary."
		return ""
	}
	if {[llength $data] % $info(nvm_pagelen) != 0} {
		Telemaster_print "ERROR: Number of data bytes must be\
			divisible by sixteen."
		return ""
	}
	if {[llength $data] < $info(nvm_pagelen)} {
		Telemaster_print "ERROR: Number of data bytes must be\
			at least sixteen."
		return ""
	}
	
	# Extract a segment from the data, or a partial segment if we 
	# don't have a full segment remaining.
	if {[llength $data] >= $info(config_seglen)} {
		set segment [lrange $data 0 [expr $info(config_seglen)-1]]
		set data [lrange $data $info(config_seglen) end]
	} else {
		set segment $data
		set data ""
	}
	
	# Calculate the top and bottom address bytes.
	set addr_h [expr $addr / 256]
	set addr_l [expr $addr % 256]
	
	# Print a notification.
	Telemaster_print "Uploading [llength $segment] bytes\
		to 0x[format %04X $addr] on device 0x$id\..."

	# Compose the upload command and transmit.
	set commands [list $info(op_nvmwr) [llength $segment] $addr_h $addr_l]
	set commands [concat $commands $segment]
	Telemaster_transmit $id $commands
	
	# Increment the address.
	set addr [expr $addr + [llength $segment]]
	
	# If we have more data to transmit, post another upload to the
	# event queue.
	if {[llength $data] >= $info(config_seglen)} {
		LWDAQ_post [list Telemaster_upload $id $addr $data]
	}
	
	# We are done.
	return ""
}

#
# Telemaster_open opens the tool window and makes all its controls.
#
proc Telemaster_open {} {
	upvar #0 Telemaster_config config
	upvar #0 Telemaster_info info

	set w [LWDAQ_tool_open $info(name)]
	if {$w == ""} {return ""}
	
	set f $w.controls
	frame $f
	pack $f -side top -fill x
	
	label $f.state -textvariable Telemaster_info(state) -width 12 -fg blue
	pack $f.state -side left -expand 1
	
	label $f.laddr -text "ip_addr:" -fg $config(label_color)
	entry $f.eaddr -textvariable Telemaster_config(ip_addr) -width 16
	pack $f.laddr $f.eaddr -side left -expand 1

	label $f.lsckt -text "driver_socket:" -fg $config(label_color)
	entry $f.esckt -textvariable Telemaster_config(driver_socket) -width 4
	pack $f.lsckt $f.esckt -side left -expand 1

	button $f.neuroplayer -text "Neuroplayer" -command {
		LWDAQ_post "LWDAQ_run_tool Neuroplayer"
	}
	pack $f.neuroplayer -side left -expand 1

	button $f.receiver -text "Receiver" -command {
		set LWDAQ_config_Receiver(analysis_enable) 1
		set LWDAQ_config_Receiver(daq_ip_addr) $Telemaster_config(ip_addr)
		LWDAQ_post "LWDAQ_open Receiver"
	}
	pack $f.receiver -side left -expand 1

	foreach a {Configure Help} {
		set b [string tolower $a]
		button $f.$b -text $a -command "LWDAQ_tool_$b $info(name)"
		pack $f.$b -side left -expand 1
	}
	
	checkbutton $f.log -variable Telemaster_config(log_enable) -text "Log"
	pack $f.log -side left -expand 1

	set f $w.list
	frame $f
	pack $f -side top -fill x
	
	foreach a {Identify} {
		set b [string tolower $a]
		button $f.$b -text $a -command "LWDAQ_post Telemaster_$b"
		pack $f.$b -side left -expand 1
	}
	
	foreach a {Add_Device Save_List Load_List Refresh_List} {
		set b [string tolower $a]
		button $f.$b -text $a -command "LWDAQ_post Telemaster_$b"
		pack $f.$b -side left -expand 1
	}
	
	if {[file exists $info(calibrator_keyfile)]} {
		button $f.calibrator -text "Calibrator" -fg $info(calibrator_color) -command \
			[list LWDAQ_post "Telemaster_calibrator" front]
		pack $f.calibrator -side left -expand 1
	}

	if {[llength $info(dev_list)] == 0} {
		Telemaster_add_device
	} else {
		Telemaster_draw_list
	}

	set info(text) [LWDAQ_text_widget $w 80 15]

	# If the device list file exist, load it.
	if {[file exists $config(dev_list_file)]} {
		Telemaster_load_list $config(dev_list_file)
	}
	
	return $w
}

# Start up the tool. We call the monitor routine, which sets the monitor 
# working in the background to maintain the Telemaster status 
Telemaster_init
Telemaster_open
Telemaster_monitor

return ""

----------Begin Help----------

http://www.opensourceinstruments.com/Electronics/A3054/Telemaster.html

----------End Help----------

----------Begin Data----------


----------End Data----------
