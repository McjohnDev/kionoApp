export type Denomination =
  | "non_denom"
  | "pentecostal"
  | "evangelical"
  | "baptist"
  | "catholic"
  | "orthodox"
  | "other";

export type Interest =
  | "prayer"
  | "discipleship"
  | "worship"
  | "bible_study"
  | "youth"
  | "family"
  | "outreach";

export type Language = "en" | "fr" | "es" | "pt";

export interface Preferences {
  language: Language;
  denomination: Denomination;
  interests: Interest[];
  updatedAt: string;
}

export interface NotificationPreferences {
  pushEnabled: boolean;
  pushComments: boolean;
  pushReactions: boolean;
  pushSocial: boolean;
  pushGroups: boolean;
  pushPosts: boolean;
}

export type UserGender = "male" | "female";

export interface UserRecord {
  id: string;
  email?: string;
  phone?: string;
  passwordHash?: string;
  ageAttestedAt?: string;
  communityGuidelinesAcceptedAt?: string;
  createdAt: string;
  avatarUrl?: string;
  username?: string;
  bio?: string;
  gender?: UserGender;
  onboardingCompletedAt?: string;
  twoFaEnabled?: boolean;
  totpSecret?: string;
  deletedAt?: string;
}

export interface PostRecord {
  id: string;
  authorId: string;
  authorName: string; // denormalized for quick display
  content: string;
  createdAt: string;
  likeCount: number;
  postType?: 'text' | 'scripture' | 'prayer_request' | 'testimony';
  prayerCount?: number; // for prayer_request type
  imageUrl?: string;    // for post media / attached photo
  visibility?: 'public' | 'friends' | 'private';
  authorAvatarUrl?: string; // denormalized for post cards
  scriptureRef?: string;
  commentCount?: number;
  groupId?: string;
  groupName?: string;
}

export interface CommentRecord {
  id: string;
  postId: string;
  authorId: string;
  authorName: string;
  content: string;
  createdAt: string;
  parentId?: string;
  likeCount?: number;
  likedByMe?: boolean;
}

export interface NotificationRecord {
  id: string;
  userId: string;
  type:
    | "new_comment"
    | "friend_request"
    | "friend_accepted"
    | "new_post"
    | "post_reaction"
    | "post_prayer"
    | "group_post"
    | "group_join"
    | "mention";
  actorId?: string;
  actorName?: string;
  targetId?: string;
  body?: string;
  readAt?: string;
  createdAt: string;
}

export interface FriendRequestRecord {
  id: string;
  fromUserId: string;
  toUserId: string;
  status: "pending" | "accepted" | "declined";
  createdAt: string;
  updatedAt: string;
}
