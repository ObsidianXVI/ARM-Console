import 'package:arm_console/src/features/arm_data/data/arm_telemetry_gateway.dart';
import 'package:arm_console/src/features/auth/auth_controller.dart';
import 'package:arm_console/src/features/auth/data/access_repository.dart';
import 'package:arm_console/src/features/auth/data/auth_gateway.dart';
import 'package:arm_console/src/features/auth/domain/auth_models.dart';
import 'package:arm_console/src/features/projects/data/project_repository.dart';
import 'package:arm_console/src/features/projects/domain/project_models.dart';
import 'package:arm_console/src/features/projects/project_connection_validator.dart';
import 'package:arm_console/src/features/projects/project_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ProjectController', () {
    test('superuser sessions default to all visible projects', () async {
      final AuthController authController = AuthController(
        authGateway: InMemoryAuthGateway(
          initialIdentity: const AuthIdentity(
            uid: 'developer-1',
            email: 'dev@example.com',
            claims: <String, Object?>{'arm_console_superuser': true},
          ),
          allowInteractiveSignIn: false,
        ),
        accessRepository: const InMemoryAccessRepository(),
      );
      final ProjectController projectController = ProjectController(
        authController: authController,
        projectRepository: InMemoryProjectRepository(
          initialProjects: _seedProjects,
        ),
        connectionValidator: const InMemoryProjectConnectionValidator(),
      );
      addTearDown(authController.dispose);
      addTearDown(projectController.dispose);

      await authController.start();
      projectController.start();
      await Future<void>.delayed(Duration.zero);

      expect(projectController.canManageProjects, isTrue);
      expect(projectController.isAllProjectsSelected, isTrue);
      expect(projectController.selectionLabel, 'All projects');
      expect(projectController.visibleProjects.length, 2);
    });

    test('project-scoped sessions stay filtered to allowed projects', () async {
      final AuthController authController = AuthController(
        authGateway: InMemoryAuthGateway(
          initialIdentity: const AuthIdentity(
            uid: 'admin-1',
            email: 'ops@example.com',
            claims: <String, Object?>{},
          ),
          allowInteractiveSignIn: false,
        ),
        accessRepository: const InMemoryAccessRepository(
          projectRolesByEmail: <String, Map<String, ProjectAccessRole>>{
            'ops@example.com': <String, ProjectAccessRole>{
              'core-platform': ProjectAccessRole.viewer,
            },
          },
        ),
      );
      final ProjectController projectController = ProjectController(
        authController: authController,
        projectRepository: InMemoryProjectRepository(
          initialProjects: _seedProjects,
        ),
        connectionValidator: const InMemoryProjectConnectionValidator(),
      );
      addTearDown(authController.dispose);
      addTearDown(projectController.dispose);

      await authController.start();
      projectController.start();
      await Future<void>.delayed(Duration.zero);

      expect(projectController.canManageProjects, isFalse);
      expect(
        projectController.visibleProjects
            .map((ConsoleProject item) => item.id)
            .toList(),
        <String>['core-platform'],
      );
      expect(projectController.selectedProject?.id, 'core-platform');
      expect(projectController.selectionLabel, 'Core platform · Production');
    });

    test(
      'superuser save persists project selection and validation summary',
      () async {
        final AuthController authController = AuthController(
          authGateway: InMemoryAuthGateway(
            initialIdentity: const AuthIdentity(
              uid: 'developer-2',
              email: 'dev@example.com',
              claims: <String, Object?>{'arm_console_superuser': true},
            ),
            allowInteractiveSignIn: false,
          ),
          accessRepository: const InMemoryAccessRepository(),
        );
        final InMemoryProjectRepository repository =
            InMemoryProjectRepository();
        final ProjectController projectController = ProjectController(
          authController: authController,
          projectRepository: repository,
          connectionValidator: const InMemoryProjectConnectionValidator(),
        );
        addTearDown(authController.dispose);
        addTearDown(projectController.dispose);

        await authController.start();
        projectController.start();
        await Future<void>.delayed(Duration.zero);

        final bool saved = await projectController.saveDraft(
          ProjectDraft(
            id: 'new-monitor',
            name: 'New monitor',
            environment: ProjectEnvironment.staging,
            description: 'Freshly onboarded project.',
            firebaseConfig: const ProjectFirebaseConfig(
              apiKey: 'api-key',
              appId: 'app-id',
              messagingSenderId: 'sender-id',
              projectId: 'new-monitor-staging',
            ),
            developerEmails: const <String>['ops@example.com'],
            viewerEmails: const <String>[],
          ),
        );

        expect(saved, isTrue);
        expect(projectController.selectedProject?.id, 'new-monitor');
        expect(projectController.noticeMessage, contains('Saved New monitor'));
        expect(
          (await repository.listProjects()).map(
            (ConsoleProject item) => item.id,
          ),
          contains('new-monitor'),
        );
      },
    );

    test(
      'telemetry scope excludes monitored projects whose reads are denied',
      () async {
        final AuthController authController = AuthController(
          authGateway: InMemoryAuthGateway(
            initialIdentity: const AuthIdentity(
              uid: 'developer-3',
              email: 'dev@example.com',
              claims: <String, Object?>{'arm_console_superuser': true},
            ),
            allowInteractiveSignIn: false,
          ),
          accessRepository: const InMemoryAccessRepository(),
        );
        final ProjectController projectController = ProjectController(
          authController: authController,
          projectRepository: InMemoryProjectRepository(
            initialProjects: const <ConsoleProject>[
              ConsoleProject(
                id: 'readable-project',
                name: 'Readable project',
                environment: ProjectEnvironment.production,
                firebaseConfig: ProjectFirebaseConfig(
                  apiKey: 'AIza-readable',
                  appId: '1:123:web:readable',
                  messagingSenderId: '123',
                  projectId: 'readable-project',
                ),
                developerEmails: <String>[],
                viewerEmails: <String>[],
                isReadOnlyConsole: true,
                connectionState: ProjectConnectionState.unknown(),
              ),
              ConsoleProject(
                id: 'blocked-project',
                name: 'Blocked project',
                environment: ProjectEnvironment.production,
                firebaseConfig: ProjectFirebaseConfig(
                  apiKey: 'AIza-blocked',
                  appId: '1:456:web:blocked',
                  messagingSenderId: '456',
                  projectId: 'blocked-project',
                ),
                developerEmails: <String>[],
                viewerEmails: <String>[],
                isReadOnlyConsole: true,
                connectionState: ProjectConnectionState.unknown(),
              ),
            ],
          ),
          connectionValidator: const InMemoryProjectConnectionValidator(),
          telemetryGateway: _RestrictedTelemetryGateway(),
        );
        addTearDown(authController.dispose);
        addTearDown(projectController.dispose);

        await authController.start();
        projectController.start();
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(
          projectController.telemetryProjects
              .map((ConsoleProject item) => item.id)
              .toList(),
          <String>['readable-project'],
        );
        expect(projectController.hasTelemetryRestrictedProjects, isTrue);
        expect(
          projectController.telemetryRestrictionMessage,
          contains('Blocked project (permission-denied)'),
        );
      },
    );

    test(
      'project-scoped subscriptions request only assigned project ids',
      () async {
        final AuthController authController = AuthController(
          authGateway: InMemoryAuthGateway(
            initialIdentity: const AuthIdentity(
              uid: 'admin-2',
              email: 'ops@example.com',
              claims: <String, Object?>{},
            ),
            allowInteractiveSignIn: false,
          ),
          accessRepository: const InMemoryAccessRepository(
            projectRolesByEmail: <String, Map<String, ProjectAccessRole>>{
              'ops@example.com': <String, ProjectAccessRole>{
                'core-platform': ProjectAccessRole.viewer,
              },
            },
          ),
        );
        final _TrackingProjectRepository repository =
            _TrackingProjectRepository(_seedProjects);
        final ProjectController projectController = ProjectController(
          authController: authController,
          projectRepository: repository,
          connectionValidator: const InMemoryProjectConnectionValidator(),
        );
        addTearDown(authController.dispose);
        addTearDown(projectController.dispose);

        await authController.start();
        projectController.start();
        await Future<void>.delayed(Duration.zero);

        expect(repository.lastWatchedProjectIds, <String>{'core-platform'});
      },
    );
  });

  group('InMemoryProjectRepository', () {
    test('scopes list and watch calls by provided project ids', () async {
      final InMemoryProjectRepository repository = InMemoryProjectRepository(
        initialProjects: _seedProjects,
      );
      addTearDown(repository.dispose);

      final List<ConsoleProject> listed = await repository.listProjects(
        projectIds: const <String>{'customer-portal'},
      );
      final List<ConsoleProject> watched = await repository
          .watchProjects(projectIds: const <String>{'core-platform'})
          .first;

      expect(
        listed.map((ConsoleProject project) => project.id).toList(),
        <String>['customer-portal'],
      );
      expect(
        watched.map((ConsoleProject project) => project.id).toList(),
        <String>['core-platform'],
      );
    });
  });
}

