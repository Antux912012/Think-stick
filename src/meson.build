conf = configuration_data()
conf.set_quoted('APP_ID', app_id)
conf.set_quoted('VERSION', meson.project_version())
conf.set_quoted('GETTEXT_PACKAGE', gettext_package)
conf.set_quoted('LIBEXECDIR', get_option('prefix') / get_option('libexecdir'))
conf.set_quoted('RESOURCE_PATH', '/io/github/Antux912012/ThinkStick')

config_vala = configure_file(
  input: 'config.vala.in',
  output: 'config.vala',
  configuration: conf,
)

core_sources = files(
  'Services/Settings.vala',
  'Services/InputManager.vala',
  'Services/AutostartService.vala',
  'Services/DependencyChecker.vala',
)

core_deps = [
  glib_dep,
  gobject_dep,
  gio_dep,
]

thinkstick_core = static_library(
  'thinkstick_core',
  [config_vala, core_sources],
  dependencies: core_deps,
  install: false,
)

thinkstick_core_dep = declare_dependency(
  link_with: thinkstick_core,
  include_directories: include_directories('.'),
  dependencies: core_deps,
)

app_sources = files(
  'main.vala',
  'Application.vala',
  'Window.vala',
  'Services/StatusNotifierService.vala',
  'Widgets/StickVisualizer.vala',
)

executable(
  'think-stick',
  [app_sources, resources],
  dependencies: [
    thinkstick_core_dep,
    gtk_dep,
    adw_dep,
    m_dep,
  ],
  install: true,
)
