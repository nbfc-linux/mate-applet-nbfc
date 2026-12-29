#include "plugin.h"

#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <mate-panel-applet.h>

#include "config.h"
#include "log.h"
#include "nbfc.h"

// gdk-pixbuf in Debian ships no ICO loader, so the widget icon is PNG;
// tray.ico stays in the repo for other desktops.
#define NBFC_APPLET_ICON_FILE  DATA_DIR "/tray.png"

struct NBFC_AppletState {
  GtkWidget* image;
  GtkWidget* popup;
  struct FanData fans[NBFC_MAX_FANS];
  bool toggle_suppressed;
  guint icon_size;
};

struct FanUserData {
  struct NBFC_AppletState* state;
  int fan;
};

// Fan speed is whole percent (0-100, step 1): round and clamp defensively
// so a fractional value can never reach the nbfc client — the C counterpart
// of the Math.round+clamp the cinnamon/gnome applets apply at handoff.
// Negated comparisons also catch NaN (which would make the (int) cast UB).
static float Fan_RoundedSpeed(float speed) {
  if (!(speed >= 0.0f))
    return 0.0f;
  if (!(speed <= 100.0f))
    return 100.0f;
  return (float) (int) (speed + 0.5f);
}

static void Fan_CapUtf8(char* s, gsize max_chars) {
  char* p = s;
  gsize count = 0;
  while (*p != '\0' && count < max_chars) {
    ++p;
    while (((unsigned char) *p & 0xC0) == 0x80)
      ++p;
    ++count;
  }
  *p = '\0';
}

static void Fan_SliderChanged(GtkRange* range, gpointer user_data) {
  struct FanUserData* data = user_data;
  const int   fan = data->fan;
  // A GtkScale with step 1 already snaps drag ticks to integers (GTK derives
  // round-digits 0 from step >= 1), but rounding at the handoff keeps the
  // client value integer regardless. Still fires on every drag tick — no
  // change-gating.
  const float val = Fan_RoundedSpeed(gtk_range_get_value(range));

  // check=false: fire and forget. Every drag step fires this at the daemon;
  // reading and validating the reply would only slow the drag path down.
  NBFC_SetFanSpeed(fan, val, false, NULL);

  // Deactivating "Auto" emits "toggled", which would re-send the same speed
  // via Fan_ToggleChanged. Suppress: the slider change is the only request.
  data->state->toggle_suppressed = true;
  gtk_toggle_button_set_active(data->state->fans[fan].toggle, false);
  data->state->toggle_suppressed = false;
}

static void Fan_ToggleChanged(GtkToggleButton* button, gpointer user_data) {
  struct FanUserData* data = user_data;
  if (data->state->toggle_suppressed)
    return;

  const int   fan    = data->fan;
  const bool  active = gtk_toggle_button_get_active(button);
  // -1.0f is the auto sentinel understood by NBFC_SetFanSpeed and must pass
  // through unclamped; only the manual slider speed gets rounded/clamped.
  const float speed  = active ? -1.0f :
    Fan_RoundedSpeed(gtk_range_get_value(GTK_RANGE(data->state->fans[fan].slider)));

  NBFC_SetFanSpeed(fan, speed, false, NULL);
}

static GtkWidget* Fan_CreateControls(struct NBFC_AppletState* state, int fan_index,
    const struct NBFC_FanInfo* fan)
{
  GtkWidget* box;
  GtkWidget* slider;
  GtkWidget* check;
  GtkWidget* name_label;
  GtkWidget* value_label;
  struct FanUserData* user_data;
  char text[128];

  user_data = g_new(struct FanUserData, 1);
  user_data->state = state;
  user_data->fan = fan_index;

  box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 8);

  snprintf(text, sizeof(text), "#%d %s", fan_index, fan->name ? fan->name : "");
  Fan_CapUtf8(text, 20);
  name_label = gtk_label_new(text);

  snprintf(text, sizeof(text), "%d%% / %.2f °C",
      (int) Fan_RoundedSpeed((float) fan->current_speed), fan->temperature);
  value_label = gtk_label_new(text);

  // Range 0..100 with step 1: GTK derives digits/round-digits 0 from a step
  // >= 1, so drag ticks land on the integer grid. The daemon's
  // requested_speed is a raw parsed double and may be fractional or out of
  // range, so snap it before the programmatic set.
  slider = gtk_scale_new_with_range(GTK_ORIENTATION_VERTICAL, 0, 100, 1);
  gtk_range_set_value(GTK_RANGE(slider), Fan_RoundedSpeed((float) fan->requested_speed));
  gtk_scale_set_draw_value(GTK_SCALE(slider), TRUE);
  gtk_scale_set_value_pos(GTK_SCALE(slider), GTK_POS_TOP);
  gtk_widget_set_size_request(slider, 80, 200);

  check = gtk_check_button_new_with_label("Auto");
  gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(check), fan->auto_mode);

  gtk_box_pack_start(GTK_BOX(box), name_label, FALSE, FALSE, 0);
  gtk_box_pack_start(GTK_BOX(box), value_label, FALSE, FALSE, 0);
  gtk_box_pack_start(GTK_BOX(box), slider, TRUE, TRUE, 0);
  gtk_box_pack_start(GTK_BOX(box), check, FALSE, FALSE, 0);
  g_object_set_data_full(G_OBJECT(box), "nbfc-user-data", user_data, g_free);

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

  state->fans[fan_index].toggle = GTK_TOGGLE_BUTTON(check);
  state->fans[fan_index].slider = GTK_SCALE(slider);

  return box;
}

