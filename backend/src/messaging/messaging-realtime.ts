import { Server, Socket } from "socket.io";
import jwt from "jsonwebtoken";
import { config } from "../config";
import { MessageRecord } from "./messaging-types";

let io: Server | null = null;

export function attachMessagingRealtime(httpServer: import("http").Server): Server {
  io = new Server(httpServer, {
    cors: {
      origin: [
        "http://localhost",
        "http://127.0.0.1",
        "http://10.0.2.2",
        /^http:\/\/localhost:\d+$/,
        /^http:\/\/127\.0\.0\.1:\d+$/,
        /^http:\/\/10\.0\.2\.2:\d+$/,
      ],
      credentials: true,
    },
    path: "/socket.io",
  });

  io.use((socket, next) => {
    const token =
      (socket.handshake.auth?.token as string | undefined) ||
      (socket.handshake.query?.token as string | undefined);
    if (!token) return next(new Error("unauthorized"));
    try {
      const payload = jwt.verify(token, config.jwtSecret) as { sub: string };
      (socket.data as { userId: string }).userId = payload.sub;
      return next();
    } catch {
      return next(new Error("unauthorized"));
    }
  });

  io.on("connection", (socket: Socket) => {
    const userId = (socket.data as { userId: string }).userId;
    socket.join(`user:${userId}`);

    socket.on("join_conversation", (payload: { conversationId?: string }) => {
      if (payload?.conversationId) {
        socket.join(`conv:${payload.conversationId}`);
      }
    });

    socket.on("leave_conversation", (payload: { conversationId?: string }) => {
      if (payload?.conversationId) {
        socket.leave(`conv:${payload.conversationId}`);
      }
    });

    socket.on("typing", (payload: { conversationId?: string; isTyping?: boolean }) => {
      if (!payload?.conversationId) return;
      socket.to(`conv:${payload.conversationId}`).emit("typing", {
        conversationId: payload.conversationId,
        userId,
        isTyping: payload.isTyping !== false,
      });
    });
  });

  return io;
}

export function emitNewMessage(memberIds: string[], message: MessageRecord): void {
  if (!io) return;
  const payload = { message };
  for (const memberId of memberIds) {
    io.to(`user:${memberId}`).emit("message:new", payload);
  }
  io.to(`conv:${message.conversationId}`).emit("message:new", payload);
}

export function emitConversationUpdated(memberIds: string[], conversationId: string): void {
  if (!io) return;
  for (const memberId of memberIds) {
    io.to(`user:${memberId}`).emit("conversation:updated", { conversationId });
  }
}
