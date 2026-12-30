/** "Talk to SKAVIA Company" conversations, as the portal shows them. */
export interface DeskConversationDto {
  conversationId: string;
  /** The person who wrote to the company. */
  name: string;
  /** The desk account replies are sent as. */
  replyAs: string;
  lastMessage: string | null;
  lastMessageAt: string;
  unreadCount: number;
}

export interface DeskMessageDto {
  messageId: string;
  text: string;
  createdAt: string;
  fromDesk: boolean;
  hasAttachment: boolean;
}
