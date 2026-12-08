cli_sources = files(
  'DBusClient.vala',
  'ArgumentParser.vala',
  'TaskValidator.vala',
  'TaskCreator.vala',
  'OutputFormatter.vala',
  'Main.vala',
)

executable(
  'io.github.skyarse.Planlet.cli',
  cli_sources,
  config_file,
  dependencies: deps,
  install: true,
)
