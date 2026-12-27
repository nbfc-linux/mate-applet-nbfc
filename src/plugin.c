#include "plugin.h"

#include <stdint.h>
#include <string.h>
#include <mate-panel-applet.h>

#include "config.h"
#include "log.h"
#include "nbfc.h"

// gdk-pixbuf in Debian ships no ICO loader, so the widget icon is PNG;
// tray.ico stays in the repo for other desktops.
#define NBFC_APPLET_ICON_FILE  DATA_DIR "/tray.png"

static GtkWidget*       NBFC_Applet_Image;
static GtkWidget*       NBFC_Applet_Popup;
static struct FanData   NBFC_Applet_Fans[NBFC_MAX_FANS];
static bool             NBFC_Applet_ToggleSuppressed;
static guint            NBFC_Applet_IconSize;

static void Fan_SliderChanged(GtkRange* range, gpointer user_data) {
  const int   fan = (int) (uintptr_t) user_data;
  const float val = gtk_range_get_value(range);

  // check=false: fire and forget. Every drag step fires this at the daemon;
  // reading and validating the reply would only slow the drag path down.
  NBFC_SetFanSpeed(fan, val, false, NULL);

  // Deactivating "Auto" emits "toggled", which would re-send the same speed
  // via Fan_ToggleChanged. Suppress: the slider change is the only request.
  NBFC_Applet_ToggleSuppressed = true;
  gtk_toggle_button_set_active(NBFC_Applet_Fans[fan].toggle, false);
  NBFC_Applet_ToggleSuppressed = false;
}

static void Fan_ToggleChanged(GtkToggleButton* button, gpointer user_data) {
  if (NBFC_Applet_ToggleSuppressed)
    return;

  const int   fan    = (int) (uintptr_t) user_data;
  const bool  active = gtk_toggle_button_get_active(button);
  const float speed  = active ? -1.0f :
    gtk_range_get_value(GTK_RANGE(NBFC_Applet_Fans[fan].slider));

  NBFC_SetFanSpeed(fan, speed, false, NULL);
}

static GtkWidget* Fan_CreateControls(int fan_index, float speed, bool auto_mode)
{
  GtkWidget* box;
  GtkWidget* slider;
  GtkWidget* check;
  const gpointer user_data = (gpointer) (uintptr_t) fan_index;

  box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 8);

  slider = gtk_scale_new_with_range(GTK_ORIENTATION_VERTICAL, 0, 100, 1);
  gtk_range_set_value(GTK_RANGE(slider), speed);
  gtk_scale_set_draw_value(GTK_SCALE(slider), TRUE);
  gtk_scale_set_value_pos(GTK_SCALE(slider), GTK_POS_TOP);
  gtk_widget_set_size_request(slider, 80, 200);

  check = gtk_check_button_new_with_label("Auto");
  gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(check), auto_mode);

  gtk_box_pack_start(GTK_BOX(box), slider, TRUE, TRUE, 0);
  gtk_box_pack_start(GTK_BOX(box), check, FALSE, FALSE, 0);

  g_signal_connect(
      slider,
      "value-changed",
      G_CALLBACK(Fan_SliderChanged),
      user_data
  );

  g_signal_connect(
      check,
      "toggled",
      G_CALLBACK(Fan_ToggleChanged),
      user_data
  );

  NBFC_Applet_Fans[fan_index].toggle = GTK_TOGGLE_BUTTON(check);
  NBFC_Applet_Fans[fan_index].slider = GTK_SCALE(slider);

  return box;
}

