import { CommentRecord, PostRecord } from "../common/types";

export type PostType = "text" | "scripture" | "prayer_request" | "testimony";
export type ReactionType = "amen" | "praying" | "like" | "love" | "thankful" | "careful";
export type FeedMode = "chronological" | "ranked";
export type FeedScope = "all" | "following" | "groups";

export const VALID_REACTIONS: ReactionType[] = ["amen", "praying", "like", "love", "thankful", "careful"];

export interface ReactionCounts {
  amen: number;
  praying: number;
  like: number;
  love: number;
  thankful: number;
  careful: number;
}

export function emptyReactionCounts(): ReactionCounts {
  return { amen: 0, praying: 0, like: 0, love: 0, thankful: 0, careful: 0 };
}

export interface PostFeedItem extends PostRecord {
  reactionCounts: ReactionCounts;
  myReaction: ReactionType | null;
  joinedPrayerByMe: boolean;
  /** Backward compatible aggregate (amen + like) */
  likeCount: number;
  authorGender?: "male" | "female";
}

export interface ListPostsOptions {
  limit?: number;
  offset?: number;
  type?: PostType;
  search?: string;
  mode?: FeedMode;
  feed?: FeedScope;
  groupId?: string;
  viewerId?: string;
}

export interface ReportResult {
  success: boolean;
  caseId: string;
  message: string;
}

export type { CommentRecord };
