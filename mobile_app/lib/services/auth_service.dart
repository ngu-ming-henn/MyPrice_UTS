import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/constants.dart';
import '../core/utils/errors.dart';
import '../models/app_user.dart';

class AuthService {
  AuthService({FirebaseAuth? auth, FirebaseFirestore? db})
    : _auth = auth ?? FirebaseAuth.instance,
      _db = db ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _userRef(String uid) =>
      _db.collection('users').doc(uid);

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  /// The sign-in token the payment server checks (renewed when old).
  Future<String?> idToken() async => _auth.currentUser?.getIdToken();

  /// Includes metadata changes so we can tell "not in the local cache yet"
  /// apart from "really does not exist on the server".
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchUserDoc(String uid) =>
      _userRef(uid).snapshots(includeMetadataChanges: true);

  Future<AppUser?> getUser(String uid) async {
    final doc = await _userRef(uid).get();
    return doc.exists ? AppUser.fromDoc(doc) : null;
  }

  Future<void> signIn({required String email, required String password}) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  /// Students self-register; a student the owner already added as crew in
  /// More -> Team starts as crew. The owner joins with [asStaff] (see
  /// [joinAsStaff]).
  Future<void> register({
    required String name,
    required String email,
    required String studentId,
    required String password,
    String phone = '',
    bool asStaff = false,
  }) async {
    final id = email.trim().toLowerCase();
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user!;
    await user.updateDisplayName(name.trim());
    if (asStaff) {
      return joinAsStaff(uid: user.uid, name: name.trim(), email: id);
    }
    await createStudentProfile(
      uid: user.uid,
      name: name.trim(),
      email: id,
      studentId: studentId.trim().toUpperCase(),
      phone: phone.trim(),
      role: await _invitedRole(id) == UserRoles.crew
          ? UserRoles.crew
          : UserRoles.student,
    );
  }

  Future<void> createStudentProfile({
    required String uid,
    required String name,
    required String email,
    required String studentId,
    String phone = '',
    String role = UserRoles.student,
  }) => _userRef(uid).set(
    AppUser.newStudentMap(
      name: name,
      email: email,
      studentId: studentId,
      phone: phone,
      role: role,
    ),
  );

  /// The role the owner gave this email in Team before it had an account
  /// (an invite without a role is from before crew existed: owner); null
  /// when not invited.
  Future<String?> _invitedRole(String email) async {
    try {
      final invite = await _invites.doc(email).get();
      if (!invite.exists) return null;
      return invite.data()?['role'] as String? ?? UserRoles.staff;
    } on FirebaseException {
      return null;
    }
  }

  /// Name, Student ID and phone; role and points are protected by the rules.
  Future<void> updateProfile(
    String uid, {
    required String name,
    required String studentId,
    required String phone,
  }) => _userRef(uid).update({
    'name': name.trim(),
    'studentId': studentId.trim().toUpperCase(),
    'phone': phone.trim(),
  });

  /// Profile photo as a small JPEG (about 30 KB) in the profile document:
  /// Firebase Storage needs the paid plan. `null` removes it. The rules let
  /// users edit their own profile.
  Future<void> updatePhoto(String uid, Uint8List? jpeg) {
    if (jpeg != null && jpeg.length > maxPhotoBytes) {
      throw const AppException(
        'That photo is too big. Please choose another one.',
      );
    }
    return _userRef(uid)
        .update({'photo': jpeg == null ? FieldValue.delete() : Blob(jpeg)});
  }

  static const maxPhotoBytes = 300 * 1024;

  /// Checks the current password again (Firebase needs a recent login),
  /// then sets the new one.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser!;
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      ),
    );
    await user.updatePassword(newPassword);
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  // ------------------------------------------------------------------ staff

  DocumentReference<Map<String, dynamic>> get _setup =>
      _db.collection('config').doc('setup');
  CollectionReference<Map<String, dynamic>> get _invites =>
      _db.collection('staffInvites');

  /// Creates a staff profile with the role the owner chose in Team (crew
  /// or owner). The security rules allow it only for an email added there,
  /// or if the shop has no owner yet: then this person becomes the first
  /// owner and `config/setup` is written in the same batch, so it can never
  /// happen again.
  Future<void> joinAsStaff({
    required String uid,
    required String name,
    required String email,
  }) async {
    final firstAdmin = !(await _setup.get()).exists;
    final role = firstAdmin
        ? UserRoles.staff
        : await _invitedRole(email) ?? UserRoles.staff;
    final batch = _db.batch()
      ..set(
        _userRef(uid),
        AppUser.newStaffMap(name: name, email: email, role: role),
      );
    if (firstAdmin) {
      batch.set(_setup, {
        'firstAdmin': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const AppException(
          'Your email is not on the team yet. Ask the koperasi owner to add '
          'it in More → Team.',
        );
      }
      rethrow;
    }
  }

  // ------------------------------------------------------------------- team

  /// Owners and crew (More -> Team).
  Stream<List<AppUser>> watchTeam() => _db
      .collection('users')
      .where('role', whereIn: [UserRoles.staff, UserRoles.crew])
      .snapshots()
      .map((s) => s.docs.map(AppUser.fromDoc).toList());

  /// The owner saves a team member's WhatsApp number (to send them restock
  /// lists); the rules let the owner edit others' profiles.
  Future<void> setPhone(String uid, String phone) =>
      _userRef(uid).update({'phone': phone.trim()});

  /// Notes that [uid] opened the app now (the Web Admin's active users).
  Future<void> touchLastSeen(String uid) =>
      _userRef(uid).update({'lastSeenAt': FieldValue.serverTimestamp()});

  /// Everyone with an account, for the web admin's Users page. Owner only
  /// (the rules let only owners list `users`).
  Stream<List<AppUser>> watchAllUsers() => _db
      .collection('users')
      .snapshots()
      .map((s) => s.docs.map(AppUser.fromDoc).toList());

  /// Emails added to the team, with the role they get when they register.
  Stream<List<TeamInvite>> watchInvites() => _invites.snapshots().map(
    (s) => [
      for (final d in s.docs)
        (email: d.id, role: d.data()['role'] as String? ?? UserRoles.staff),
    ]..sort((a, b) => a.email.compareTo(b.email)),
  );

  /// Gives [email] the [role] (crew or owner). Someone who already has an
  /// account changes straight away (true); otherwise the email waits until
  /// they register (false).
  Future<bool> addToTeam(
    String email,
    String role, {
    required String byUid,
  }) async {
    final id = email.trim().toLowerCase();
    // Accounts made before emails were saved in lower case: also as typed.
    final found = await _db
        .collection('users')
        .where('email', whereIn: {id, email.trim()}.toList())
        .limit(1)
        .get();
    if (found.docs.isEmpty) {
      await _invites.doc(id).set({
        'email': id,
        'role': role,
        'invitedBy': byUid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return false;
    }
    final user = AppUser.fromDoc(found.docs.first);
    if (user.uid == byUid) {
      throw const AppException('You cannot change your own role.');
    }
    await setRole(user, role);
    return true;
  }

  /// Owner, crew or back to student. The rules let only owners do this, and
  /// never on themselves. The email's old invite goes, so it does not wait
  /// in the list again.
  Future<void> setRole(AppUser user, String role) =>
      (_db.batch()
            ..update(_userRef(user.uid), {'role': role})
            ..delete(_invites.doc(user.email.trim().toLowerCase())))
          .commit();

  Future<void> removeInvite(String email) => _invites.doc(email).delete();

  Future<void> signOut() => _auth.signOut();
}