static GtkWidget* NBFC_Applet_CreatePopup(void)
{
  GtkWidget* box;
  GtkWidget* window = NULL;
  struct NBFC_ServiceInfo info;
  struct NBFC_Error error;

  if (NBFC_GetServiceStatus(&info, &error) != 0) {
    WARN("Cannot get status: %s", error.message);
    return NULL;
  }

  // Mirror the clock applet's calendar popup: TOPLEVEL+UTILITY positions
  // correctly, unlike an override-redirect POPUP window.
  window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
  gtk_window_set_type_hint(GTK_WINDOW(window), GDK_WINDOW_TYPE_HINT_UTILITY);
  gtk_window_set_decorated(GTK_WINDOW(window), FALSE);
  gtk_window_set_resizable(GTK_WINDOW(window), FALSE);
  gtk_window_set_skip_taskbar_hint(GTK_WINDOW(window), TRUE);
  gtk_window_set_skip_pager_hint(GTK_WINDOW(window), TRUE);
  gtk_window_set_keep_above(GTK_WINDOW(window), TRUE);
  gtk_window_stick(GTK_WINDOW(window));

  box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12);
  gtk_container_set_border_width(GTK_CONTAINER(box), 10);

  for (int fan_index = 0; fan_index < info.fan_count; ++fan_index) {
    gtk_box_pack_start(
        GTK_BOX(box),
        Fan_CreateControls(
            fan_index,
            (float) info.fans[fan_index].requested_speed,
            info.fans[fan_index].auto_mode),
        TRUE, TRUE, 0
    );
  }

  NBFC_FreeServiceStatus(&info);

  gtk_container_add(GTK_CONTAINER(window), box);

  return window;
}

// Position the popup on the side of the applet facing the screen interior.
// MATE names the orientations inverted from the panel position: DOWN = panel
// at top, UP = panel at bottom, RIGHT = panel at left, LEFT = panel at right.
static void NBFC_Applet_PositionPopup(GtkWidget* popup, GtkWidget* applet)
{
  GdkWindow* win = gtk_widget_get_window(applet);
  GtkAllocation allocation;
  GtkRequisition requisition;
  GdkScreen* screen;
  int x = 0, y = 0, w = 0, h = 0;

  if (! win)
    return;

  // Root-window coordinates, even for the plug-embedded applet window.
  gdk_window_get_origin(win, &x, &y);

  gtk_widget_get_allocation(applet, &allocation);
  gtk_widget_get_preferred_size(popup, &requisition, NULL);

  w = requisition.width;
  h = requisition.height;

  screen = gtk_widget_get_screen(applet);

  switch (mate_panel_applet_get_orient(MATE_PANEL_APPLET(applet))) {
  case MATE_PANEL_APPLET_ORIENT_DOWN:
    y += allocation.height;
    if (x + w > gdk_screen_get_width(screen))
      x -= (x + w) - gdk_screen_get_width(screen);
    break;
  case MATE_PANEL_APPLET_ORIENT_UP:
    y -= h;
    if (x + w > gdk_screen_get_width(screen))
      x -= (x + w) - gdk_screen_get_width(screen);
    break;
  case MATE_PANEL_APPLET_ORIENT_RIGHT:
    x += allocation.width;
    if (x + w > gdk_screen_get_width(screen))
      x -= (x + w) - gdk_screen_get_width(screen);
    if (y + h > gdk_screen_get_height(screen))
      y -= (y + h) - gdk_screen_get_height(screen);
    break;
  case MATE_PANEL_APPLET_ORIENT_LEFT:
    x -= w;
    if (x < 0)
      x = 0;
    if (y + h > gdk_screen_get_height(screen))
      y -= (y + h) - gdk_screen_get_height(screen);
    break;
  }

  gtk_window_move(GTK_WINDOW(popup), x, y);
}

static gboolean NBFC_Applet_PopupFocusOut(GtkWidget* widget, GdkEventFocus* event, gpointer _data)
{
  if (NBFC_Applet_Popup != NULL) {
    gtk_widget_destroy(NBFC_Applet_Popup);
    NBFC_Applet_Popup = NULL;
  }

  return FALSE;
}

static void NBFC_Applet_PopupDestroyed(GtkWidget* widget, gpointer _data) {
  NBFC_Applet_Popup = NULL;
}

