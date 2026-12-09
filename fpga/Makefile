VIVADO ?= vivado
export WALLY

.PHONY: all bitstream
all: bitstream

bitstream:
	"$(VIVADO)" -mode batch -source build.tcl -log vivado.log -journal vivado.jou
