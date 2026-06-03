#!/usr/bin/env dart

import 'dart:convert';
import 'dart:io';

class MonitoredProject {
  const MonitoredProject({
    required this.name,
    required this.projectId,
    required this.apiKey,
    required this.appId,
    required this.messagingSenderId,
    required this.authDomain,
    required this.storageBucket,
  });

  final String name;
  final String projectId;
  final String apiKey;
  final String appId;
  final String messagingSenderId;
  final String authDomain;
  final String storageBucket;

  bool get hasRequiredConfig =>
      projectId.isNotEmpty &&
      apiKey.isNotEmpty &&
      appId.isNotEmpty &&
      messagingSenderId.isNotEmpty;
}

const List<_RequiredService> _requiredServices = <_RequiredService>[
  _RequiredService(
    service: 'firestore.googleapis.com',
    label: 'Cloud Firestore',
    reason: 'ARM telemetry issues and cases are stored in Firestore.',
  ),
  _RequiredService(
    service: 'storage.googleapis.com',
    label: 'Cloud Storage',
    reason: 'ARM screenshots and other evidence assets are stored in Cloud Storage.',
  ),
  _RequiredService(
    service: 'identitytoolkit.googleapis.com',
    label: 'Firebase Authentication',
    reason: 'Google sign-in and ID tokens depend on Firebase Auth / Identity Toolkit.',
  ),
];

Future<void> main(List<String> args) async {
  final ParsedArguments parsed = _parseArguments(args);
  if (parsed.showHelp) {
    _printHelp();
    return;
  }

  final File projectsFile = File(parsed.projectsFile ?? _defaultProjectsFile().path);

  _requireCommand('gcloud');

  final String activeAccount = await _activeGcloudAccount();
  if (activeAccount.isEmpty) {
    stderr.writeln(
      'No active gcloud account found. Run `gcloud auth login` or `gcloud auth application-default login` first.',
    );
    exitCode = 1;
    return;
  }

  if (!projectsFile.existsSync()) {
    stderr.writeln('Projects file not found: ${projectsFile.path}');
    exitCode = 1;
    return;
  }

  final List<MonitoredProject> projects = _loadProjects(projectsFile);
  if (projects.isEmpty) {
    stderr.writeln('No target projects found in ${projectsFile.path}');
    exitCode = 1;
    return;
  }

  _banner(
    'Preparing ${projects.length} monitored project${projects.length == 1 ? '' : 's'} using ${projectsFile.path}',
  );
  stdout.writeln('Active gcloud account: $activeAccount');
  stdout.writeln(
    'This script checks Firebase-side prerequisites for each monitored project and asks before it enables missing services or creates missing infrastructure.',
  );
  stdout.writeln('It does not modify monitored-project app code or console registry data.');
  stdout.writeln('');

  for (final MonitoredProject project in projects) {
    if (parsed.projectFilter.isNotEmpty &&
        !parsed.projectFilter.contains(project.name) &&
        !parsed.projectFilter.contains(project.projectId)) {
      continue;
    }
    await _prepareProject(project);
  }
}

