import 'package:flutter/foundation.dart';

@immutable
class DajovUserProfile {
  const DajovUserProfile({
    required this.uid,
    required this.email,
    required this.displayName,
    this.photoUrl,
    this.isAnonymous = false,
    this.isCloudConnected = false,
  });

  static const DajovUserProfile localDefault = DajovUserProfile(
    uid: 'local-guest',
    email: '',
    displayName: 'Invitado',
    isAnonymous: true,
    isCloudConnected: false,
  );

  final String uid;
  final String email;
  final String displayName;
  final String? photoUrl;
  final bool isAnonymous;
  final bool isCloudConnected;

  bool get hasPhoto => photoUrl != null && photoUrl!.trim().isNotEmpty;

  bool get isSignedInAccount =>
      isCloudConnected &&
      !isAnonymous &&
      uid.trim().isNotEmpty &&
      uid.trim() != 'local-guest';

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
    String? photoUrl,
    bool clearPhoto = false,
    bool? isAnonymous,
    bool? isCloudConnected,
  }) {
    return DajovUserProfile(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: clearPhoto ? null : (photoUrl ?? this.photoUrl),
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
        other.photoUrl == photoUrl &&
        other.isAnonymous == isAnonymous &&
        other.isCloudConnected == isCloudConnected;
  }

  @override
  int get hashCode => Object.hash(
        uid,
        email,
        displayName,
        photoUrl,
        isAnonymous,
        isCloudConnected,
      );
}
