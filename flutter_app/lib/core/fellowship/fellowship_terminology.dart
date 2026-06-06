/// Brother / Sister labels based on profile gender.
/// Follow graph = feed visibility; friend_requests reserved for messaging (future).
class FellowshipTerminology {
  static String siblingLabel(String? gender) {
    switch (gender) {
      case 'male':
        return 'Brother';
      case 'female':
        return 'Sister';
      default:
        return 'Sibling';
    }
  }

  static String siblingLabelLower(String? gender) => siblingLabel(gender).toLowerCase();

  static String titledName(String displayName, String? gender) {
    final label = siblingLabel(gender);
    return '$label $displayName';
  }

  static String followActionLabel({required bool isFollowing, String? targetGender}) {
    final s = siblingLabel(targetGender);
    return isFollowing ? 'Following $s' : 'Follow $s';
  }

  static String unfollowLabel(String? targetGender) => 'Unfollow ${siblingLabel(targetGender)}';

  static const brothersAndSistersOnly = 'Brothers & Sisters only';
  static const brothersAndSisters = 'Brothers & Sisters';
}
