# Fresh library each run
if {[file exists work]} { vdel -lib work -all }
vlib work

# Compile design + testbench
vlog ../src/decoder.v
vlog decoder_tb.v

# Load the TESTBENCH as top; +acc keeps signals visible for waves
vsim -voptargs=+acc work.decoder_tb

# Show every signal, then run until $finish
add wave -r /*
run -all