Future<void> _prepareProject(MonitoredProject project) async {
  _banner('Project: ${project.name} (${project.projectId})');
  stdout.writeln('Auth domain: ${project.authDomain.isEmpty ? '(not set)' : project.authDomain}');
  stdout.writeln(
    'Storage bucket: ${project.storageBucket.isEmpty ? '(not set)' : project.storageBucket}',
  );

  if (!project.hasRequiredConfig) {
    final List<String> missingFields = <String>[
      if (project.projectId.isEmpty) 'projectId',
      if (project.apiKey.isEmpty) 'apiKey',
      if (project.appId.isEmpty) 'appId',
      if (project.messagingSenderId.isEmpty) 'messagingSenderId',
    ];
    _warn('Missing required Firebase config fields: ${missingFields.join(', ')}');
    _warn('Add these values to the project entry before rerunning this script.');
    stdout.writeln('');
    return;
  }

  _ok('Required Firebase client config fields are present.');

  final Set<String> enabledServices = await _enabledServices(project.projectId);
  for (final _RequiredService entry in _requiredServices) {
    if (enabledServices.contains(entry.service)) {
      _ok('${entry.label}: ${entry.service} is enabled.');
      continue;
    }

    _missing('${entry.label}: ${entry.service} is not enabled.');
    _info(entry.reason);
    if (await _askYesNo('Enable ${entry.label} for ${project.projectId} now?')) {
      await _runGcloud(
        <String>[
          'services',
          'enable',
          entry.service,
          '--project',
          project.projectId,
          '--quiet',
        ],
      );
      _ok('${entry.label} enabled.');
    } else {
      _warn('${entry.label} left disabled.');
    }
  }

  if (await _firestoreDatabaseExists(project.projectId)) {
    _ok('Firestore database exists.');
  } else {
    _missing('Firestore database not found.');
    if (await _askYesNo('Create a native Firestore database for ${project.projectId} now?')) {
      final String location = await _askText(
        'Firestore location to use (for example nam5 or us-central1):',
      );
      if (location.trim().isEmpty) {
        _warn('No location provided, so the database was not created.');
      } else {
        await _runGcloud(
          <String>[
            'firestore',
            'databases',
            'create',
            '--project',
            project.projectId,
            '--location',
            location.trim(),
          ],
        );
        _ok('Firestore database created.');
      }
    } else {
      _warn('Firestore database creation was declined.');
    }
  }

  if (project.storageBucket.isNotEmpty) {
    if (await _storageBucketExists(project.projectId, project.storageBucket)) {
      _ok('Storage bucket exists and is reachable.');
    } else {
      _missing('Storage bucket not found or not reachable: gs://${project.storageBucket}');
      if (await _askYesNo('Create bucket gs://${project.storageBucket} now?')) {
        final String location = await _askText(
          'Cloud Storage location to use (for example us or us-central1):',
        );
        if (location.trim().isEmpty) {
          _warn('No location provided, so the bucket was not created.');
        } else {
          await _runGcloud(
            <String>[
              'storage',
              'buckets',
              'create',
              'gs://${project.storageBucket}',
              '--project',
              project.projectId,
              '--location',
              location.trim(),
              '--uniform-bucket-level-access',
              '--public-access-prevention',
            ],
          );
          _ok('Storage bucket created.');
        }
      } else {
        _warn('Storage bucket creation was declined.');
      }
    }
  } else {
    _warn(
      'No storage bucket is configured, so screenshot/evidence asset reads cannot be validated yet.',
    );
  }

  stdout.writeln('');
  _info('Summary of actions for this project:');
  _info(' - Verified the Firebase client config needed by the monitored app.');
  _info(' - Checked required Firebase/Google Cloud services.');
  _info(' - Ensured Firestore exists, or offered to create it.');
  _info(' - Checked the configured Storage bucket, or offered to create it.');
  _info(' - Left app-specific telemetry rules and instrumentation untouched.');
  stdout.writeln('');
}

List<MonitoredProject> _loadProjects(File file) {
  final Object? decoded = jsonDecode(file.readAsStringSync());
  final List<MapEntry<String, Object?>> entries = <MapEntry<String, Object?>>[];

  if (decoded is Map) {
    final Map<String, Object?> projects = decoded.map<String, Object?>(
      (Object? key, Object? value) => MapEntry<String, Object?>(
        key.toString(),
        value,
      ),
    );
    entries.addAll(projects.entries);
  } else if (decoded is List<Object?>) {
    for (final Object? item in decoded) {
      if (item is Map) {
        final Map<String, Object?> config = item.map<String, Object?>(
          (Object? key, Object? value) => MapEntry<String, Object?>(
            key.toString(),
            value,
          ),
        );
        final String name =
            (config['name'] as String? ?? config['projectId'] as String? ?? '').trim();
        entries.add(MapEntry<String, Object?>(name, config));
      }
    }
  } else {
    throw FormatException('Unsupported projects file structure.');
  }

  return entries.map((MapEntry<String, Object?> entry) {
    final Object? rawConfig = entry.value;
    final Map<String, Object?> config = rawConfig is Map
        ? rawConfig.map<String, Object?>(
            (Object? key, Object? value) => MapEntry<String, Object?>(
              key.toString(),
              value,
            ),
          )
        : <String, Object?>{};
    return MonitoredProject(
      name: entry.key,
      projectId: _stringValue(config['projectId']),
      apiKey: _stringValue(config['apiKey']),
      appId: _stringValue(config['appId']),
      messagingSenderId: _stringValue(config['messagingSenderId']),
      authDomain: _stringValue(config['authDomain']),
      storageBucket: _stringValue(config['storageBucket']),
    );
  }).toList();
}

Future<Set<String>> _enabledServices(String projectId) async {
  final ProcessResult result = await Process.run(
    'gcloud',
    <String>[
      'services',
      'list',
      '--enabled',
      '--project',
      projectId,
      '--format=value(name)',
    ],
    runInShell: true,
  );
  if (result.exitCode != 0) {
    return <String>{};
  }
  return (result.stdout as String)
      .split('\n')
      .map((String line) => line.trim())
      .where((String line) => line.isNotEmpty)
      .toSet();
}

