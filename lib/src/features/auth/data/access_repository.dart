import 'package:arm_console/src/features/auth/domain/auth_models.dart';

abstract interface class AccessRepository {
  Future<UserProjectAccess> getAccessForEmail(String email);
}

class InMemoryAccessRepository implements AccessRepository {
  const InMemoryAccessRepository({
    this.projectScopesByEmail = const <String, Set<String>>{},
  });

  final Map<String, Set<String>> projectScopesByEmail;

  @override
  Future<UserProjectAccess> getAccessForEmail(String email) async {
    final String normalizedEmail = normalizeEmail(email);
    return UserProjectAccess(
      email: normalizedEmail,
      projectIds: Set<String>.from(
        projectScopesByEmail[normalizedEmail] ?? const <String>{},
      ),
    );
  }
}

String normalizeEmail(String email) => email.trim().toLowerCase();
