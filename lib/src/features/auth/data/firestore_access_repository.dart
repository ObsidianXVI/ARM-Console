import 'package:arm_console/src/features/auth/data/access_repository.dart';
import 'package:arm_console/src/features/auth/domain/auth_models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreAccessRepository implements AccessRepository {
  FirestoreAccessRepository({
    FirebaseFirestore? firestore,
    this.collectionName = 'console_access',
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;
  final String collectionName;

  @override
  Future<UserProjectAccess> getAccessForEmail(String email) async {
    final String normalizedEmail = normalizeEmail(email);
    final DocumentSnapshot<Map<String, dynamic>> snapshot = await _firestore
        .collection(collectionName)
        .doc(normalizedEmail)
        .get();

    final Map<String, dynamic> data = snapshot.data() ?? <String, dynamic>{};
    final Set<String> projectIds = _readProjectIds(data);

    return UserProjectAccess(email: normalizedEmail, projectIds: projectIds);
  }

  Set<String> _readProjectIds(Map<String, dynamic> data) {
    final Object? rawProjectIds = data['projectIds'] ?? data['projects'];
    if (rawProjectIds is! List<Object?>) {
      return const <String>{};
    }

    return rawProjectIds
        .whereType<String>()
        .map((String projectId) => projectId.trim())
        .where((String projectId) => projectId.isNotEmpty)
        .toSet();
  }
}
