## ============================================================
## Timing constraint for the clocked 8x8 Vedic MAC units
## (mac8_rca / mac8_cla / mac8_csa)
##
## HOW TO USE:
## 1. In Vivado, add this file under Constraints (right-click
##    Constraints > Add Sources > Add or Create Constraints).
## 2. Set CLOCK_PERIOD_NS below to the speed you want to test at.
##    100 MHz is a reasonable first target for a Zynq PL design.
## 3. Re-run Synthesis + Implementation as usual.
## 4. Open "Report Timing Summary" -> now you will see a REAL
##    WNS (Worst Negative Slack) number instead of "N/A".
##      WNS >= 0   -> design meets this clock speed
##      WNS <  0   -> design is too slow for this clock speed,
##                    lower the frequency (raise CLOCK_PERIOD_NS)
##                    or try a different adder variant
## ============================================================

# 100 MHz = 10.000 ns period. Change this single number to try
# other speeds, e.g. 6.667 for 150 MHz, 5.000 for 200 MHz.
create_clock -period 10.000 -name clk [get_ports clk]

# Give inputs/outputs some slack relative to the clock so Vivado
# doesn't assume they arrive/leave instantaneously (a common
# reason for misleadingly optimistic timing on a first pass).
set_input_delay  -clock clk 2.000 [get_ports {A B en rst}]
set_output_delay -clock clk 2.000 [get_ports {acc}]