class _TrackingProjectRepository implements ProjectRepository {
  _TrackingProjectRepository(this.projects);

  final List<ConsoleProject> projects;
  Set<String>? lastWatchedProjectIds;

  @override
  Future<List<ConsoleProject>> listProjects({Set<String>? projectIds}) async {
    return _filter(projectIds);
  }

  @override
  Stream<List<ConsoleProject>> watchProjects({Set<String>? projectIds}) async* {
    lastWatchedProjectIds = projectIds == null
        ? null
        : Set<String>.from(projectIds);
    yield _filter(projectIds);
  }

  @override
  Future<void> upsertProject(
    ConsoleProject project, {
    required String actorEmail,
  }) async {}

  List<ConsoleProject> _filter(Set<String>? projectIds) {
    if (projectIds == null) {
      return List<ConsoleProject>.from(projects);
    }
    return projects
        .where((ConsoleProject project) => projectIds.contains(project.id))
        .toList();
  }
}

const List<ConsoleProject> _seedProjects = <ConsoleProject>[
  ConsoleProject(
    id: 'core-platform',
    name: 'Core platform',
    environment: ProjectEnvironment.production,
    firebaseConfig: ProjectFirebaseConfig(
      apiKey: 'api-key',
      appId: 'app-id',
      messagingSenderId: 'sender-id',
      projectId: 'core-platform-prod',
    ),
    developerEmails: <String>[],
    viewerEmails: <String>['ops@example.com'],
    isReadOnlyConsole: true,
    connectionState: ProjectConnectionState.unknown(),
  ),
  ConsoleProject(
    id: 'customer-portal',
    name: 'Customer portal',
    environment: ProjectEnvironment.production,
    firebaseConfig: ProjectFirebaseConfig(
      apiKey: 'api-key',
      appId: 'app-id',
      messagingSenderId: 'sender-id',
      projectId: 'customer-portal-prod',
    ),
    developerEmails: <String>[],
    viewerEmails: <String>['portal-admin@example.com'],
    isReadOnlyConsole: true,
    connectionState: ProjectConnectionState.unknown(),
  ),
];

class _RestrictedTelemetryGateway implements ArmTelemetryGateway {
  @override
  Future<ArmCaseDetailBundle?> loadCaseDetail({
    required List<ArmMonitoredProject> projects,
    required String caseId,
  }) async {
    return null;
  }

  @override
  Future<List<ArmProjectAccessResult>> probeProjectAccess({
    required List<ArmMonitoredProject> projects,
  }) async {
    return projects
        .map(
          (ArmMonitoredProject project) => ArmProjectAccessResult(
            project: project,
            canReadTelemetry: project.id == 'readable-project',
            errorMessage: project.id == 'blocked-project'
                ? 'permission-denied'
                : null,
          ),
        )
        .toList();
  }

  @override
  Future<List<ArmProjectTelemetry>> loadProjectTelemetry({
    required List<ArmMonitoredProject> projects,
    required DateTime issueSince,
    required DateTime caseSince,
  }) async {
    return const <ArmProjectTelemetry>[];
  }
}
