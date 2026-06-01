import 'dart:async';
import 'dart:collection';

import 'package:arm_console/src/features/projects/domain/project_models.dart';

abstract interface class ProjectRepository {
  Stream<List<ConsoleProject>> watchProjects();

  Future<List<ConsoleProject>> listProjects();

  Future<void> upsertProject(
    ConsoleProject project, {
    required String actorEmail,
  });
}

class InMemoryProjectRepository implements ProjectRepository {
  InMemoryProjectRepository({List<ConsoleProject> initialProjects = const []})
    : _projects = List<ConsoleProject>.from(initialProjects) {
    _emit();
  }

  final List<ConsoleProject> _projects;
  final StreamController<List<ConsoleProject>> _controller =
      StreamController<List<ConsoleProject>>.broadcast();

  @override
  Future<List<ConsoleProject>> listProjects() async {
    return UnmodifiableListView<ConsoleProject>(_sortedProjects());
  }

  @override
  Stream<List<ConsoleProject>> watchProjects() async* {
    yield UnmodifiableListView<ConsoleProject>(_sortedProjects());
    yield* _controller.stream;
  }

  @override
  Future<void> upsertProject(
    ConsoleProject project, {
    required String actorEmail,
  }) async {
    final int existingIndex = _projects.indexWhere(
      (ConsoleProject item) => item.id == project.id,
    );
    final DateTime now = DateTime.now();
    final ConsoleProject nextProject;

    if (existingIndex >= 0) {
      final ConsoleProject existing = _projects[existingIndex];
      nextProject = project.copyWith(
        createdAt: existing.createdAt ?? now,
        createdBy: existing.createdBy ?? actorEmail,
        updatedAt: now,
        updatedBy: actorEmail,
      );
      _projects[existingIndex] = nextProject;
    } else {
      nextProject = project.copyWith(
        createdAt: now,
        createdBy: actorEmail,
        updatedAt: now,
        updatedBy: actorEmail,
      );
      _projects.add(nextProject);
    }

    _emit();
  }

  void dispose() {
    _controller.close();
  }

  void _emit() {
    _controller.add(UnmodifiableListView<ConsoleProject>(_sortedProjects()));
  }

  List<ConsoleProject> _sortedProjects() {
    return List<ConsoleProject>.from(_projects)
      ..sort(
        (ConsoleProject left, ConsoleProject right) => left.name
            .toLowerCase()
            .compareTo(right.name.toLowerCase()),
      );
  }
}
