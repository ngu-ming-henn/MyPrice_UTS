import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import '../core/utils/firestore_helpers.dart';
import 'wallet.dart';

/// An email the owner added in More -> Team before it had an account, and
/// the role it gets on registering.
typedef TeamInvite = ({String email, String role});

/// A document in `users/{uid}`.
class AppUser {
  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.studentId,
    required this.role,
    required this.greenPoints,
    this.phone = '',
    this.photo,
    this.createdAt,
    this.walletSen = 0,
    this.walletMoves = const [],
    this.lastSeenAt,
  });

  final String uid;
  final String name;
  final String email;
  final String studentId;
  final String role; // 'student', 'crew', 'staff' (owner) or 'admin'
  final int greenPoints;
  final String phone; // optional, e.g. "012-345 6789"
  final Uint8List? photo; // small JPEG, saved in the profile document
  final DateTime? createdAt;

  /// The SmartShop wallet's balance, and its last moves (newest first).
  final int walletSen;
  final List<WalletMove> walletMoves;

  /// When they last opened the app (the Web Admin's "active users").
  final DateTime? lastSeenAt;

  /// The koperasi owner: everything, also money and the team.
  bool get isOwner => role == UserRoles.staff;

  /// A part-time student working shifts; also shops like a student.
  bool get isCrew => role == UserRoles.crew;

  /// Works at the koperasi (owner or crew).
  bool get isStaff => isOwner || isCrew;

  /// The Web Admin; in the app they shop like a student.
  bool get isAdmin => role == UserRoles.admin;

  /// "Ali" for "Ali bin Ahmad": how messages greet them.
  String get firstName => name.trim().split(' ').first;

  /// Shown as a QR code on the profile; staff scan it at the counter.
  String get memberQrData => '$memberQrPrefix$uid';

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return AppUser(
      uid: doc.id,
      name: d['name'] as String? ?? '',
      email: d['email'] as String? ?? '',
      studentId: d['studentId'] as String? ?? '',
      role: d['role'] as String? ?? UserRoles.student,
      greenPoints: readInt(d['greenPoints']),
      phone: d['phone'] as String? ?? '',
      photo: (d['photo'] as Blob?)?.bytes,
      createdAt: readDate(d['createdAt']),
      walletSen: readInt(d['walletSen']),
      walletMoves: [
        for (final m in (d['walletMoves'] as List?) ?? const [])
          if (m is Map) WalletMove.fromMap(Map<String, dynamic>.from(m)),
      ],
      lastSeenAt: readDate(d['lastSeenAt']),
    );
  }

  /// A new self-registered profile. The security rules only accept 0
  /// points, and role 'crew' only for an email the owner added in Team.
  static Map<String, dynamic> newStudentMap({
    required String name,
    required String email,
    required String studentId,
    String phone = '',
    String role = UserRoles.student,
  }) => {
    'name': name,
    'email': email,
    'studentId': studentId,
    'phone': phone,
    'role': role,
    'greenPoints': 0,
    'createdAt': FieldValue.serverTimestamp(),
  };

  /// A staff profile. The rules accept it only for emails the owner added
  /// in More -> Team (with that [role]), or for the very first owner.
  static Map<String, dynamic> newStaffMap({
    required String name,
    required String email,
    String role = UserRoles.staff,
  }) => {
    'name': name,
    'email': email,
    'studentId': '',
    'phone': '',
    'role': role,
    'greenPoints': 0,
    'createdAt': FieldValue.serverTimestamp(),
  };
}
