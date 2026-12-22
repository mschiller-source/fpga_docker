# Simulator selection for VUnit, VCST and cocotb, in the current shell:
#   use_nvc | use_ghdl | use_questa    switch simulator
#   which_sim                          show the current one
# Sourced by login shells (/etc/profile.d) and interactive shells (/etc/bash.bashrc).
# VCST picks its simulator the way VUnit does, from VUNIT_SIMULATOR; SIM is the same
# choice for cocotb's own makefiles. Each simulator compiles into its own directory
# under vunit_out, so switching back and forth needs no clean.

# _fpga_use_sim <name> <VUNIT_SIMULATOR> <cocotb SIM> <executable>
_fpga_use_sim() {
    local exe
    if ! exe=$(command -v "$4"); then
        echo "$1 is not available: $4 is not on PATH" >&2
        return 1
    fi
    export VUNIT_SIMULATOR="$2" SIM="$3"
    # VUnit calls Questa "modelsim" and takes its bin directory from here
    [ "$2" = modelsim ] && export VUNIT_MODELSIM_PATH="${exe%/*}"
    which_sim
}

use_nvc()    { _fpga_use_sim NVC    nvc      nvc    nvc;  }
use_ghdl()   { _fpga_use_sim GHDL   ghdl     ghdl   ghdl; }
use_questa() { _fpga_use_sim Questa modelsim questa vsim; }

which_sim() {
    case "${VUNIT_SIMULATOR:-}" in
        nvc)      echo "Simulator: NVC ($(nvc --version 2>&1 | head -n 1))" ;;
        ghdl)     echo "Simulator: GHDL ($(ghdl --version 2>&1 | head -n 1))" ;;
        modelsim) echo "Simulator: Questa ($(vsim -version 2>&1 | head -n 1))" ;;
        "")       echo "Simulator: not set, VUnit picks the first one it finds on PATH" ;;
        *)        echo "Simulator: $VUNIT_SIMULATOR" ;;
    esac
}
