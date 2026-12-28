# Simulator selection for VUnit, VCST and cocotb, in the current shell:
#   use_nvc | use_ghdl | use_questa | use_riviera    switch simulator
#   which_sim                                        show the current one
# Sourced by login shells (/etc/profile.d) and interactive shells (/etc/bash.bashrc).
# VCST picks its simulator the way VUnit does, from VUNIT_SIMULATOR; SIM is the same
# choice for cocotb's own makefiles. Each simulator compiles into its own directory
# under vunit_out, so switching back and forth needs no clean.

_fpga_find() { command -v "$1"; }
# The first vsim on PATH that is Riviera-PRO's (it has a vsimsa next to it), and the first that is not
_fpga_find_riviera() { type -ap "$1" | while read -r p; do [ -e "${p%/*}/vsimsa" ] && echo "$p" && break; done | grep .; }
_fpga_find_questa()  { type -ap "$1" | while read -r p; do [ -e "${p%/*}/vsimsa" ] || { echo "$p"; break; }; done | grep .; }

# _fpga_use_sim <name> <VUNIT_SIMULATOR> <cocotb SIM> <executable> [<function that finds it>]
_fpga_use_sim() {
    local exe
    if ! exe=$("${5:-_fpga_find}" "$4"); then
        echo "$1 is not available: its $4 is not on PATH" >&2
        return 1
    fi
    export VUNIT_SIMULATOR="$2" SIM="$3"
    # VUnit calls Questa "modelsim" and takes its bin directory from here
    [ "$2" = modelsim ] && export VUNIT_MODELSIM_PATH="${exe%/*}"
    [ "$2" = rivierapro ] && export VUNIT_RIVIERAPRO_PATH="${exe%/*}"
    # Questa and Riviera-PRO both have a vsim, vlib and vcom: the chosen one goes first on PATH
    case "$2" in modelsim|rivierapro) export PATH="${exe%/*}:$PATH" ;; esac
    which_sim
}

use_nvc()    { _fpga_use_sim NVC    nvc      nvc    nvc;  }
use_ghdl()   { _fpga_use_sim GHDL   ghdl     ghdl   ghdl; }
use_questa() { _fpga_use_sim Questa modelsim questa vsim _fpga_find_questa; }
use_riviera() { _fpga_use_sim Riviera-PRO rivierapro riviera vsim _fpga_find_riviera; }

which_sim() {
    case "${VUNIT_SIMULATOR:-}" in
        nvc)      echo "Simulator: NVC ($(nvc --version 2>&1 | head -n 1))" ;;
        ghdl)     echo "Simulator: GHDL ($(ghdl --version 2>&1 | head -n 1))" ;;
        modelsim) echo "Simulator: Questa ($(vsim -version 2>&1 | head -n 1))" ;;
        # Not "vsim -version": Riviera-PRO's can wait for the license
        rivierapro) echo "Simulator: Riviera-PRO (${VUNIT_RIVIERAPRO_PATH:-not found})" ;;
        "")       echo "Simulator: not set, VUnit picks the first one it finds on PATH" ;;
        *)        echo "Simulator: $VUNIT_SIMULATOR" ;;
    esac
}
