project(
    'mate-applet-nbfc',
    'c',
    version: '1.0.0',
    meson_version: '>=0.60'
)

subdir('src')

# get_option() for built-in dir options yields prefix-relative paths
# (e.g. 'libexec'); the desktop/service files need absolute ones.
applet_location = join_paths(
    get_option('prefix'),
    get_option('libexecdir'),
    'mate-panel',
    'mate-applet-nbfc',
)

conf = configuration_data()
conf.set('NBFC_APPLET_LOCATION', applet_location)

configure_file(
  input: 'org.mate.panel.NbfcApplet.mate-panel-applet.desktop.in',
  output: 'org.mate.panel.NbfcApplet.mate-panel-applet',
  configuration: conf,
  install: true,
  install_dir: join_paths(get_option('datadir'), 'mate-panel', 'applets'),
)

configure_file(
  input: 'org.mate.panel.applet.NbfcAppletFactory.service.in',
  output: 'org.mate.panel.applet.NbfcAppletFactory.service',
  configuration: conf,
  install: true,
  install_dir: join_paths(get_option('datadir'), 'dbus-1', 'services'),
)

install_data(
    'tray.png',
    install_dir: join_paths(
        get_option('datadir'),
        meson.project_name(),
    ),
)

foreach size : ['16', '24', '32', '48']
  install_data(
      'icons/' + size + 'x' + size + '/apps/mate-applet-nbfc.png',
      install_dir: join_paths(
          get_option('datadir'),
          'icons',
          'hicolor',
          size + 'x' + size,
          'apps',
      ),
  )
endforeach