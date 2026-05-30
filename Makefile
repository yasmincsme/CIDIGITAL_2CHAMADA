SRCS = src/fsm_controller.v src/datapath.v src/multiplier_top.v
TB   = sim/multiplier_tb.v
OUT  = sim.out

.PHONY: sim wave clean

sim: $(OUT)
	vvp $(OUT)

$(OUT): $(SRCS) $(TB)
	iverilog -g2005 -Wall -o $(OUT) $(SRCS) $(TB)

wave:
	gtkwave waves.vcd &

clean:
	rm -f $(OUT) waves.vcd
