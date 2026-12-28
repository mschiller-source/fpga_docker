# Puts Vivado, Quartus/Questa and Riviera-PRO from the mounted tools directory on PATH and points them at the license
# files.
# Sourced by login shells (/etc/profile.d) and interactive shells (/etc/bash.bashrc).
# The newest installed version of each tool wins; nothing happens if a tool is absent.

[ -n "$FPGA_TOOLS_SOURCED" ] && return 0
export FPGA_TOOLS_SOURCED=1

_fpga_tools="${FPGA_TOOLS_DIR:-/tools}"

# Print the path with the highest version number (the x.y component) among those that exist
_fpga_newest() {
    local p v
    for p in "$@"; do
        [ -e "$p" ] || continue
        v=$(printf '%s\n' "${p#"$_fpga_tools"}" | grep -oE '[0-9]+(\.[0-9]+)+' | head -n 1)
        printf '%s %s\n' "${v:-0}" "$p"
    done | sort -V | tail -n 1 | cut -d' ' -f2-
}

# Each tool may sit directly in <root> or one directory down (e.g. <root>/quartus/altera_lite/...).

# Vivado: <root>/Xilinx/Vivado/<ver> (classic), <root>/Xilinx/<ver>/Vivado (2025.1+)
# or <root>/Vivado/<ver>/Vivado (2025.1+ installed to <root>/Vivado)
_f=$(_fpga_newest "$_fpga_tools"/Xilinx/Vivado/*/settings64.sh \
                  "$_fpga_tools"/Xilinx/*/Vivado/settings64.sh \
                  "$_fpga_tools"/Vivado/*/settings64.sh \
                  "$_fpga_tools"/Vivado/*/Vivado/settings64.sh \
                  "$_fpga_tools"/*/Xilinx/Vivado/*/settings64.sh \
                  "$_fpga_tools"/*/Xilinx/*/Vivado/settings64.sh)
if [ -n "$_f" ]; then
    . "$_f" >/dev/null
    # Wrapper that works around a crash in Vivado's license check, see docker/vivado
    [ -x /usr/local/lib/fpga/bin/vivado ] && export PATH="/usr/local/lib/fpga/bin:$PATH"
fi

# Quartus Prime: <root>/{altera,intelFPGA}[_lite|_pro]/<ver>/quartus
_f=$(_fpga_newest "$_fpga_tools"/altera*/*/quartus "$_fpga_tools"/intelFPGA*/*/quartus \
                  "$_fpga_tools"/*/altera*/*/quartus "$_fpga_tools"/*/intelFPGA*/*/quartus)
if [ -n "$_f" ]; then
    export QUARTUS_ROOTDIR="$_f"
    PATH="$_f/bin:$PATH"
    for _q in "${_f%/quartus}"/questa_f*/bin; do
        [ -d "$_q" ] && PATH="$PATH:$_q"
    done
    export PATH
fi

# Riviera-PRO: <root>/Aldec/Riviera-PRO-<ver>-x64 or <root>/Riviera-PRO-<ver>-x64. VUnit takes it from
# VUNIT_RIVIERAPRO_PATH; a value that is already set stays, if there is a vsim in it. On PATH it goes last,
# because its vsim, vlib and vcom have the same names as Questa's.
_f="${VUNIT_RIVIERAPRO_PATH:+$VUNIT_RIVIERAPRO_PATH/vsim}"
[ -n "$_f" ] && [ -x "$_f" ] || _f=$(_fpga_newest "$_fpga_tools"/Aldec/Riviera-PRO-*/bin/vsim \
                                                 "$_fpga_tools"/Riviera-PRO-*/bin/vsim)
if [ -n "$_f" ]; then
    export VUNIT_RIVIERAPRO_PATH="${_f%/vsim}"
    export PATH="$PATH:$VUNIT_RIVIERAPRO_PATH"
fi

# Altera license: <root>/altera_license.dat. Quartus reads LM_LICENSE_FILE,
# Questa (2023.3 and later) reads SALT_LICENSE_SERVER. Values already set are kept, after ours.
_f="$_fpga_tools/altera_license.dat"
if [ -f "$_f" ]; then
    export LM_LICENSE_FILE="$_f${LM_LICENSE_FILE:+:$LM_LICENSE_FILE}"
    export SALT_LICENSE_SERVER="$_f${SALT_LICENSE_SERVER:+:$SALT_LICENSE_SERVER}"
fi

# Aldec license: <root>/aldec.lic or <root>/Aldec/aldec.lic, read from LM_LICENSE_FILE
for _f in "$_fpga_tools/aldec.lic" "$_fpga_tools/Aldec/aldec.lic"; do
    [ -f "$_f" ] || continue
    case ":${LM_LICENSE_FILE:-}:" in
        *":$_f:"*) ;;
        *) export LM_LICENSE_FILE="$_f${LM_LICENSE_FILE:+:$LM_LICENSE_FILE}" ;;
    esac
    break
done

# Xilinx license: <root>/Xilinx.lic, with the License_Tier:BASIC entries first (Vivado 2026.1
# rejects the file if Vivado_Core_Package comes before them). Only Xilinx tools read XILINXD_LICENSE_FILE, so it
# stays apart from the Altera license. A value already set is kept, after ours.
_f="$_fpga_tools/Xilinx.lic"
if [ -f "$_f" ]; then
    export XILINXD_LICENSE_FILE="$_f${XILINXD_LICENSE_FILE:+:$XILINXD_LICENSE_FILE}"
fi

unset _f _q _fpga_tools
unset -f _fpga_newest
