import {
  Preferences,
  NotificationPreferences,
  UserRecord,
  PostRecord,
  CommentRecord,
  NotificationRecord,
  FriendRequestRecord,
} from "./types";

export interface OtpChallenge {
  id: string;
  email?: string;           // For email-based flows
  phone?: string;           // For phone-based passwordless flows
  passwordHash?: string;    // Only for email registration
  /** Set when user confirmed 13+ on registration (COPPA) */
  ageAttested?: boolean;
  /** Set when user accepted community guidelines */
  guidelinesAccepted?: boolean;
  otpHash: string;
  expiresAt: number;
  resendAvailableAt: number;
  attemptsUsed: number;
  maxAttempts: number;
  isConsumed: boolean;
  lockedUntil?: number;
}

export interface SessionRecord {
  id: string;
  userId: string;
  refreshTokenHash: string;
  tokenFamilyId: string;
  isRevoked: boolean;
  deviceName: string;
  expiresAt: number;
}

export const db = {
  usersByEmail: new Map<string, UserRecord>(),
  usersByPhone: new Map<string, UserRecord>(),   // New: for phone number lookup
  preferencesByUserId: new Map<string, Preferences>(),
  notificationPrefsByUserId: new Map<string, NotificationPreferences>(),
  otpById: new Map<string, OtpChallenge>(),
  sessionsById: new Map<string, SessionRecord>(),
  postsById: new Map<string, PostRecord>(),
  commentsByPostId: new Map<string, CommentRecord[]>(),
  likesByPostId: new Map<string, Set<string>>(), // legacy like toggle (amen)
  reactionsByPostId: new Map<string, Map<string, string>>(), // postId -> userId -> reactionType
  commentReactionsByCommentId: new Map<string, Set<string>>(), // commentId -> userIds who amen'd
  prayerJoinsByPostId: new Map<string, Set<string>>(),
  groupsById: new Map<
    string,
    {
      id: string;
      name: string;
      description?: string;
      creatorId: string;
      visibility: "public" | "private";
      createdAt: string;
      updatedAt: string;
      inviteCode?: string;
    }
  >(),
  groupMembersByGroupId: new Map<string, Set<string>>(),
  groupOwnersByGroupId: new Map<string, string>(),
  pushTokensByKey: new Map<
    string,
    { userId: string; platform: string; token: string; updatedAt: string }
  >(),
  storiesById: new Map<
    string,
    {
      id: string;
      authorId: string;
      authorName: string;
      authorAvatarUrl?: string;
      mediaUrl: string;
      mediaType: "image" | "video";
      createdAt: string;
      expiresAt: string;
      viewedBy: Set<string>;
    }
  >(),
  reportsByPostId: new Map<string, Array<{ id: string; userId: string; reason: string; createdAt: string }>>(),
  moderationCases: [] as Array<{
    id: string;
    reporterUserId: string;
    targetType: string;
    targetId: string;
    reason: string;
    details?: string;
    status: string;
    createdAt: string;
    updatedAt: string;
  }>,
  authEvents: [] as Array<{
    eventType: string;
    userId?: string;
    email?: string;
    phone?: string;
    metadata?: Record<string, unknown>;
    createdAt: string;
  }>,
  blocksByBlocker: new Map<string, Array<{ blockedUserId: string; reason?: string; createdAt: string }>>(),
  conversationsById: new Map<
    string,
    {
      id: string;
      type: "direct" | "group";
      title?: string;
      memberIds: string[];
      createdAt: string;
      updatedAt: string;
    }
  >(),
  e2eePublicKeysByUserId: new Map<string, string>(),
  messagesByConversationId: new Map<
    string,
    Array<{
      id: string;
      conversationId: string;
      senderId: string;
      content: string;
      createdAt: string;
      isE2ee?: boolean;
      ciphertextB64?: string;
      nonceB64?: string;
    }>
  >(),
  notificationsByUserId: new Map<string, NotificationRecord[]>(),
  friendRequestsById: new Map<string, FriendRequestRecord>(),
  followsByFollower: new Map<string, Set<string>>(),
};

export function resetMemoryDb(): void {
  db.usersByEmail.clear();
  db.usersByPhone.clear();
  db.preferencesByUserId.clear();
  db.notificationPrefsByUserId.clear();
  db.otpById.clear();
  db.sessionsById.clear();
  db.postsById.clear();
  db.commentsByPostId.clear();
  db.likesByPostId.clear();
  db.reactionsByPostId.clear();
  db.commentReactionsByCommentId.clear();
  db.prayerJoinsByPostId.clear();
  db.groupsById.clear();
  db.groupMembersByGroupId.clear();
  db.groupOwnersByGroupId.clear();
  db.storiesById.clear();
  db.reportsByPostId.clear();
  db.moderationCases.length = 0;
  db.authEvents.length = 0;
  db.blocksByBlocker.clear();
  db.conversationsById.clear();
  db.messagesByConversationId.clear();
  db.e2eePublicKeysByUserId.clear();
  db.notificationsByUserId.clear();
  db.friendRequestsById.clear();
  db.followsByFollower.clear();
}

export function pushAuthEvent(
  eventType: string,
  payload: { userId?: string; email?: string; phone?: string; metadata?: Record<string, unknown> } = {},
): void {
  db.authEvents.push({
    eventType,
    ...payload,
    createdAt: new Date().toISOString(),
  });
}
