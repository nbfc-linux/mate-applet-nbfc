gtk = dependency('gtk+-3.0')
mate_panel_applet = dependency('libmatepanelapplet-4.0')

conf = configuration_data()
conf.set_quoted('DATA_DIR',
  join_paths(
    get_option('prefix'),
    get_option('datadir'),
    meson.project_name()))

configure_file(
  input: 'config.h.in',
  output: 'config.h',
  configuration: conf,
)

executable(
    'mate-applet-nbfc',

    [
        'plugin.c',
        'nbfc.c',
        'nxjson.c',
    ],

    dependencies: [
        gtk,
        mate_panel_applet,
    ],

    install: true,
    install_dir: join_paths(
        get_option('libexecdir'),
        'mate-panel',
    ),
)