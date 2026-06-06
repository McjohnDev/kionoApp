import * as feedStore from "./feed-store";
import * as userStore from "../auth/user-store";
import { CommentRecord, PostRecord } from "../common/types";
import {
  emptyReactionCounts,
  FeedMode,
  ListPostsOptions,
  PostFeedItem,
  PostType,
  ReactionType,
  VALID_REACTIONS,
} from "./feed-types";

const MAX_POST_LENGTH = 2000;
const MAX_COMMENT_LENGTH = 500;

function enrichPost(post: PostRecord, snapshot: feedStore.PostReactionSnapshot): PostFeedItem {
  const likeCount = snapshot.counts.amen + snapshot.counts.like;
  return {
    ...post,
    likeCount,
    reactionCounts: snapshot.counts,
    myReaction: snapshot.myReaction,
    joinedPrayerByMe: snapshot.joinedPrayerByMe,
    prayerCount:
      post.postType === "prayer_request"
        ? snapshot.prayerJoinCount
        : post.prayerCount,
  };
}

async function enrichOne(post: PostRecord, viewerId?: string): Promise<PostFeedItem> {
  const snapshot = await feedStore.getReactionSnapshot(post.id, viewerId);
  const author = await userStore.getUserById(post.authorId);
  return { ...enrichPost(post, snapshot), authorGender: author?.gender };
}

export async function createPost(
  userId: string,
  authorName: string,
  content: string,
  postType: PostType = "text",
  imageUrl?: string,
  visibility: "public" | "friends" | "private" = "public",
  authorAvatarUrl?: string,
  scriptureRef?: string,
  groupId?: string,
): Promise<PostFeedItem> {
  const trimmed = content.trim();
  if (!trimmed) throw new Error("post_content_empty");
  if (trimmed.length > MAX_POST_LENGTH) throw new Error("post_too_long");

  const post = await feedStore.createPost(
    userId,
    authorName,
    trimmed,
    postType,
    imageUrl,
    visibility,
    authorAvatarUrl,
    scriptureRef,
    groupId,
  );
  return enrichPost(post, {
    counts: emptyReactionCounts(),
    myReaction: null,
    prayerJoinCount: 0,
    joinedPrayerByMe: false,
  });
}

export async function listPosts(
  limit = 50,
  type?: PostType,
  search?: string,
  offset = 0,
  viewerId?: string,
  mode: FeedMode = "chronological",
  feed: ListPostsOptions["feed"] = "all",
  groupId?: string,
): Promise<PostFeedItem[]> {
  const options: ListPostsOptions = {
    limit,
    offset,
    type,
    search,
    viewerId,
    mode,
    feed,
    groupId,
  };
  const posts = await feedStore.listPosts(options);
  return Promise.all(posts.map((p) => enrichOne(p, viewerId)));
}

export async function getPost(postId: string, viewerId?: string): Promise<PostFeedItem | null> {
  const post = await feedStore.getPost(postId, viewerId);
  if (!post) return null;
  return enrichOne(post, viewerId);
}

export async function reactToPost(
  postId: string,
  userId: string,
  reactionType: ReactionType,
  reactorName?: string,
): Promise<PostFeedItem> {
  if (!VALID_REACTIONS.includes(reactionType)) throw new Error("invalid_reaction");
  const { post, snapshot } = await feedStore.reactToPost(postId, userId, reactionType, reactorName);
  return enrichPost(post, snapshot);
}

/** Legacy amen toggle */
export async function likePost(postId: string, userId: string): Promise<PostFeedItem> {
  const snapshot = await feedStore.getReactionSnapshot(postId, userId);
  if (snapshot.myReaction === "amen") {
    const { post, snapshot: next } = await feedStore.reactToPost(postId, userId, "amen");
    return enrichPost(post, next);
  }
  const { post, snapshot: next } = await feedStore.reactToPost(postId, userId, "amen");
  return enrichPost(post, next);
}

export async function joinPrayer(
  postId: string,
  userId: string,
  joinerName?: string,
): Promise<PostFeedItem> {
  const { post } = await feedStore.joinPrayer(postId, userId, joinerName);
  return enrichOne(post, userId);
}

export async function addComment(
  postId: string,
  userId: string,
  authorName: string,
  content: string,
  parentId?: string,
): Promise<CommentRecord> {
  const trimmed = content.trim();
  if (!trimmed) throw new Error("comment_content_empty");
  if (trimmed.length > MAX_COMMENT_LENGTH) throw new Error("comment_too_long");
  return feedStore.addComment(postId, userId, authorName, trimmed, parentId);
}

export async function listComments(
  postId: string,
  options: { offset?: number; limit?: number; viewerId?: string } = {},
) {
  return feedStore.listComments(postId, options);
}

export async function likeComment(commentId: string, userId: string) {
  return feedStore.likeComment(commentId, userId);
}

export async function getUserPosts(userId: string): Promise<PostFeedItem[]> {
  const posts = await feedStore.getUserPosts(userId);
  return Promise.all(posts.map((p) => enrichOne(p, userId)));
}

export async function getUserPostsForViewer(
  authorId: string,
  viewerId?: string,
): Promise<PostFeedItem[]> {
  const posts = await feedStore.getUserPostsForViewer(authorId, viewerId);
  return Promise.all(posts.map((p) => enrichOne(p, viewerId)));
}

export async function reportPost(
  postId: string,
  userId: string,
  reason: string,
  details?: string,
) {
  return feedStore.reportPost(postId, userId, reason, details);
}

export async function listModerationCases(
  status?: string,
  limit = 50,
  offset = 0,
) {
  return feedStore.listModerationCases({ status, limit, offset });
}
