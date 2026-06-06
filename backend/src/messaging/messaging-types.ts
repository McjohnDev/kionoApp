export type ConversationType = "direct" | "group";

export interface ConversationRecord {
  id: string;
  type: ConversationType;
  title?: string;
  memberIds: string[];
  lastMessage?: MessageRecord;
  createdAt: string;
  updatedAt: string;
}

export interface MessageRecord {
  id: string;
  conversationId: string;
  senderId: string;
  senderName?: string;
  content: string;
  createdAt: string;
  isE2ee?: boolean;
  ciphertextB64?: string;
  nonceB64?: string;
}

export interface SendMessageInput {
  content?: string;
  ciphertextB64?: string;
  nonceB64?: string;
  isE2ee?: boolean;
}