Future<bool> _firestoreDatabaseExists(String projectId) async {
  final ProcessResult result = await Process.run(
    'gcloud',
    <String>[
      'firestore',
      'databases',
      'describe',
      '--project',
      projectId,
      '--format=json',
    ],
    runInShell: true,
  );
  return result.exitCode == 0;
}

Future<bool> _storageBucketExists(String projectId, String bucket) async {
  final ProcessResult result = await Process.run(
    'gcloud',
    <String>[
      'storage',
      'buckets',
      'describe',
      'gs://$bucket',
      '--project',
      projectId,
      '--format=json',
    ],
    runInShell: true,
  );
  return result.exitCode == 0;
}

Future<void> _runGcloud(List<String> args) async {
  stdout.writeln('--> gcloud ${args.join(' ')}');
  final Process process = await Process.start(
    'gcloud',
    args,
    runInShell: true,
    mode: ProcessStartMode.inheritStdio,
  );
  final int exitCode = await process.exitCode;
  if (exitCode != 0) {
    throw ProcessException('gcloud', args, 'Command failed with exit code $exitCode');
  }
}

Future<String> _activeGcloudAccount() async {
  final ProcessResult result = await Process.run(
    'gcloud',
    <String>[
      'auth',
      'list',
      '--filter=status:ACTIVE',
      '--format=value(account)',
    ],
    runInShell: true,
  );
  if (result.exitCode != 0) {
    return '';
  }
  return (result.stdout as String).trim();
}

Future<bool> _askYesNo(String prompt) async {
  while (true) {
    stdout.write('$prompt [y/N] ');
    final String answer = stdin.readLineSync()?.trim().toLowerCase() ?? '';
    if (answer.isEmpty || answer == 'n' || answer == 'no') {
      return false;
    }
    if (answer == 'y' || answer == 'yes') {
      return true;
    }
    stdout.writeln('Please answer y or n.');
  }
}

Future<String> _askText(String prompt) async {
  stdout.write('$prompt ');
  return stdin.readLineSync() ?? '';
}

void _printHelp() {
  stdout.writeln(
    'Usage: dart tool/prepare_monitored_projects.dart [--projects-file PATH] [--project NAME_OR_ID]',
  );
  stdout.writeln('');
  stdout.writeln('Examples:');
  stdout.writeln('  dart tool/prepare_monitored_projects.dart');
  stdout.writeln('  dart tool/prepare_monitored_projects.dart --project "Zeaus Marketing"');
}

ParsedArguments _parseArguments(List<String> args) {
  final Set<String> projectFilter = <String>{};
  String? projectsFile;
  bool showHelp = false;

  for (int index = 0; index < args.length; index += 1) {
    final String arg = args[index];
    if (arg == '--projects-file') {
      if (index + 1 >= args.length) {
        throw FormatException('Missing value after --projects-file');
      }
      projectsFile = args[++index];
    } else if (arg == '--project') {
      if (index + 1 >= args.length) {
        throw FormatException('Missing value after --project');
      }
      projectFilter.add(args[++index]);
    } else if (arg == '--help' || arg == '-h') {
      showHelp = true;
    } else {
      throw FormatException('Unknown argument: $arg');
    }
  }

  return ParsedArguments(
    projectsFile: projectsFile,
    projectFilter: projectFilter,
    showHelp: showHelp,
  );
}

File _defaultProjectsFile() {
  final Directory scriptDirectory = File.fromUri(Platform.script).parent;
  return File(
    '${scriptDirectory.parent.path}${Platform.pathSeparator}projects.json',
  );
}

String _stringValue(Object? value) {
  return value?.toString().trim() ?? '';
}

void _requireCommand(String command) {
  final ProcessResult result = Process.runSync(
    command,
    <String>['--version'],
    runInShell: true,
  );
  if (result.exitCode != 0) {
    stderr.writeln('Required command not found: $command');
    exit(1);
  }
}

void _banner(String message) {
  stdout.writeln('');
  stdout.writeln('============================================================');
  stdout.writeln(message);
  stdout.writeln('============================================================');
}

void _info(String message) => stdout.writeln('[info] $message');

void _ok(String message) => stdout.writeln('[ok] $message');

void _warn(String message) => stdout.writeln('[warn] $message');

void _missing(String message) => stdout.writeln('[missing] $message');

class _RequiredService {
  const _RequiredService({
    required this.service,
    required this.label,
    required this.reason,
  });

  final String service;
  final String label;
  final String reason;
}

class ParsedArguments {
  const ParsedArguments({
    required this.projectsFile,
    required this.projectFilter,
    required this.showHelp,
  });

  final String? projectsFile;
  final Set<String> projectFilter;
  final bool showHelp;
}