static GtkWidget* NBFC_Applet_CreatePopupWindow(void)
{
  // Mirror the clock applet's calendar popup: TOPLEVEL+UTILITY positions
  // correctly, unlike an override-redirect POPUP window.
  GtkWidget* window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
  gtk_window_set_type_hint(GTK_WINDOW(window), GDK_WINDOW_TYPE_HINT_UTILITY);
  gtk_window_set_decorated(GTK_WINDOW(window), FALSE);
  gtk_window_set_resizable(GTK_WINDOW(window), FALSE);
  gtk_window_set_skip_taskbar_hint(GTK_WINDOW(window), TRUE);
  gtk_window_set_skip_pager_hint(GTK_WINDOW(window), TRUE);
  gtk_window_set_keep_above(GTK_WINDOW(window), TRUE);
  gtk_window_stick(GTK_WINDOW(window));

  return window;
}

static GtkWidget* NBFC_Applet_CreateMessagePopup(const char* message)
{
  GtkWidget* window = NBFC_Applet_CreatePopupWindow();
  GtkWidget* label = gtk_label_new(message);
  gtk_container_add(GTK_CONTAINER(window), label);
  return window;
}

static GtkWidget* NBFC_Applet_CreatePopup(struct NBFC_AppletState* state)
{
  GtkWidget* window;
  GtkWidget* outer;
  GtkWidget* fans_box;
  GtkWidget* notice;
  struct NBFC_ServiceInfo info;
  struct NBFC_Error error;

  if (NBFC_GetServiceStatus(&info, &error) != 0) {
    WARN("Cannot get status: %s", error.message);
    return NBFC_Applet_CreateMessagePopup("NBFC-Linux not running");
  }

  window = NBFC_Applet_CreatePopupWindow();

  outer = gtk_box_new(GTK_ORIENTATION_VERTICAL, 8);
  gtk_container_set_border_width(GTK_CONTAINER(outer), 10);

  if (info.read_only) {
    notice = gtk_label_new("Service is read-only");
    gtk_box_pack_start(GTK_BOX(outer), notice, FALSE, FALSE, 0);
  }

  fans_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 12);
  for (int fan_index = 0; fan_index < info.fan_count; ++fan_index) {
    gtk_box_pack_start(
        GTK_BOX(fans_box),
        Fan_CreateControls(state, fan_index, &info.fans[fan_index]),
        TRUE, TRUE, 0
    );
  }
  gtk_box_pack_start(GTK_BOX(outer), fans_box, TRUE, TRUE, 0);

  NBFC_FreeServiceStatus(&info);

  gtk_container_add(GTK_CONTAINER(window), outer);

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

static gboolean NBFC_Applet_PopupFocusOut(GtkWidget* widget, GdkEventFocus* event, gpointer user_data)
{
  struct NBFC_AppletState* state = user_data;
  if (state->popup != NULL) {
    gtk_widget_destroy(state->popup);
    state->popup = NULL;
  }

  return FALSE;
}

static void NBFC_Applet_PopupDestroyed(GtkWidget* widget, gpointer user_data) {
  struct NBFC_AppletState* state = user_data;
  state->popup = NULL;
}

static gboolean NBFC_Applet_ButtonPress(GtkWidget* widget, GdkEventButton* event, gpointer _data)
{
  struct NBFC_AppletState* state = g_object_get_data(G_OBJECT(widget), "nbfc-state");
  if (event->button != 1 && event->button != 3)
    return FALSE;

  // Close the popup if it's open
  if (state->popup != NULL) {
    gtk_widget_destroy(state->popup);
    state->popup = NULL;
    return TRUE;
  }

  // Create new popup
  state->popup = NBFC_Applet_CreatePopup(state);

  g_signal_connect(
      state->popup,
      "focus-out-event",
      G_CALLBACK(NBFC_Applet_PopupFocusOut),
      state
  );

  g_signal_connect(
      state->popup,
      "destroy",
      G_CALLBACK(NBFC_Applet_PopupDestroyed),
      state
  );

  NBFC_Applet_PositionPopup(state->popup, widget);
  gtk_widget_show_all(state->popup);
  gtk_widget_grab_focus(state->popup);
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
  struct NBFC_AppletState* state = g_object_get_data(G_OBJECT(widget), "nbfc-state");

  if (size <= 0 || (guint) size == state->icon_size)
    return;

  state->icon_size = size;

  GdkPixbuf* pixbuf = NBFC_Applet_LoadIcon(size);
  gtk_image_set_from_pixbuf(GTK_IMAGE(state->image), pixbuf);
  if (pixbuf)
    g_object_unref(pixbuf);
}

static GtkWidget* NBFC_Applet_GetIcon(struct NBFC_AppletState* state) {
  gint width, height;
  gint size = state->icon_size;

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

static void NBFC_Applet_Destroyed(GtkWidget* widget, gpointer _data) {
  struct NBFC_AppletState* state = g_object_get_data(G_OBJECT(widget), "nbfc-state");

  if (state->popup != NULL)
    gtk_widget_destroy(state->popup);
}

static void NBFC_Applet_Construct(MatePanelApplet* applet)
{
  struct NBFC_AppletState* state = g_new0(struct NBFC_AppletState, 1);

  g_object_set_data_full(G_OBJECT(applet), "nbfc-state", state, g_free);

  state->image = NBFC_Applet_GetIcon(state);

  // Break the 1x1 deadlock: demand the panel size up front, the way the
  // wncklet applets do.
  const gint psz = mate_panel_applet_get_size(applet);
  if (psz > 0)
    gtk_widget_set_size_request(GTK_WIDGET(state->image), psz, psz);

  gtk_container_add(GTK_CONTAINER(applet), state->image);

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

  g_signal_connect(
      applet,
      "destroy",
      G_CALLBACK(NBFC_Applet_Destroyed),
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