test_caldav_integration = executable(
    'test-caldav-integration',
    'test-caldav-integration.vala',
    dependencies: [ core_dep, glib_dep ],
    install: false
)

test('caldav-integration', test_caldav_integration, timeout: 60, suite: ['caldav-integration'])

test_cli_sources = [
    'test-cli-runner.vala',
    'cli/test-argument-parser.vala',
    'cli/test-task-validator.vala',
    'cli/test-priority-conversion.vala',
    join_paths(meson.project_source_root(), 'cli', 'ArgumentParser.vala'),
    join_paths(meson.project_source_root(), 'cli', 'TaskValidator.vala')
]

test_cli = executable(
    'test-cli',
    test_cli_sources,
    dependencies: [ core_dep, glib_dep ],
    install: false
)

test('cli', test_cli, timeout: 30, suite: ['cli'])

test_core_sources = [
    'test-core-runner.vala',
    'core/test-item-sorting.vala',
    'core/test-json-utils.vala',
    'core/test-duedate.vala',
    'core/test-date-recognition.vala'
]

test_core = executable(
    'test-core',
    test_core_sources,
    dependencies: [ core_dep, glib_dep ],
    install: false
)

test('core', test_core, timeout: 30, suite: ['core'])

test_database_store = executable(
    'test-database-store',
    'core/test-database-store.vala',
    dependencies: [ core_dep, glib_dep ],
    install: false
)

test('database-store', test_database_store, timeout: 30, suite: ['core'])

test_markdown = executable(
    'test-markdown',
    'core/test-markdown.vala',
    dependencies: [ core_dep ],
    install: false
)

test('markdown', test_markdown, suite: ['core'])

test_caldav_sync = executable(
    'test-caldav-sync',
    'caldav/test-caldav-sync.vala',
    dependencies: [ core_dep, glib_dep ],
    install: false
)

python3_prog = find_program('python3')
test(
    'caldav-sync',
    python3_prog,
    args: [
        join_paths(meson.current_source_dir(), 'caldav', 'run-caldav-suite.py'),
        test_caldav_sync
    ],
    timeout: 60,
    suite: ['caldav']
)
