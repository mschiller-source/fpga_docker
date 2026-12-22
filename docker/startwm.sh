#!/bin/bash
# XRDP session startup (/etc/xrdp/startwm.sh). bash rather than sh, because
# /etc/profile sources the Vivado settings scripts.
# The image's ENV variables come from /etc/environment through PAM.
. /etc/profile

unset DBUS_SESSION_BUS_ADDRESS
export XDG_SESSION_TYPE=x11 XDG_CURRENT_DESKTOP=XFCE
exec dbus-launch --exit-with-session startxfce4
