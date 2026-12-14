import 'package:dajov/core/firebase/firebase_bootstrap.dart';
import 'package:flutter/foundation.dart';

@immutable
class DajovUserProfile {
  const DajovUserProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    this.isAnonymous = false,
    this.isCloudConnected = false,
  });

  static const DajovUserProfile localDefault = DajovUserProfile(
    uid: 'local-joyver',
    email: kDajovDefaultAccountEmail,
    displayName: 'Joyver',
    isAnonymous: false,
    isCloudConnected: false,
  );

  final String uid;
  final String email;
  final String displayName;
  final bool isAnonymous;
  final bool isCloudConnected;

  String get initials {
    final String source =
        displayName.trim().isNotEmpty ? displayName.trim() : email.trim();
    if (source.isEmpty) return 'D';
    return source[0].toUpperCase();
  }

  DajovUserProfile copyWith({
    String? uid,
    String? email,
    String? displayName,
    bool? isAnonymous,
    bool? isCloudConnected,
  }) {
    return DajovUserProfile(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      isAnonymous: isAnonymous ?? this.isAnonymous,
      isCloudConnected: isCloudConnected ?? this.isCloudConnected,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DajovUserProfile &&
        other.uid == uid &&
        other.email == email &&
        other.displayName == displayName &&
        other.isAnonymous == isAnonymous &&
        other.isCloudConnected == isCloudConnected;
  }

  @override
  int get hashCode =>
      Object.hash(uid, email, displayName, isAnonymous, isCloudConnected);
}
