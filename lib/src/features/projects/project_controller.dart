import 'dart:async';
import 'dart:collection';

import 'package:arm_console/src/features/auth/auth_controller.dart';
import 'package:arm_console/src/features/auth/domain/auth_models.dart';
import 'package:arm_console/src/features/projects/data/project_repository.dart';
import 'package:arm_console/src/features/projects/domain/project_models.dart';
import 'package:arm_console/src/features/projects/project_connection_validator.dart';
import 'package:flutter/foundation.dart';

enum ProjectLoadState { loading, ready, error }

class ProjectController extends ChangeNotifier {
  ProjectController({
    required AuthController authController,
    required ProjectRepository projectRepository,
    required ProjectConnectionValidator connectionValidator,
  }) : _authController = authController,
       _projectRepository = projectRepository,
       _connectionValidator = connectionValidator;

  final AuthController _authController;
  final ProjectRepository _projectRepository;
  final ProjectConnectionValidator _connectionValidator;

  StreamSubscription<List<ConsoleProject>>? _projectSubscription;
  List<ConsoleProject> _allProjects = const <ConsoleProject>[];
  List<ConsoleProject> _visibleProjects = const <ConsoleProject>[];
  ProjectLoadState _loadState = ProjectLoadState.loading;
  String? _selectedProjectId;
  String? _errorMessage;
  String? _noticeMessage;
  ProjectConnectionStatus _noticeStatus = ProjectConnectionStatus.unknown;
  ProjectValidationResult? _latestValidation;
  String? _latestValidationSignature;
  bool _isSaving = false;
  bool _isValidating = false;
  bool _started = false;

  AuthSession get _session => _authController.session;

  ProjectLoadState get loadState => _loadState;
  bool get isSaving => _isSaving;
  bool get isValidating => _isValidating;
  String? get errorMessage => _errorMessage;
  String? get noticeMessage => _noticeMessage;
  ProjectConnectionStatus get noticeStatus => _noticeStatus;
  ProjectValidationResult? get latestValidation => _latestValidation;
  String? get latestValidationSignature => _latestValidationSignature;

  bool get canManageProjects => _session.role == AuthRole.developer;
  bool get canSelectAll => _session.role == AuthRole.developer;
  bool get isAllProjectsSelected => canSelectAll && _selectedProjectId == null;
  bool get hasProjects => _visibleProjects.isNotEmpty;

  UnmodifiableListView<ConsoleProject> get visibleProjects =>
      UnmodifiableListView<ConsoleProject>(_visibleProjects);

  ConsoleProject? get selectedProject {
    if (_selectedProjectId == null) {
      return null;
    }
    for (final ConsoleProject project in _visibleProjects) {
      if (project.id == _selectedProjectId) {
        return project;
      }
    }
    return null;
  }

  String? get selectedProjectId => _selectedProjectId;

  String get selectionLabel {
    if (_loadState == ProjectLoadState.loading) {
      return 'Loading projects';
    }
    if (isAllProjectsSelected) {
      return 'All projects';
    }
    return selectedProject?.shellLabel ??
        (_visibleProjects.isEmpty ? 'No assigned projects' : 'Select project');
  }

  void start() {
    if (_started) {
      return;
    }
    _started = true;

    _authController.addListener(_handleAuthChanged);
    _projectSubscription = _projectRepository.watchProjects().listen(
      _handleProjectsUpdated,
      onError: (Object error, StackTrace stackTrace) {
        _loadState = ProjectLoadState.error;
        _errorMessage = 'Project directory could not be loaded: $error';
        notifyListeners();
      },
    );
    _handleAuthChanged();
  }

  void selectProject(String? projectId) {
    if (projectId == null && !canSelectAll) {
      return;
    }
    if (projectId == _selectedProjectId) {
      return;
    }

    _selectedProjectId = projectId;
    notifyListeners();
  }

