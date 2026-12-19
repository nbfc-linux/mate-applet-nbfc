#ifndef NBFC_APPLET_PLUGIN_H_
#define NBFC_APPLET_PLUGIN_H_

#include <gtk/gtk.h>
#include <mate-panel-applet.h>

struct FanData {
  GtkScale* slider;
  GtkToggleButton* toggle;
};

G_BEGIN_DECLS

gboolean NBFC_Applet_Factory(MatePanelApplet* applet, const char* iid, gpointer data);

G_END_DECLS

#endif