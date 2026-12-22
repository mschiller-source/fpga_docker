#!/bin/bash
# Checks that one tool works in the dev container: ci/test-tool.sh ghdl|nvc|questa|vivado|quartus
# The simulators run a small VHDL testbench, Vivado builds a K26 bitstream and Quartus
# synthesizes for Cyclone V. Vivado and Questa need their licenses for this.
# Needs the vendor tools mounted at /tools, so it is not part of the GitHub workflow.
set -eo pipefail

tool=$1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"

cat > counter.vhd <<'V'
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity counter is
    port (clk : in std_logic; count : out std_logic_vector(7 downto 0));
end entity;

architecture rtl of counter is
    signal c : unsigned(7 downto 0) := (others => '0');
begin
    c <= c + 1 when rising_edge(clk);
    count <= std_logic_vector(c);
end architecture;
V

cat > tb.vhd <<'V'
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb is
end entity;

architecture sim of tb is
    signal clk   : std_logic := '0';
    signal count : std_logic_vector(7 downto 0);
begin
    dut : entity work.counter port map (clk => clk, count => count);

    process
    begin
        for i in 1 to 10 loop
            wait for 5 ns; clk <= '1';
            wait for 5 ns; clk <= '0';
        end loop;
        assert unsigned(count) = 10 report "wrong count" severity failure;
        report "SIM_PASSED";
        wait;
    end process;
end architecture;
V

simulate() {
    "$@" 2>&1 | tee sim.log
    # A simulator can exit with 0 without having run the testbench to its end
    grep -q SIM_PASSED sim.log
}

case $tool in
    ghdl)
        ghdl --version | head -n 1
        ghdl -a --std=08 counter.vhd tb.vhd
        ghdl -e --std=08 tb
        simulate ghdl -r --std=08 tb
        ;;
    nvc)
        nvc --version | head -n 1
        nvc --std=2008 -a counter.vhd tb.vhd -e tb
        simulate nvc --std=2008 -r tb
        ;;
    questa)
        vsim -version
        vlib work
        vcom -2008 counter.vhd tb.vhd
        simulate vsim -c tb -do 'onbreak {quit -f -code 1}; run -all; quit -f'
        ;;
    vivado)
        cat > build.tcl <<'T'
read_vhdl -vhdl2008 counter.vhd
synth_design -top counter -part xck26-sfvc784-2LV-c
create_clock -period 10 [get_ports clk]
opt_design
place_design
route_design
# No pin assignments in this test design
set_property SEVERITY Warning [get_drc_checks {NSTD-1 UCIO-1}]
write_bitstream counter.bit
T
        vivado -mode batch -source build.tcl
        test -s counter.bit
        ;;
    quartus)
        quartus_sh --version
        # The project name is also the top-level entity
        quartus_map counter --source=counter.vhd --family="Cyclone V" \
            --set=VHDL_INPUT_VERSION=VHDL_2008
        ;;
    *)
        echo "usage: $0 ghdl|nvc|questa|vivado|quartus" >&2
        exit 2
        ;;
esac

echo "$tool: OK"