  Future<ProjectValidationResult> validateDraft(ProjectDraft draft) async {
    final List<String> errors = draft.validationErrors();
    if (errors.isNotEmpty) {
      final ProjectValidationResult result =
          ProjectValidationResult.fromFormErrors(errors);
      _latestValidation = result;
      _latestValidationSignature = draft.validationSignature;
      _noticeMessage = result.summary;
      _noticeStatus = result.status;
      notifyListeners();
      return result;
    }

    _isValidating = true;
    _noticeMessage = null;
    notifyListeners();

    try {
      final ProjectValidationResult result = await _connectionValidator
          .validate(draft);
      _latestValidation = result;
      _latestValidationSignature = draft.validationSignature;
      _noticeMessage = result.summary;
      _noticeStatus = result.status;
      return result;
    } finally {
      _isValidating = false;
      notifyListeners();
    }
  }

  Future<bool> saveDraft(ProjectDraft draft) async {
    if (!canManageProjects) {
      _noticeMessage =
          'Only developer sessions can change the project directory.';
      _noticeStatus = ProjectConnectionStatus.failed;
      notifyListeners();
      return false;
    }

    final ProjectValidationResult validation;
    if (_latestValidationSignature == draft.validationSignature &&
        _latestValidation != null) {
      validation = _latestValidation!;
    } else {
      validation = await validateDraft(draft);
    }

    if (validation.isFailure) {
      return false;
    }

    _isSaving = true;
    _noticeMessage = null;
    notifyListeners();

    try {
      final ConsoleProject? existingProject = _findProjectById(draft.id);
      final ConsoleProject project = draft.toProject(
        connectionState: validation.connectionState,
        createdAt: existingProject?.createdAt,
        updatedAt: existingProject?.updatedAt,
        createdBy: existingProject?.createdBy,
        updatedBy: existingProject?.updatedBy,
      );

      await _projectRepository.upsertProject(
        project,
        actorEmail: _session.email ?? 'unknown@arm-console.local',
      );

      _selectedProjectId = project.id;
      _noticeMessage = 'Saved ${project.name} to the console project registry.';
      _noticeStatus = ProjectConnectionStatus.healthy;
      return true;
    } catch (error) {
      _noticeMessage = 'Project save failed: $error';
      _noticeStatus = ProjectConnectionStatus.failed;
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  ConsoleProject? projectForSelection(String? projectId) {
    if (projectId == null) {
      return null;
    }
    return _findVisibleProjectById(projectId);
  }

  bool hasCurrentValidation(ProjectDraft draft) {
    return _latestValidationSignature == draft.validationSignature &&
        _latestValidation != null;
  }

  void clearNotice() {
    if (_noticeMessage == null) {
      return;
    }
    _noticeMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _projectSubscription?.cancel();
    _authController.removeListener(_handleAuthChanged);
    super.dispose();
  }

  void _handleProjectsUpdated(List<ConsoleProject> projects) {
    _allProjects = List<ConsoleProject>.from(projects);
    _loadState = ProjectLoadState.ready;
    _errorMessage = null;
    _syncVisibleProjects();
  }

  void _handleAuthChanged() {
    if (_session.stage == AuthStage.bootstrapping) {
      _loadState = ProjectLoadState.loading;
      notifyListeners();
      return;
    }

    _syncVisibleProjects();
  }

  void _syncVisibleProjects() {
    if (!_session.isAuthenticated) {
      _visibleProjects = const <ConsoleProject>[];
      _selectedProjectId = null;
      notifyListeners();
      return;
    }

    if (_session.role == AuthRole.developer) {
      _visibleProjects = List<ConsoleProject>.from(_allProjects);
    } else {
      _visibleProjects = _allProjects
          .where(
            (ConsoleProject project) =>
                _session.allowedProjectIds.contains(project.id),
          )
          .toList();
    }

    final bool selectionExists = _selectedProjectId != null &&
        _visibleProjects.any(
          (ConsoleProject project) => project.id == _selectedProjectId,
        );
    if (selectionExists) {
      notifyListeners();
      return;
    }

    _selectedProjectId = switch (_session.role) {
      AuthRole.developer => null,
      AuthRole.projectAdmin => _visibleProjects.isEmpty
          ? null
          : _visibleProjects.first.id,
      null => null,
    };
    notifyListeners();
  }

  ConsoleProject? _findProjectById(String id) {
    for (final ConsoleProject project in _allProjects) {
      if (project.id == id) {
        return project;
      }
    }
    return null;
  }

  ConsoleProject? _findVisibleProjectById(String id) {
    for (final ConsoleProject project in _visibleProjects) {
      if (project.id == id) {
        return project;
      }
    }
    return null;
  }
}