static gboolean NBFC_Applet_ButtonPress(GtkWidget* widget, GdkEventButton* event, gpointer _data)
{
  if (event->button != 1)
    return FALSE;

  // Close the popup if it's open
  if (NBFC_Applet_Popup != NULL) {
    gtk_widget_destroy(NBFC_Applet_Popup);
    NBFC_Applet_Popup = NULL;
    return TRUE;
  }

  // Create new popup
  NBFC_Applet_Popup = NBFC_Applet_CreatePopup();
  if (! NBFC_Applet_Popup)
    return TRUE;

  g_signal_connect(
      NBFC_Applet_Popup,
      "focus-out-event",
      G_CALLBACK(NBFC_Applet_PopupFocusOut),
      NULL
  );

  g_signal_connect(
      NBFC_Applet_Popup,
      "destroy",
      G_CALLBACK(NBFC_Applet_PopupDestroyed),
      NULL
  );

  NBFC_Applet_PositionPopup(NBFC_Applet_Popup, widget);
  gtk_widget_show_all(NBFC_Applet_Popup);
  gtk_widget_grab_focus(NBFC_Applet_Popup);
  return TRUE;
}

static GdkPixbuf* NBFC_Applet_LoadIcon(gint size) {
  GError* error = NULL;
  GdkPixbuf* pixbuf = gdk_pixbuf_new_from_file_at_size(
      NBFC_APPLET_ICON_FILE, size, size, &error);
  if (! pixbuf) {
    WARN("Failed to load icon %s: %s", NBFC_APPLET_ICON_FILE, error ? error->message : "unknown error");
    if (error)
      g_error_free(error);
  }

  return pixbuf;
}

// Panel resize rescales the icon: the MATE counterpart of XFCE's
// "size-changed" signal. The icon follows the configured panel size,
// not the raw allocation (see below).
static void NBFC_Applet_SizeAllocate(GtkWidget* widget, GdkRectangle* allocation, gpointer _data)
{
  // The panel may hand us a 1x1 slot before anything is mapped; trusting the
  // raw allocation would pin the icon at one pixel forever, so size from the
  // configured panel size instead.
  const gint size = mate_panel_applet_get_size(MATE_PANEL_APPLET(widget));

  if (size <= 0 || (guint) size == NBFC_Applet_IconSize)
    return;

  NBFC_Applet_IconSize = size;

  GdkPixbuf* pixbuf = NBFC_Applet_LoadIcon(size);
  gtk_image_set_from_pixbuf(GTK_IMAGE(NBFC_Applet_Image), pixbuf);
  if (pixbuf)
    g_object_unref(pixbuf);
}

static GtkWidget* NBFC_Applet_GetIcon(void) {
  gint width, height;
  gint size = NBFC_Applet_IconSize;

  if (size <= 0) {
    gtk_icon_size_lookup(GTK_ICON_SIZE_BUTTON, &width, &height);
    size = width;
  }

  GdkPixbuf* pixbuf = NBFC_Applet_LoadIcon(size);
  GtkWidget* image = gtk_image_new_from_pixbuf(pixbuf);
  if (pixbuf)
    g_object_unref(pixbuf);

  return image;
}

static void NBFC_Applet_Construct(MatePanelApplet* applet)
{
  NBFC_Applet_Image = NBFC_Applet_GetIcon();

  // Break the 1x1 deadlock: demand the panel size up front, the way the
  // wncklet applets do.
  const gint psz = mate_panel_applet_get_size(applet);
  if (psz > 0)
    gtk_widget_set_size_request(GTK_WIDGET(NBFC_Applet_Image), psz, psz);

  gtk_container_add(GTK_CONTAINER(applet), NBFC_Applet_Image);

  g_signal_connect(
      applet,
      "button-press-event",
      G_CALLBACK(NBFC_Applet_ButtonPress),
      NULL
  );

  g_signal_connect(
      applet,
      "size-allocate",
      G_CALLBACK(NBFC_Applet_SizeAllocate),
      NULL
  );

  gtk_widget_show_all(GTK_WIDGET(applet));
}

gboolean NBFC_Applet_Factory(MatePanelApplet* applet, const char* iid, gpointer _data)
{
  NBFC_Applet_Construct(applet);
  return TRUE;
}

MATE_PANEL_APPLET_OUT_PROCESS_FACTORY("NbfcAppletFactory", PANEL_TYPE_APPLET, "NBFC", NBFC_Applet_Factory, NULL)