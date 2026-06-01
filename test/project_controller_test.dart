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
    test('developer sessions default to all visible projects', () async {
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

    test('project-admin sessions stay filtered to allowed projects', () async {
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
          projectScopesByEmail: <String, Set<String>>{
            'ops@example.com': <String>{'core-platform'},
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

    test('developer save persists project selection and validation summary', () async {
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
      final InMemoryProjectRepository repository = InMemoryProjectRepository();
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
          adminEmails: const <String>['ops@example.com'],
        ),
      );

      expect(saved, isTrue);
      expect(projectController.selectedProject?.id, 'new-monitor');
      expect(projectController.noticeMessage, contains('Saved New monitor'));
      expect(
        (await repository.listProjects()).map((ConsoleProject item) => item.id),
        contains('new-monitor'),
      );
    });
  });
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
    adminEmails: <String>['ops@example.com'],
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
    adminEmails: <String>['portal-admin@example.com'],
    isReadOnlyConsole: true,
    connectionState: ProjectConnectionState.unknown(),
  ),
];
