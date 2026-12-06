resources = gnome.compile_resources(
  'think-stick-resources',
  'think-stick.gresource.xml',
  source_dir: meson.current_source_dir(),
)

desktop_file = configure_file(
  input: 'io.github.Antux912012.ThinkStick.desktop.in',
  output: 'io.github.Antux912012.ThinkStick.desktop',
  copy: true,
)
install_data(desktop_file, install_dir: get_option('datadir') / 'applications')

metainfo_file = configure_file(
  input: 'io.github.Antux912012.ThinkStick.metainfo.xml.in',
  output: 'io.github.Antux912012.ThinkStick.metainfo.xml',
  copy: true,
)
install_data(metainfo_file, install_dir: get_option('datadir') / 'metainfo')

install_data(
  'io.github.Antux912012.ThinkStick.gschema.xml',
  install_dir: get_option('datadir') / 'glib-2.0' / 'schemas',
)

polkit_conf = configuration_data()
polkit_conf.set('LIBEXECDIR', get_option('prefix') / get_option('libexecdir'))
polkit_file = configure_file(
  input: 'polkit/io.github.Antux912012.ThinkStick.policy.in',
  output: 'io.github.Antux912012.ThinkStick.policy',
  configuration: polkit_conf,
)
install_data(polkit_file, install_dir: get_option('datadir') / 'polkit-1' / 'actions')

install_data(
  'icons/io.github.Antux912012.ThinkStick.svg',
  install_dir: get_option('datadir') / 'icons' / 'hicolor' / 'scalable' / 'apps',
)
install_data(
  'icons/io.github.Antux912012.ThinkStick-symbolic.svg',
  install_dir: get_option('datadir') / 'icons' / 'hicolor' / 'symbolic' / 'apps',
)
install_data(
  'icons/io.github.Antux912012.ThinkStick-enabled-symbolic.svg',
  install_dir: get_option('datadir') / 'icons' / 'hicolor' / 'symbolic' / 'apps',
)
install_data(
  'icons/io.github.Antux912012.ThinkStick-disabled-symbolic.svg',
  install_dir: get_option('datadir') / 'icons' / 'hicolor' / 'symbolic' / 'apps',
)
