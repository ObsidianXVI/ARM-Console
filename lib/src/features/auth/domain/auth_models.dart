enum AuthStage {
  bootstrapping,
  signedOut,
  authenticated,
  unauthorized,
  sessionExpired,
}

enum AuthRole { developer, projectAdmin }

enum AuthFailureType { sessionExpired, cancelled, unavailable, unknown }

class AuthGatewayException implements Exception {
  const AuthGatewayException(this.type, [this.message]);

  final AuthFailureType type;
  final String? message;
}

class AuthIdentity {
  const AuthIdentity({
    required this.uid,
    required this.email,
    required this.claims,
  });

  final String uid;
  final String? email;
  final Map<String, Object?> claims;
}

class UserProjectAccess {
  const UserProjectAccess({required this.email, required this.projectIds});

  final String email;
  final Set<String> projectIds;
}

const Set<String> bootstrapDeveloperEmails = <String>{
  'obsidian.infinitum@gmail.com',
};

bool isBootstrapDeveloperEmail(String email) {
  return bootstrapDeveloperEmails.contains(normalizeEmail(email));
}

class AuthSession {
  const AuthSession({
    required this.stage,
    this.email,
    this.role,
    this.allowedProjectIds = const <String>{},
    this.isActionInProgress = false,
    this.message,
  });

  const AuthSession.bootstrapping()
    : this(stage: AuthStage.bootstrapping, isActionInProgress: true);

  const AuthSession.signedOut({String? message})
    : this(stage: AuthStage.signedOut, message: message);

  const AuthSession.sessionExpired({String? message})
    : this(stage: AuthStage.sessionExpired, message: message);

  final AuthStage stage;
  final String? email;
  final AuthRole? role;
  final Set<String> allowedProjectIds;
  final bool isActionInProgress;
  final String? message;

  bool get isAuthenticated => stage == AuthStage.authenticated;
  bool get isUnauthorized => stage == AuthStage.unauthorized;

  AuthSession copyWith({
    AuthStage? stage,
    String? email,
    AuthRole? role,
    Set<String>? allowedProjectIds,
    bool? isActionInProgress,
    String? message,
    bool clearMessage = false,
  }) {
    return AuthSession(
      stage: stage ?? this.stage,
      email: email ?? this.email,
      role: role ?? this.role,
      allowedProjectIds: allowedProjectIds ?? this.allowedProjectIds,
      isActionInProgress: isActionInProgress ?? this.isActionInProgress,
      message: clearMessage ? null : message ?? this.message,
    );
  }
}

String normalizeEmail(String email) => email.trim().toLowerCase();
