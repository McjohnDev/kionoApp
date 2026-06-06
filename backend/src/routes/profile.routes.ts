import { Router } from "express";
import { Preferences } from "../common/types";
import { requireAuth } from "../middleware/auth";
import * as userStore from "../auth/user-store";

export const profileRouter = Router();

profileRouter.get("/me", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as any).userId as string;
    const user = await userStore.getUserById(userId);
    if (!user) {
      return res.status(404).json({ error: "user_not_found", message: "User not found" });
    }
    const prefs = await userStore.getPreferences(userId);
    return res.json({
      id: user.id,
      email: user.email || "",
      phone: user.phone,
      avatarUrl: user.avatarUrl,
      username: user.username,
      bio: user.bio,
      gender: user.gender ?? null,
      onboardingCompleted: !!user.onboardingCompletedAt,
      preferences: prefs,
      notificationPreferences: await userStore.getNotificationPreferences(userId),
    });
  } catch (err) {
    return next(err);
  }
});

profileRouter.patch("/preferences", requireAuth, async (req, res, next) => {
  try {
    const { language, denomination, interests, avatarUrl, username, bio, gender } = req.body as Partial<Preferences> & {
      avatarUrl?: string;
      username?: string;
      bio?: string;
      gender?: "male" | "female" | null;
    };
    const userId = (req as any).userId as string;

    const genderField = gender === "male" || gender === "female" ? gender : undefined;
    if (gender !== undefined && !genderField) {
      return res.status(400).json({
        error: "gender_required",
        message: "Please select Brother or Sister (gender) to complete your profile.",
      });
    }

    const existing = await userStore.getPreferences(userId);
    const updated: Preferences = {
      language: language ?? existing.language,
      denomination: denomination ?? existing.denomination,
      interests: interests ?? existing.interests,
      updatedAt: new Date().toISOString(),
    };
    await userStore.setPreferences(userId, updated);

    await userStore.updateUserFields(userId, {
      avatarUrl: avatarUrl !== undefined ? avatarUrl || undefined : undefined,
      username: username !== undefined ? username || undefined : undefined,
      bio: bio !== undefined ? bio || undefined : undefined,
      ...(gender !== undefined ? { gender: genderField } : {}),
    });

    if (genderField && updated.language && updated.denomination) {
      await userStore.markOnboardingCompleted(userId);
    }

    const user = await userStore.getUserById(userId);
    return res.json({
      ...updated,
      avatarUrl,
      username,
      bio,
      gender: user?.gender ?? null,
      onboardingCompleted: !!user?.onboardingCompletedAt,
    });
  } catch (err) {
    return next(err);
  }
});

profileRouter.get("/notification-preferences", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as any).userId as string;
    const prefs = await userStore.getNotificationPreferences(userId);
    return res.json(prefs);
  } catch (err) {
    return next(err);
  }
});

profileRouter.patch("/notification-preferences", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as any).userId as string;
    const updated = await userStore.setNotificationPreferences(userId, req.body ?? {});
    return res.json(updated);
  } catch (err) {
    return next(err);
  }
});
