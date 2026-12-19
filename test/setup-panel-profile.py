#!/usr/bin/env python3
"""Create a minimal MATE panel profile: one bottom panel with our applet.

Used by the container test to give mate-panel a deterministic layout without
any user interaction.
"""
from gi.repository import Gio, GLib

gen = Gio.Settings.new("org.mate.panel")
gen.set_value("toplevel-id-list", GLib.Variant("as", ["toplevel_0"]))
gen.set_value("object-id-list", GLib.Variant("as", ["nbfc_0"]))

tl = Gio.Settings.new_with_path(
    "org.mate.panel.toplevel", "/org/mate/panel/toplevels/toplevel_0/")
tl.set_string("name", "test-panel")
tl.set_enum("orientation", 4)  # org.mate.panel.PanelOrientation: bottom
tl.set_int("size", 40)
tl.set_int("x", 0)
tl.set_int("y", 0)

obj = Gio.Settings.new_with_path(
    "org.mate.panel.object", "/org/mate/panel/objects/nbfc_0/")
obj.set_enum("object-type", 3)  # org.mate.panel.PanelObjectType: applet
obj.set_string("applet-iid", "NbfcAppletFactory::NbfcApplet")
obj.set_string("toplevel-id", "toplevel_0")
obj.set_int("position", 0)

print("panel profile written")