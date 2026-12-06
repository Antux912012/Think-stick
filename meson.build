project(
  'io.github.Antux912012.ThinkStick',
  'vala', 'c',
  version: '0.0.2',
  license: 'GPL-3.0-or-later',
  meson_version: '>= 0.62.0',
  default_options: [
    'warning_level=2',
    'c_std=gnu11',
  ]
)

gnome = import('gnome')
i18n = import('i18n')

app_id = 'io.github.Antux912012.ThinkStick'
gettext_package = app_id

glib_dep = dependency('glib-2.0', version: '>= 2.80')
gobject_dep = dependency('gobject-2.0', version: '>= 2.80')
gio_dep = dependency('gio-2.0', version: '>= 2.80')
gtk_dep = dependency('gtk4', version: '>= 4.18')
adw_dep = dependency('libadwaita-1', version: '>= 1.8')
cc = meson.get_compiler('c')
m_dep = cc.find_library('m', required: false)

subdir('data')
subdir('src')
subdir('tests')

install_data(
  'scripts/thinkstick-inhibit-helper',
  install_dir: get_option('libexecdir'),
  install_mode: 'rwxr-xr-x',
)

gnome.post_install(
  glib_compile_schemas: true,
  gtk_update_icon_cache: true,
  update_desktop_database: true,
)
